import { BusinessRuleError } from '../domain-errors';
import { PartyGuest, StayAggregate } from '../models/domain.models';
import { isIdentityDocumentPath } from './digital-checkin';

/** What the guest sends for each person of the reservation (all optional on the wire). */
export interface PartyGuestInput {
  fullName?: string;
  nationality?: string;
  dateOfBirth?: string;
  passportNumber?: string;
  passportPhotoPath?: string;
}

export interface PartyRules {
  /** The resort asks for passport photos (`allowGuestIdUpload`): every guest must add one. */
  photoRequired: boolean;
  /** Passport photos may be uploaded at all. */
  uploadsAllowed: boolean;
  /** Resort day (YYYY-MM-DD); a date of birth must be before it. */
  today: string;
}

const DAY = /^\d{4}-\d{2}-\d{2}$/;

/**
 * Everyone on the reservation, lead guest first: exactly one entry per guest (a reservation for
 * 5 needs 5 passports), each with name, nationality, date of birth and passport number, and a
 * passport photo when the resort asks for one (owner decision, 2026-12-11).
 */
export function normalizePartyGuests(
  stay: Pick<StayAggregate, 'stayId' | 'guestsCount' | 'pms'>,
  input: PartyGuestInput[] | undefined,
  rules: PartyRules,
): PartyGuest[] {
  // Every guest of the reservation needs a passport; Cloudbeds children whose ages staff haven't
  // confirmed are not in guestsCount yet, so their passports are accepted but not required.
  const required = Math.max(stay.guestsCount, 1);
  const max = required + (stay.pms?.childrenToConfirm ?? 0);
  const sent = input?.length ?? 0;
  if (sent < required || sent > max) {
    throw new BusinessRuleError(`Add the passport details of all ${required} guests to check in`);
  }
  const party = (input ?? []).map((guest) => toPartyGuest(stay.stayId, guest, rules));
  party.forEach((guest, index) => assertComplete(guest, index + 1, rules));
  assertOwnPhotos(party);
  return party;
}

/** Each guest uploads their own passport photo; a shared path means one photo replaced another. */
function assertOwnPhotos(party: PartyGuest[]): void {
  const seen = new Set<string>();
  party.forEach((guest, index) => {
    const path = guest.passportPhotoPath;
    if (!path) return;
    if (seen.has(path)) throw new BusinessRuleError(`Add the own passport photo of guest ${index + 1} to check in`);
    seen.add(path);
  });
}

function toPartyGuest(stayId: string, input: PartyGuestInput, rules: PartyRules): PartyGuest {
  return {
    fullName: clean(input.fullName),
    nationality: clean(input.nationality),
    dateOfBirth: birthDate(input.dateOfBirth, rules.today),
    passportNumber: clean(input.passportNumber).toUpperCase(),
    passportPhotoPath: photoPath(stayId, input.passportPhotoPath, rules),
  };
}

function assertComplete(guest: PartyGuest, number: number, rules: PartyRules): void {
  if (!guest.fullName || !guest.nationality || !guest.dateOfBirth || !guest.passportNumber) {
    throw new BusinessRuleError(
      `Add the full name, nationality, date of birth and passport number of guest ${number} to check in`,
    );
  }
  if (rules.photoRequired && !guest.passportPhotoPath) {
    throw new BusinessRuleError(`Add the passport photo of guest ${number} to check in`);
  }
}

function birthDate(raw: string | undefined, today: string): string | null {
  const value = clean(raw);
  if (!value) return null;
  const parsed = new Date(`${value}T00:00:00Z`);
  const real = DAY.test(value) && !Number.isNaN(parsed.getTime()) && parsed.toISOString().startsWith(value);
  if (!real || value >= today) throw new BusinessRuleError(`Invalid date of birth: ${value}`);
  return value;
}

function photoPath(stayId: string, raw: string | undefined, rules: PartyRules): string | null {
  const path = clean(raw);
  if (!path) return null;
  if (!rules.uploadsAllowed) throw new BusinessRuleError('ID upload is not enabled');
  if (!isIdentityDocumentPath(stayId, path)) {
    throw new BusinessRuleError("Passport photos must come from this stay's ID upload-url");
  }
  return path.startsWith('/') ? path : `/${path}`;
}

const clean = (value: string | undefined): string => (value ?? '').trim();

