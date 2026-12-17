import { bookingOriginOf, sourceNameKey } from './booking-origin';
import {
  CloudbedsGuest,
  CloudbedsGuestRoom,
  CloudbedsReservation,
  CloudbedsRoom,
  PMS_OPEN_STATUSES,
  PMS_PROVIDER,
  PmsInboxStatus,
  PmsReservation,
  PmsRoom,
} from './pms.models';

/** Linked reservations follow their stay; others wait for a villa only while still open. */
export function inboxStatusFor(status: string, stayId: string | null): PmsInboxStatus {
  if (stayId) return 'LINKED';
  return PMS_OPEN_STATUSES.includes(status) ? 'PENDING' : 'DISMISSED';
}

/**
 * How a booking is recognised as VPO: its rate is one of the VPO promo codes' rates, or its rate
 * plan name is one staff listed in Settings (`ratePlanNames` normalised with `vpoNameKey`).
 */
export interface VpoMatch {
  rateIds: ReadonlySet<string>;
  ratePlanNames: ReadonlySet<string>;
}

const NO_VPO: VpoMatch = { rateIds: new Set(), ratePlanNames: new Set() };

/** Case and spacing never decide a rate plan name match. */
export const vpoNameKey = sourceNameKey;

export function toPmsReservation(
  raw: CloudbedsReservation,
  link: { syncedAt: string; stayId: string | null },
  vpo: VpoMatch = NO_VPO,
  /** Marketing agency source names, keyed with `sourceNameKey`. */
  agencySourceNames: ReadonlySet<string> = new Set(),
): PmsReservation {
  const { name, guest, holder } = stayingGuest(raw);
  const plan = ratePlanOf(raw, vpo);
  return {
    reservationId: String(raw.reservationID),
    provider: PMS_PROVIDER,
    status: raw.status,
    guestName: name,
    email: textOrNull(guest?.guestEmail) ?? textOrNull(holder?.guestEmail),
    phone: phoneOf(guest) ?? phoneOf(holder),
    adults: countOf(raw.adults),
    children: countOf(raw.children),
    checkIn: raw.startDate,
    checkOut: raw.endDate,
    roomId: firstRoomId(raw.rooms),
    roomTypeName: textOrNull(raw.rooms?.[0]?.roomTypeName),
    sourceName: textOrNull(raw.sourceName),
    sourceId: textOrNull(raw.sourceID),
    origin: bookingOriginOf(raw, plan.ratePlan ?? 'STANDARD', agencySourceNames),
    modifiedAt: toIsoInstant(raw.dateModified, link.syncedAt),
    syncedAt: link.syncedAt,
    stayId: link.stayId,
    inboxStatus: inboxStatusFor(raw.status, link.stayId),
    guestCountry: countryCodeOf(mainGuest(raw.guestList)),
    ...plan,
  };
}

/** The rate each room was booked on (guest details carry it). */
function bookedRates(raw: CloudbedsReservation): CloudbedsGuestRoom[] {
  return Object.values(raw.guestList ?? {}).flatMap((guest) => [...(guest.rooms ?? []), ...(guest.unassignedRooms ?? [])]);
}

/** VPO when any room matches the VPO rule; its rate plan name is kept for staff. */
function ratePlanOf(raw: CloudbedsReservation, rule: VpoMatch): Pick<PmsReservation, 'ratePlan' | 'ratePlanName'> {
  const rates = bookedRates(raw);
  const vpo = rates.find((room) => rule.rateIds.has(String(room.rateID ?? ''))
    || (!!room.ratePlanName && rule.ratePlanNames.has(vpoNameKey(room.ratePlanName))));
  const ratePlanName = textOrNull((vpo ?? rates[0])?.ratePlanName);
  return { ratePlan: vpo ? 'VPO' : 'STANDARD', ratePlanName };
}

/** `GET /admin/pms/rooms` rows, sorted by room name. */
export function toPmsRooms(raw: CloudbedsRoom[]): PmsRoom[] {
  return raw
    .map((room) => ({ roomId: String(room.roomID), roomName: room.roomName ?? '', roomTypeName: room.roomTypeName ?? '' }))
    .sort((a, b) => a.roomName.localeCompare(b.roomName));
}

function firstRoomId(rooms: CloudbedsReservation['rooms']): string | null {
  for (const room of rooms ?? []) {
    const roomId = textOrNull(room.roomID);
    if (roomId) return roomId;
  }
  return null;
}

/**
 * The guest staying in the villa is the room guest; the reservation holder (who booked) is the
 * fallback for the name when no room guest is set, and for missing contact fields.
 */
function stayingGuest(raw: CloudbedsReservation): { name: string; guest?: CloudbedsGuest; holder?: CloudbedsGuest } {
  const holder = mainGuest(raw.guestList);
  const room = (raw.rooms ?? []).find((r) => textOrNull(r.guestName));
  if (!room) return { name: raw.guestName?.trim() ?? '', guest: holder, holder };
  const guest = raw.guestList?.[textOrNull(room.guestID) ?? ''];
  return { name: textOrNull(room.guestName) ?? '', guest, holder };
}

function phoneOf(guest: CloudbedsGuest | undefined): string | null {
  return textOrNull(guest?.guestCellPhone) ?? textOrNull(guest?.guestPhone);
}

/** Cloudbeds does not document the format: anything but a two-letter code is dropped. */
function countryCodeOf(guest: CloudbedsGuest | undefined): string | null {
  const country: unknown = guest?.guestCountry;
  const code = typeof country === 'string' ? country.trim().toUpperCase() : '';
  return /^[A-Z]{2}$/.test(code) ? code : null;
}

function mainGuest(list: CloudbedsReservation['guestList']): CloudbedsGuest | undefined {
  const guests = Object.values(list ?? {});
  return guests.find((g) => g.isMainGuest) ?? guests[0];
}

function textOrNull(value: string | null | undefined): string | null {
  const text = value?.trim();
  return text ? text : null;
}

function countOf(value: string | number): number {
  const parsed = Number.parseInt(String(value), 10);
  return Number.isFinite(parsed) && parsed > 0 ? parsed : 0;
}

/** Cloudbeds sends `YYYY-MM-DD HH:mm:ss` (UTC); unparseable values fall back to the sync time. */
function toIsoInstant(value: string, fallback: string): string {
  const text = value?.trim() ?? '';
  const withZone = /[zZ]|[+-]\d\d:?\d\d$/.test(text) ? text : `${text.replace(' ', 'T')}Z`;
  const parsed = Date.parse(withZone);
  return Number.isFinite(parsed) ? new Date(parsed).toISOString() : fallback;
}
