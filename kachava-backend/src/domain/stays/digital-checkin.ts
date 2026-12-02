import { BusinessRuleError } from '../domain-errors';
import { DigitalCheckInOutcome, StayAggregate } from '../models/domain.models';
import { GuestCheckInSettings, Villa } from '../models/resort-config.models';
import { transitionStay } from './stay-transitions';

const MS_PER_DAY = 86_400_000;

/** Folder (under the stay's private concierge uploads) of the guest's passport / ID photo. */
export const IDENTITY_UPLOAD_FOLDER = 'identity-document';

/** Audit actor of guest-originated moves. */
export function guestActorOf(stay: Pick<StayAggregate, 'stayId'>): string {
  return `guest:${stay.stayId}`;
}

/** First resort day the guest may check in digitally (`days` before arrival). */
export function checkInOpensOn(checkInDate: string, days: number): string {
  const opens = new Date(Date.parse(`${checkInDate}T00:00:00Z`) - days * MS_PER_DAY);
  return opens.toISOString().slice(0, 10);
}

/** 422 unless a pre-arrival stay is inside its window, not done yet and (if required) waiver-signed. */
export function assertCheckInWindow(stay: StayAggregate, today: string, settings: GuestCheckInSettings): void {
  if (stay.status !== 'PRE_ARRIVAL') throw new BusinessRuleError(`Stay is ${stay.status}; check-in is for upcoming stays`);
  if (stay.digitalCheckIn?.status === 'COMPLETED') throw new BusinessRuleError('Digital check-in is already completed');
  const opensOn = checkInOpensOn(stay.checkInDate ?? today, settings.checkInDaysBeforeArrival);
  if (today < opensOn) throw new BusinessRuleError(`Digital check-in opens on ${opensOn}`);
  if (settings.requireReleaseWaiver && !stay.releaseWaiver?.signed) {
    throw new BusinessRuleError('Sign the release waiver before checking in');
  }
}

export interface CheckInGate {
  today: string;
  checkInDate: string;
  requiresCleanVilla: boolean;
  villa: Pick<Villa, 'housekeepingStatus' | 'operationalStatus'> | null;
  /** Another stay of the villa is still in house. */
  villaHasOtherGuest: boolean;
}

/**
 * On arrival day the stay checks in by itself unless the villa must be ready first (CLEAN,
 * AVAILABLE, nobody else in house); then the Resort Host finalizes at the villa welcome.
 */
export function checkInOutcome(gate: CheckInGate): DigitalCheckInOutcome {
  if (gate.today < gate.checkInDate) return 'AWAITING_ARRIVAL';
  if (!gate.requiresCleanVilla) return 'CHECKED_IN';
  const ready = gate.villa?.housekeepingStatus === 'CLEAN'
    && gate.villa.operationalStatus === 'AVAILABLE'
    && !gate.villaHasOtherGuest;
  return ready ? 'CHECKED_IN' : 'VILLA_PREPARING';
}

export interface DigitalCheckInInput {
  at: string;
  outcome: DigitalCheckInOutcome;
  guestConfirmedDetails: boolean;
  idDocumentStoragePath: string | null;
}

/** Records the completed check-in; CHECKED_IN also moves the stay in-house (status history). */
export function applyDigitalCheckIn(stay: StayAggregate, input: DigitalCheckInInput): StayAggregate {
  const next = input.outcome === 'CHECKED_IN'
    ? transitionStay(stay, { action: 'CHECK_IN' }, guestActorOf(stay), input.at)
    : structuredClone(stay);
  next.digitalCheckIn = {
    status: 'COMPLETED',
    completedAt: input.at,
    outcome: input.outcome,
    guestConfirmedDetails: input.guestConfirmedDetails,
    idDocumentStoragePath: input.idDocumentStoragePath,
  };
  next.updatedAt = input.at;
  return next;
}

/** Only uploads signed for this stay's identity folder (no `.`/`..` segments). */
export function isIdentityDocumentPath(stayId: string, path: string): boolean {
  const normalized = path.startsWith('/') ? path : `/${path}`;
  const folder = `/private/stays/${stayId}/concierge/${IDENTITY_UPLOAD_FOLDER}/`;
  if (!normalized.startsWith(folder) || normalized.length === folder.length) return false;
  return !normalized.split('/').some((segment) => segment === '..' || segment === '.');
}

/** The guest's full-name signature of the configured waiver (422 when none is required). */
export function signReleaseWaiver(
  stay: StayAggregate,
  fullName: string,
  at: string,
  settings: GuestCheckInSettings,
): StayAggregate {
  if (!settings.requireReleaseWaiver) throw new BusinessRuleError('A release waiver is not required');
  if (stay.status !== 'PRE_ARRIVAL' && stay.status !== 'ACTIVE_STAY') {
    throw new BusinessRuleError('The release waiver can only be signed for upcoming or in-house stays');
  }
  // The signature is a legal record: it is never overwritten (nor re-alerted).
  if (stay.releaseWaiver?.signed) throw new BusinessRuleError('The release waiver is already signed');
  const name = fullName.trim();
  if (!name) throw new BusinessRuleError('The full name is required to sign');
  const next = structuredClone(stay);
  next.releaseWaiver = { signed: true, signedByName: name, signedAt: at };
  next.updatedAt = at;
  return next;
}

/**
 * Express check-out on departure day: records the request for the Resort Host, who reviews the
 * folio and checks the stay out (the status does not move here).
 */
export function requestExpressCheckOut(
  stay: StayAggregate,
  today: string,
  at: string,
  settings: GuestCheckInSettings,
): StayAggregate {
  if (!settings.allowSelfCheckOut) throw new BusinessRuleError('Express check-out is not available');
  if (stay.status !== 'ACTIVE_STAY') throw new BusinessRuleError('Express check-out is for in-house stays');
  if (stay.checkOutDate !== today) throw new BusinessRuleError('Express check-out opens on the departure day');
  if (stay.selfCheckOutRequestedAt) throw new BusinessRuleError('Express check-out was already requested');
  const next = structuredClone(stay);
  next.selfCheckOutRequestedAt = at;
  next.updatedAt = at;
  return next;
}
