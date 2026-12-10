import { StayAggregate, StayLifecycleStatus } from '../models/domain.models';
import { normalizedLastName, stayDateFields } from '../stays/stay-dates';
import { transitionStay } from '../stays/stay-transitions';
import { PMS_CANCELED_STATUS, PMS_DATES_OVERLAP, PmsReservation } from './pms.models';

export const PMS_ACTOR = 'Cloudbeds';
export const PMS_CANCELLATION_REASON = 'Cancelled in Cloudbeds';
const CLOSED_STATUSES: readonly StayLifecycleStatus[] = ['CHECKED_OUT', 'EXPIRED', 'CANCELLED'];

export type StaySyncOutcome = 'UNCHANGED' | 'UPDATED' | 'CANCELLED' | 'CONFLICT';

/** `next` = the stay to write (null: leave it untouched); alert only when a conflict appears. */
export interface StaySyncPlan {
  outcome: StaySyncOutcome;
  next: StayAggregate | null;
  raiseConflictAlert: boolean;
}

export interface StaySyncContext {
  at: string;
  /** Another open stay of the villa holds one of the reservation's new nights. */
  datesOverlap: boolean;
}

/**
 * Applies a Cloudbeds reservation to its linked stay. Cloudbeds wins for dates, guest name,
 * email, phone, party size, booking origin and cancellation; Kachava keeps villa, celebration, notes, orders and
 * the guest link. Closed stays are never modified; checked_in/checked_out never move the status.
 */
export function planStaySync(stay: StayAggregate, reservation: PmsReservation, ctx: StaySyncContext): StaySyncPlan {
  if (CLOSED_STATUSES.includes(stay.status)) return { outcome: 'UNCHANGED', next: null, raiseConflictAlert: false };
  if (reservation.status === PMS_CANCELED_STATUS) return planCancellation(stay, ctx.at);
  const next = withSyncedAt(structuredClone(stay), ctx.at);
  applyGuestData(next, reservation);
  const datesChanged = stay.checkInDate !== reservation.checkIn || stay.checkOutDate !== reservation.checkOut;
  const conflict = datesChanged && ctx.datesOverlap ? PMS_DATES_OVERLAP : null;
  if (datesChanged && !conflict) Object.assign(next, stayDateFields(reservation.checkIn, reservation.checkOut));
  if (next.pms) next.pms = { ...next.pms, conflict, origin: reservation.origin ?? next.pms.origin ?? null };
  const raiseConflictAlert = !!conflict && !stay.pms?.conflict;
  if (hasSyncedChanges(stay, next)) next.updatedAt = ctx.at;
  else if (!conflict) return { outcome: 'UNCHANGED', next, raiseConflictAlert };
  return { outcome: conflict ? 'CONFLICT' : 'UPDATED', next, raiseConflictAlert };
}

function planCancellation(stay: StayAggregate, at: string): StaySyncPlan {
  if (stay.status !== 'PRE_ARRIVAL') {
    return { outcome: 'UNCHANGED', next: withSyncedAt(structuredClone(stay), at), raiseConflictAlert: false };
  }
  const cancelled = transitionStay(stay, { action: 'CANCEL', reason: PMS_CANCELLATION_REASON }, PMS_ACTOR, at);
  return { outcome: 'CANCELLED', next: withSyncedAt(cancelled, at), raiseConflictAlert: false };
}

function withSyncedAt(stay: StayAggregate, at: string): StayAggregate {
  if (stay.pms) stay.pms = { ...stay.pms, syncedAt: at };
  return stay;
}

function applyGuestData(stay: StayAggregate, reservation: PmsReservation): void {
  const name = reservation.guestName || stay.guestProfile.name;
  stay.guestProfile = {
    ...stay.guestProfile,
    name,
    lastNameNormalized: normalizedLastName(name),
    email: reservation.email ?? stay.guestProfile.email,
    phone: reservation.phone ?? stay.guestProfile.phone,
  };
  stay.adultsCount = Math.max(1, reservation.adults);
  stay.childrenUnder3Count = reservation.children;
  stay.guestsCount = stay.adultsCount + stay.childrenUnder3Count;
}

/** Every synced field except `pms.syncedAt`, `updatedAt` (bookkeeping). */
function syncedFields(stay: StayAggregate): string {
  const { name, email, phone } = stay.guestProfile;
  return JSON.stringify([
    name, email, phone, stay.guestsCount, stay.adultsCount ?? null, stay.childrenUnder3Count ?? null, stay.checkInDate, stay.checkOutDate, stay.status, stay.pms?.conflict ?? null,
    stay.pms?.origin ?? null,
  ]);
}

function hasSyncedChanges(before: StayAggregate, after: StayAggregate): boolean {
  return syncedFields(before) !== syncedFields(after);
}
