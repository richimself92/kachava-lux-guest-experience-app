import type { RatePlan } from '../catalog/catalog.models';
import type { BookingOrigin } from '../pms/booking-origin';
import type { StayPmsLink } from '../pms/pms.models';

/**
 * Where a stay's reservation came from decides what it includes (ADR-015): an OTA, a marketing
 * agency, a direct booking at the Standard rate or the direct VPO package.
 */
export const RESERVATION_SOURCES = ['OTA', 'MARKETING_AGENCY', 'DIRECT_STANDARD', 'DIRECT_VPO'] as const;
export type ReservationSource = (typeof RESERVATION_SOURCES)[number];

export const OTA_CHANNELS = ['AIRBNB', 'BOOKING_COM', 'EXPEDIA', 'OTHER_OTA'] as const;
export type OtaChannel = (typeof OTA_CHANNELS)[number];

/** VPO guests get the all-inclusive package experience; everyone else books à la carte. */
export type ExperienceMode = 'PACKAGE' | 'A_LA_CARTE';

export interface StaySource {
  source: ReservationSource;
  /** OTA only. */
  otaChannel: OtaChannel | null;
  /** MARKETING_AGENCY only. */
  agencyName: string | null;
  /** Cloudbeds could not tell (no source, or phone / email / walk-in): staff should confirm it. */
  needsReview: boolean;
  /** Staff set it: the Cloudbeds sync no longer changes it. */
  setByStaff: boolean;
}

export type StaySourceInput = { source: ReservationSource; otaChannel?: OtaChannel | null; agencyName?: string | null };

const OTA_NAME_PATTERNS: Array<[RegExp, OtaChannel]> = [
  [/airbnb/i, 'AIRBNB'],
  [/booking/i, 'BOOKING_COM'],
  [/expedia/i, 'EXPEDIA'],
];

export function otaChannelOf(sourceName: string): OtaChannel {
  return OTA_NAME_PATTERNS.find(([pattern]) => pattern.test(sourceName))?.[1] ?? 'OTHER_OTA';
}

function sourceOf(source: ReservationSource, rest: Partial<StaySource> = {}): StaySource {
  return { source, otaChannel: null, agencyName: null, needsReview: false, setByStaff: false, ...rest };
}

/** Cloudbeds origin → source; anything it cannot tell defaults to DIRECT_STANDARD, flagged for review. */
export function sourceFromOrigin(origin: BookingOrigin | null): StaySource {
  switch (origin?.channel) {
    case 'VPO': return sourceOf('DIRECT_VPO');
    case 'OTA': return sourceOf('OTA', { otaChannel: otaChannelOf(origin.label) });
    case 'AGENCY': return sourceOf('MARKETING_AGENCY', { agencyName: origin.label });
    case 'WEBSITE': return sourceOf('DIRECT_STANDARD');
    case 'MANUAL': return sourceOf('DIRECT_STANDARD');
    default: return sourceOf('DIRECT_STANDARD', { needsReview: true });
  }
}

/** A staff choice: only the detail of its own source is kept, and it is no longer under review. */
export function staffSource(input: StaySourceInput): StaySource {
  return sourceOf(input.source, {
    otaChannel: input.source === 'OTA' ? input.otaChannel ?? 'OTHER_OTA' : null,
    agencyName: input.source === 'MARKETING_AGENCY' ? input.agencyName?.trim() || null : null,
    setByStaff: true,
  });
}

/** Older clients still send a rate plan: VPO is the direct package, STANDARD a direct booking. */
export function sourceFromRatePlan(ratePlan: RatePlan): StaySource {
  return staffSource({ source: ratePlan === 'VPO' ? 'DIRECT_VPO' : 'DIRECT_STANDARD' });
}

/** A new stay: what staff chose, else the legacy plan, else its Cloudbeds origin, else a direct booking. */
export function newStaySource(
  input: Partial<StaySourceInput> & { ratePlan?: RatePlan },
  pms?: { linked: true; origin: BookingOrigin | null },
): StaySource {
  if (input.source) return staffSource(input as StaySourceInput);
  if (input.ratePlan) return sourceFromRatePlan(input.ratePlan);
  if (pms) return sourceFromOrigin(pms.origin);
  return staffSource({ source: 'DIRECT_STANDARD' });
}

/** The Cloudbeds sync never overrides staff. */
export function syncedSource(current: StaySource | undefined, origin: BookingOrigin | null): StaySource {
  return current?.setByStaff ? current : sourceFromOrigin(origin);
}

export function ratePlanOfSource(source: ReservationSource): RatePlan {
  return source === 'DIRECT_VPO' ? 'VPO' : 'STANDARD';
}

export function experienceModeOf(source: ReservationSource): ExperienceMode {
  return source === 'DIRECT_VPO' ? 'PACKAGE' : 'A_LA_CARTE';
}

/** The stored source; stays written before ADR-015 derive it from their rate plan and origin. */
export function stayReservationSource(stay: { source?: StaySource; ratePlan?: RatePlan; pms?: StayPmsLink }): StaySource {
  if (stay.source) return stay.source;
  if (stay.ratePlan === 'VPO') return sourceOf('DIRECT_VPO');
  if (!stay.pms) return sourceOf('DIRECT_STANDARD');
  return sourceFromOrigin(stay.pms.origin ?? null);
}
