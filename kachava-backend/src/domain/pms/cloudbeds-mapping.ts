import {
  CloudbedsGuest,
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

export function toPmsReservation(
  raw: CloudbedsReservation,
  link: { syncedAt: string; stayId: string | null },
): PmsReservation {
  const guest = mainGuest(raw.guestList);
  return {
    reservationId: String(raw.reservationID),
    provider: PMS_PROVIDER,
    status: raw.status,
    guestName: raw.guestName?.trim() ?? '',
    email: textOrNull(guest?.guestEmail),
    phone: textOrNull(guest?.guestCellPhone) ?? textOrNull(guest?.guestPhone),
    adults: countOf(raw.adults),
    children: countOf(raw.children),
    checkIn: raw.startDate,
    checkOut: raw.endDate,
    roomId: firstRoomId(raw.rooms),
    roomTypeName: textOrNull(raw.rooms?.[0]?.roomTypeName),
    sourceName: textOrNull(raw.sourceName),
    modifiedAt: toIsoInstant(raw.dateModified, link.syncedAt),
    syncedAt: link.syncedAt,
    stayId: link.stayId,
    inboxStatus: inboxStatusFor(raw.status, link.stayId),
  };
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
