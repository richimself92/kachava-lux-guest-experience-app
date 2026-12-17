import { StayAggregate, StayLifecycleStatus } from '../models/domain.models';
import { PackageEntitlement, rebuildPackageEntitlements } from '../stays/package-entitlements';
import { normalizedLastName, stayDateFields } from '../stays/stay-dates';
import { transitionStay } from '../stays/stay-transitions';
import { PMS_CANCELED_STATUS, PMS_DATES_OVERLAP, PMS_NOT_CONFIRMED_STATUS, PmsReservation } from './pms.models';
import { VPO_LABEL } from './booking-origin';
import { ratePlanOfSource, StaySource, stayReservationSource, syncedSource } from '../stays/reservation-source';

export const PMS_ACTOR = 'Cloudbeds';
export const PMS_CANCELLATION_REASON = 'Cancelled in Cloudbeds';
const CLOSED_STATUSES: readonly StayLifecycleStatus[] = ['CHECKED_OUT', 'EXPIRED', 'CANCELLED'];

export type StaySyncOutcome = 'UNCHANGED' | 'UPDATED' | 'CANCELLED' | 'CONFLICT';

/** `next` = the stay to write (null: leave it untouched); alert only when a conflict appears. */
export interface StaySyncPlan {
  outcome: StaySyncOutcome;
  next: StayAggregate | null;
  raiseConflictAlert: boolean;
  /** Cloudbeds children newly wait for the Resort Host to confirm their ages. */
  raisePartyAlert?: boolean;
}

export interface StaySyncContext {
  at: string;
  /** Another open stay of the villa holds one of the reservation's new nights. */
  datesOverlap: boolean;
  /** Entitlements of the reservation's source for the nights the stay will have; given when either moves. */
  packageEntitlements?: PackageEntitlement[];
}

/**
 * Applies a Cloudbeds reservation to its linked stay. Cloudbeds wins for dates, guest name,
 * email (unless staff typed it), phone, party size (children wait for staff to confirm ages), booking origin and cancellation and rate plan (a new plan or night count rebuilds entitlements); Kachava keeps villa, celebration, notes, orders and
 * the guest link. Closed stays are never modified; checked_in/checked_out never move the status.
 */
export function planStaySync(stay: StayAggregate, reservation: PmsReservation, ctx: StaySyncContext): StaySyncPlan {
  if (CLOSED_STATUSES.includes(stay.status)) return { outcome: 'UNCHANGED', next: null, raiseConflictAlert: false };
  if (reservation.status === PMS_CANCELED_STATUS) return planCancellation(stay, reservation, ctx.at);
  const next = withSyncedAt(structuredClone(stay), ctx.at);
  applyGuestData(next, reservation);
  const datesChanged = stay.checkInDate !== reservation.checkIn || stay.checkOutDate !== reservation.checkOut;
  const conflict = datesChanged && ctx.datesOverlap ? PMS_DATES_OVERLAP : null;
  if (datesChanged && !conflict) Object.assign(next, stayDateFields(reservation.checkIn, reservation.checkOut));
  const planChanged = withSource(next, reservation);
  if (ctx.packageEntitlements && ((datesChanged && !conflict) || planChanged)) {
    next.packageEntitlements = rebuildPackageEntitlements(next.packageEntitlements ?? [], ctx.packageEntitlements);
  }
  withOrigin(next, reservation);
  if (next.pms) next.pms.conflict = conflict;
  const raiseConflictAlert = !!conflict && !stay.pms?.conflict;
  const raisePartyAlert = (next.pms?.childrenToConfirm ?? 0) > 0 && !(stay.pms?.childrenToConfirm ?? 0);
  if (hasSyncedChanges(stay, next)) next.updatedAt = ctx.at;
  else if (!conflict) return { outcome: 'UNCHANGED', next, raiseConflictAlert, raisePartyAlert };
  return { outcome: conflict ? 'CONFLICT' : 'UPDATED', next, raiseConflictAlert, raisePartyAlert };
}

