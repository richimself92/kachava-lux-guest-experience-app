import { StayDates } from '../stays/stay-dates';
import { ResortSettings } from '../models/resort-config.models';
import { DOMESTIC_FLIGHT_SAVING_HOURS, GUEST_PICKUP_WINDOW, isUnconfirmedDue } from './trip-rules';
import { Trip } from './trip.models';

/**
 * Guest-safe ALLOW-list (ADR-007): a field added to Trip stays hidden from guests until it is
 * listed here on purpose. Never listed: staff `notes`, `providerId` (and so any provider contact),
 * `statusHistory` and audit actors (staff emails), internal stay/villa ids.
 */
const GUEST_TRIP_KEYS = [
  'tripId', 'type', 'status', 'serviceId', 'itemId', 'snapshot', 'airportCode', 'flight',
  'pickupAt', 'origin', 'destination', 'roundTrip', 'isComplimentary', 'waitMinutes', 'passengers', 'luggage', 'carryOn', 'childSeats',
  'guestNotes', 'driver', 'vehicle', 'cancellationReason', 'createdBy', 'createdAt',
] as const satisfies ReadonlyArray<keyof Trip>;

export type GuestTripView = Pick<Trip, (typeof GUEST_TRIP_KEYS)[number]> & { id: string };

export type AdminTripView = Trip & {
  id: string;
  /** Not confirmed and pickup within `transportAlertLeadHours`; null when that is not configured. */
  unconfirmedDue: boolean | null;
  /** In lists: the stay's arrival and departure days (null when unknown). */
  stayDates?: StayDates | null;
};

export function toGuestTripView(trip: Trip): GuestTripView {
  const view = { id: trip.tripId } as GuestTripView;
  for (const key of GUEST_TRIP_KEYS) {
    (view as Record<string, unknown>)[key] = structuredClone(trip[key]);
  }
  return view;
}

export function toAdminTripView(trip: Trip, now: Date, leadHours: number | null): AdminTripView {
  return { id: trip.tripId, ...structuredClone(trip), unconfirmedDue: isUnconfirmedDue(trip, now, leadHours) };
}

/** What the guest app needs to suggest pickups: active airports and the guest pickup rules. */
export function toGuestTransferOptions(settings: Pick<ResortSettings, 'airports'>) {
  return {
    airports: settings.airports
      .filter((a) => a.isActive)
      .map(({ code, name, departureBufferHours }) => ({ code, name, departureBufferHours })),
    domesticSavingHours: DOMESTIC_FLIGHT_SAVING_HOURS,
    pickupWindow: { ...GUEST_PICKUP_WINDOW },
  };
}

export type GuestTransferOptionsView = ReturnType<typeof toGuestTransferOptions>;
