import { StayRecord } from '../models/domain.models';

const MS_PER_DAY = 86_400_000;

export type StayDateFields = Pick<
  StayRecord,
  'stayDatesLabel' | 'checkInDate' | 'checkOutDate' | 'checkInTimestamp' | 'checkOutTimestamp' | 'nights'
>;

/** Every stay field derived from the ISO check-in / check-out dates. */
export function stayDateFields(checkIn: string, checkOut: string): StayDateFields {
  return {
    stayDatesLabel: `${checkIn} – ${checkOut}`,
    checkInDate: checkIn,
    checkOutDate: checkOut,
    checkInTimestamp: toIsoTimestamp(checkIn),
    checkOutTimestamp: toIsoTimestamp(checkOut),
    nights: nightsBetween(checkIn, checkOut),
  };
}

export function nightsBetween(checkIn: string, checkOut: string): number {
  const diff = Date.parse(`${checkOut}T00:00:00Z`) - Date.parse(`${checkIn}T00:00:00Z`);
  return Number.isFinite(diff) ? Math.round(diff / MS_PER_DAY) : 0;
}

/** A reservation's arrival and departure days (`YYYY-MM-DD`). */
export interface StayDates {
  checkIn: string;
  checkOut: string;
}

/** The dates of each distinct stay, one read per stay; unknown or undated stays are left out. */
export async function loadStayDates(
  findStay: (stayId: string) => Promise<Pick<StayRecord, 'checkInDate' | 'checkOutDate'> | null>,
  stayIds: Iterable<string>,
): Promise<Map<string, StayDates>> {
  const ids = Array.from(new Set(stayIds));
  const stays = await Promise.all(ids.map((id) => findStay(id)));
  const dates = new Map<string, StayDates>();
  ids.forEach((id, i) => {
    const { checkInDate, checkOutDate } = stays[i] ?? {};
    if (checkInDate && checkOutDate) dates.set(id, { checkIn: checkInDate, checkOut: checkOutDate });
  });
  return dates;
}

/** Lower-cased last word of the guest name (guest link verification). */
export function normalizedLastName(guestName: string): string {
  return guestName.trim().split(/\s+/).pop()?.toLowerCase() || '';
}

function toIsoTimestamp(isoDate: string): string {
  return new Date(`${isoDate}T00:00:00.000Z`).toISOString();
}
