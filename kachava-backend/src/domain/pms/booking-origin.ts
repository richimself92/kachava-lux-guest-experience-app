import { RatePlan } from '../catalog/catalog.models';
import { StayAggregate } from '../models/domain.models';

/**
 * Where a reservation came from: an OTA (Expedia, Booking.com…), the www.kachavalux.com booking
 * engine, the VPO landing (rates of the KACHAVAVPO promo code), another Cloudbeds source (walk-in,
 * phone, email, courtesy) or, for stays only, a stay created by hand in Kachava.
 */
export const BOOKING_CHANNELS = ['OTA', 'WEBSITE', 'VPO', 'DIRECT', 'MANUAL'] as const;
export type BookingChannel = (typeof BOOKING_CHANNELS)[number];
export type PmsBookingChannel = Exclude<BookingChannel, 'MANUAL'>;

export interface BookingOrigin<C extends BookingChannel = BookingChannel> {
  channel: C;
  /** Staff-facing name: the OTA or source name, "kachavalux.com", "Landing VPO" or "Kachava". */
  label: string;
}

/** Cloudbeds source ids: third-party (OTA) sources start with `ss-`; `s-1` is the booking engine. */
const OTA_SOURCE_PREFIX = 'ss-';
const BOOKING_ENGINE_SOURCE_ID = 's-1';
export const WEBSITE_LABEL = 'kachavalux.com';
export const VPO_LABEL = 'Landing VPO';
export const MANUAL_LABEL = 'Kachava';

/** The VPO package wins over the source; null when Cloudbeds sent no source. */
export function bookingOriginOf(
  raw: { sourceID?: string | null; sourceName?: string | null },
  ratePlan: RatePlan,
): BookingOrigin<PmsBookingChannel> | null {
  if (ratePlan === 'VPO') return { channel: 'VPO', label: VPO_LABEL };
  const sourceId = raw.sourceID?.trim();
  if (!sourceId) return null;
  if (sourceId === BOOKING_ENGINE_SOURCE_ID) return { channel: 'WEBSITE', label: WEBSITE_LABEL };
  const label = raw.sourceName?.trim() || sourceId;
  return { channel: sourceId.startsWith(OTA_SOURCE_PREFIX) ? 'OTA' : 'DIRECT', label };
}

/** Manual stays are Kachava's; a linked stay not re-synced since origins exist is null. */
export function stayOriginOf(stay: Pick<StayAggregate, 'pms'>): BookingOrigin | null {
  if (!stay.pms) return { channel: 'MANUAL', label: MANUAL_LABEL };
  return stay.pms.origin ? { ...stay.pms.origin } : null;
}

/** Known VPO rate ids only grow: a VPO booking keeps its plan after the rate stops selling. */
export function mergeVpoRateIds(stored: readonly string[] | undefined, fetched: readonly string[]): string[] {
  const ids = [...(stored ?? []), ...fetched].map((id) => String(id).trim()).filter(Boolean);
  return [...new Set(ids)].sort();
}