/** The origin is still recorded: a cancelled booking keeps showing where it came from. */
function planCancellation(stay: StayAggregate, reservation: PmsReservation, at: string): StaySyncPlan {
  if (stay.status !== 'PRE_ARRIVAL') {
    const next = withOrigin(withSyncedAt(structuredClone(stay), at), reservation);
    return { outcome: 'UNCHANGED', next, raiseConflictAlert: false };
  }
  const cancelled = transitionStay(stay, { action: 'CANCEL', reason: PMS_CANCELLATION_REASON }, PMS_ACTOR, at);
  return { outcome: 'CANCELLED', next: withOrigin(withSyncedAt(cancelled, at), reservation), raiseConflictAlert: false };
}

/** Cloudbeds wins for the rate plan; true when it moved. */
/** The source the reservation gives the stay: the VPO rate wins, then its origin (or the stored one); staff's is kept. */
export function syncedStaySource(stay: StayAggregate, reservation: PmsReservation): StaySource {
  const origin = reservation.ratePlan === 'VPO'
    ? { channel: 'VPO' as const, label: VPO_LABEL }
    : reservation.origin ?? stay.pms?.origin ?? null;
  return syncedSource(stay.source, origin);
}

/** Writes the source and the plan that follows it; true when the source (and so the entitlements) moved. */
function withSource(stay: StayAggregate, reservation: PmsReservation): boolean {
  const before = stayReservationSource(stay).source;
  stay.source = syncedStaySource(stay, reservation);
  stay.ratePlan = ratePlanOfSource(stay.source.source);
  return stay.source.source !== before;
}

function withSyncedAt(stay: StayAggregate, at: string): StayAggregate {
  if (stay.pms) stay.pms = { ...stay.pms, syncedAt: at };
  return stay;
}

/** Cloudbeds wins; a reservation without a source or guest country keeps the stored one. */
function withOrigin(stay: StayAggregate, reservation: PmsReservation): StayAggregate {
  if (stay.pms) {
    stay.pms = {
      ...stay.pms, origin: reservation.origin ?? stay.pms.origin ?? null,
      guestCountry: reservation.guestCountry ?? stay.pms.guestCountry ?? null,
      notConfirmed: reservation.status === PMS_NOT_CONFIRMED_STATUS,
    };
  }
  return stay;
}

function applyGuestData(stay: StayAggregate, reservation: PmsReservation): void {
  const name = reservation.guestName || stay.guestProfile.name;
  stay.guestProfile = {
    ...stay.guestProfile,
    name,
    lastNameNormalized: normalizedLastName(name),
    email: stay.guestProfile.emailSetByStaff ? stay.guestProfile.email : reservation.email ?? stay.guestProfile.email,
    phone: reservation.phone ?? stay.guestProfile.phone,
  };
  applyParty(stay, reservation);
}

/**
 * A new Cloudbeds party replaces the stay's: adults as sent, children waiting for the Resort Host
 * (never assumed under 3). The same party keeps whatever split staff confirmed.
 */
function applyParty(stay: StayAggregate, reservation: PmsReservation): void {
  const seen = stay.pms?.party;
  if (seen && seen.adults === reservation.adults && seen.children === reservation.children) return;
  stay.adultsCount = Math.max(1, reservation.adults);
  stay.childrenUnder3Count = 0;
  stay.guestsCount = stay.adultsCount;
  if (stay.pms) {
    stay.pms = {
      ...stay.pms, party: { adults: reservation.adults, children: reservation.children }, childrenToConfirm: reservation.children,
    };
  }
}

/** Every synced field except `pms.syncedAt`, `updatedAt` (bookkeeping). */
function syncedFields(stay: StayAggregate): string {
  const { name, email, phone } = stay.guestProfile;
  return JSON.stringify([
    name, email, phone, stay.guestsCount, stay.adultsCount ?? null, stay.childrenUnder3Count ?? null, stay.checkInDate, stay.checkOutDate, stay.status, stay.pms?.conflict ?? null, stay.ratePlan ?? 'STANDARD',
    stay.pms?.origin ?? null, stay.pms?.party ?? null, stay.pms?.childrenToConfirm ?? 0, stayReservationSource(stay).source,
    stay.pms?.guestCountry ?? null, stay.pms?.notConfirmed === true,
  ]);
}

function hasSyncedChanges(before: StayAggregate, after: StayAggregate): boolean {
  return syncedFields(before) !== syncedFields(after);
}
