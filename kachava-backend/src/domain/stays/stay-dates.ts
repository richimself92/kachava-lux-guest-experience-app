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

/** Lower-cased last word of the guest name (guest link verification). */
export function normalizedLastName(guestName: string): string {
  return guestName.trim().split(/\s+/).pop()?.toLowerCase() || '';
}

function toIsoTimestamp(isoDate: string): string {
  return new Date(`${isoDate}T00:00:00.000Z`).toISOString();
}
