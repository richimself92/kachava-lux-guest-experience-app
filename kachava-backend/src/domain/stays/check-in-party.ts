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
  /** The resort asks for a passport photo (`allowGuestIdUpload`): the lead guest must add one. */
  photoRequired: boolean;
  /** Passport photos may be uploaded at all. */
  uploadsAllowed: boolean;
  /** Resort day (YYYY-MM-DD); a date of birth must be before it. */
  today: string;
}

const DAY = /^\d{4}-\d{2}-\d{2}$/;

/**
 * Everyone on the reservation, lead guest first. The lead guest's name, nationality, date of
 * birth and passport number (and photo, when the resort asks for one) are required; the others
 * are optional, so blank entries are dropped. Never more people than the reservation holds.
 */
export function normalizePartyGuests(
  stay: Pick<StayAggregate, 'stayId' | 'guestsCount' | 'pms'>,
  input: PartyGuestInput[] | undefined,
  rules: PartyRules,
): PartyGuest[] {
  // Cloudbeds children whose ages staff haven't confirmed are not in guestsCount yet.
  const max = Math.max(stay.guestsCount + (stay.pms?.childrenToConfirm ?? 0), 1);
  if ((input?.length ?? 0) > max) throw new BusinessRuleError(`The reservation is for ${max} guests`);
  const [first, ...others] = (input ?? []).map((guest) => toPartyGuest(stay.stayId, guest, rules));
  assertLeadGuest(first, rules);
  const party = [first, ...others.filter((guest) => !isBlank(guest))];
  assertOwnPhotos(party);
  return party;
}

function assertOwnPhotos(party: PartyGuest[]): void {
  const paths = party.map((guest) => guest.passportPhotoPath).filter((path): path is string => !!path);
  if (new Set(paths).size !== paths.length) throw new BusinessRuleError('Each guest needs their own passport photo');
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

function assertLeadGuest(lead: PartyGuest | undefined, rules: PartyRules): asserts lead is PartyGuest {
  if (!lead || !lead.fullName || !lead.nationality || !lead.dateOfBirth || !lead.passportNumber) {
    throw new BusinessRuleError(
      "Add the lead guest's full name, nationality, date of birth and passport number to check in",
    );
  }
  if (rules.photoRequired && !lead.passportPhotoPath) {
    throw new BusinessRuleError("Add the lead guest's passport photo to check in");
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

const isBlank = (guest: PartyGuest): boolean =>
  !guest.fullName && !guest.nationality && !guest.dateOfBirth && !guest.passportNumber && !guest.passportPhotoPath;
