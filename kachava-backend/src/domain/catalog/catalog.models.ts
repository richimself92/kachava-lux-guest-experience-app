import type { ReservationSource } from '../stays/reservation-source';
import type { ServiceQuestion } from './service-questions';
import { Department } from '../models/stay.models';

/**
 * Service catalog model (ADR-009). A service is what the guest sees in a section; its items are
 * the menu/products/options/vehicles. Everything is created from the admin: nothing is preloaded.
 */
export const SERVICE_SECTIONS = ['IN_VILLA', 'DINING', 'EXPERIENCES', 'WELLNESS', 'TRANSPORTATION'] as const;
export type ServiceSection = (typeof SERVICE_SECTIONS)[number];

/** The template that decides which type-specific block the service carries. */
export const SERVICE_KINDS = [
  'BAR',
  'BREAKFAST',
  'SPECIAL_MENU',
  'VILLA_STOCKING',
  'EXPERIENCE',
  'WELLNESS',
  'PREFERENCE',
  'TRANSPORT',
] as const;
export type ServiceKind = (typeof SERVICE_KINDS)[number];

export const USAGE_TYPES = ['ORDER', 'BOOKING', 'PREFERENCE', 'TRIP'] as const;
export type UsageType = (typeof USAGE_TYPES)[number];

export const PRICING_MODES = ['INCLUDED', 'FIXED', 'PER_PERSON', 'PER_UNIT', 'PER_HOUR', 'ON_REQUEST'] as const;
export type PricingMode = (typeof PRICING_MODES)[number];

/** How an item is priced: per unit (ITEM) or per ounce of each portion (OZ, proteins). */
export const PRICING_UNITS = ['ITEM', 'OZ'] as const;
export type PricingUnit = (typeof PRICING_UNITS)[number];

export const CATALOG_STATUSES = ['ACTIVE', 'DISABLED'] as const;
export type CatalogStatus = (typeof CATALOG_STATUSES)[number];

export const WEEKDAYS = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'] as const;
export type Weekday = (typeof WEEKDAYS)[number];

export const OFFERED_WHEN = ['BEFORE_ARRIVAL', 'DURING_STAY', 'BOTH'] as const;
export type OfferedWhen = (typeof OFFERED_WHEN)[number];

/** Stay rate plans: STANDARD (room rate) or VPO (5D/4N package). */
export const RATE_PLANS = ['STANDARD', 'VPO'] as const;
export type RatePlan = (typeof RATE_PLANS)[number];

/** Choice groups are free codes (e.g. BESPOKE_CHOICE); options pick one side of the group. */
export const PACKAGE_CODE_PATTERN = /^[A-Z][A-Z0-9_]{0,39}$/;

/**
 * Staff-set: this service is included in stays whose reservation came from `source` (ADR-015).
 * `quantity` units (per night when `perNight`; transport counts round trips), optionally only
 * `itemId`, optionally as one `choiceOption` of a `choiceGroup` (alternatives such as golf OR massages).
 */
export interface PackageInclusion {
  source: ReservationSource;
  quantity: number;
  perNight: boolean;
  choiceGroup: string | null;
  choiceOption: string | null;
  itemId: string | null;
}

export const WELLNESS_LOCATIONS = ['VILLA', 'SPA', 'BOTH'] as const;
export const SELECTION_MODES = ['SINGLE', 'MULTIPLE'] as const;
export const TRANSPORT_PRICE_BASIS = ['PER_TRIP', 'PER_VEHICLE'] as const;

/** Visible text is always bilingual; a missing translation is an empty string, never auto-filled. */
export interface LocalizedText {
  en: string;
  es: string;
}

/** An uploaded photo: the `storagePath` returned by `POST /admin/uploads/sign` (under `catalog/`). */
export interface CatalogImage {
  storagePath: string;
  alt: LocalizedText;
  /** Staff confirmed Kachava may use this photo. */
  usageRightsConfirmed: boolean;
}

export const GALLERY_MAX_IMAGES = 8;

/** The photo shown above the items of one item category (e.g. a Villa Pre-Stocking aisle). */
export interface CategoryCover {
  /** The item category exactly as stored on the items ("English | Español"). */
  category: string;
  image: CatalogImage;
}

export const CATEGORY_COVERS_MAX = 40;

export interface ServicePricing {
  mode: PricingMode;
  /** USD amount; null for INCLUDED / ON_REQUEST or when every item carries its own price. */
  amount: number | null;
  currency: 'USD';
  chargeToFolio: boolean;
  note: LocalizedText;
}

export interface TimeSlot {
  start: string;
  end: string;
}

export interface ServiceAvailability {
  weekdays: Weekday[];
  timeSlots: TimeSlot[];
  blockedDates: string[];
  minLeadHours: number | null;
  cancellationHours: number | null;
  minGuests: number | null;
  maxGuests: number | null;
  durationMinutes: number | null;
  offeredWhen: OfferedWhen | null;
  /** Villas served in the same date and time slot (e.g. two chefs = 2); absent/null = no limit. */
  maxBookingsPerSlot?: number | null;
  /** Guest bookings are confirmed at once when their slot is free (e.g. breakfast); absent = staff confirm. */
  autoConfirm?: boolean;
}

export interface ServiceGuestInfo {
  includes: LocalizedText;
  excludes: LocalizedText;
  whatToBring: LocalizedText;
  location: LocalizedText;
  restrictions: LocalizedText;
  cancellationPolicy: LocalizedText;
  /** Terms & conditions the guest must accept before ordering ("" in both languages = none). */
  terms: LocalizedText;
}

/** Which inputs the guest form asks for. */
export interface ServiceGuestForm {
  date: boolean;
  time: boolean;
  guests: boolean;
  notes: boolean;
  dietary: boolean;
  health: boolean;
}

/** Staff-only; never returned to guests. */
export interface ServiceOperation {
  providerId: string | null;
  responsibleDepartment: Department | null;
  responsibleStaffId: string | null;
  requiresConfirmation: boolean;
  internalInstructions: string;
}

export interface BarDetails {
  ageConfirmationRequired: boolean;
  /**
   * Free mixers the guest picks per bottle (Lux Bar: 6); the service's items priced at 0 are the
   * mixers. Null/absent = no mixer allowance (older documents have none).
   */
  mixersPerBottle?: number | null;
}

export interface DiningDetails {
  pairingAvailable: boolean;
}

export interface StockingDetails {
  maxPerItem: number | null;
  orderDeadlineHoursBeforeCheckIn: number | null;
  /** The guest must say whether comparable substitutes may be bought. */
  askSubstitutions: boolean;
}

export interface ItineraryStep {
  title: LocalizedText;
  description: LocalizedText;
  durationMinutes: number | null;
}

export interface ExperienceDetails {
  itinerary: ItineraryStep[];
  meetingPoint: LocalizedText;
  languages: string[];
  minAge: number | null;
}

export interface WellnessDetails {
  location: (typeof WELLNESS_LOCATIONS)[number] | null;
  healthQuestions: LocalizedText[];
  contraindications: LocalizedText;
}

export interface PreferenceDetails {
  selection: (typeof SELECTION_MODES)[number];
  changeDeadlineHours: number | null;
}

export interface TransportDetails {
  /** Airport codes configured in Settings. */
  airportCodes: string[];
  priceBasis: (typeof TRANSPORT_PRICE_BASIS)[number] | null;
  flightDetailsRequired: boolean;
}

/** Exactly one block is set: the one matching `kind` (see KIND_DETAIL_FIELD). */
export interface ServiceKindDetails {
  bar: BarDetails | null;
  dining: DiningDetails | null;
  stocking: StockingDetails | null;
  experience: ExperienceDetails | null;
  wellness: WellnessDetails | null;
  preference: PreferenceDetails | null;
  transport: TransportDetails | null;
}

export type KindDetailField = keyof ServiceKindDetails;

export const KIND_DETAIL_FIELD: Record<ServiceKind, KindDetailField> = {
  BAR: 'bar',
  BREAKFAST: 'dining',
  SPECIAL_MENU: 'dining',
  VILLA_STOCKING: 'stocking',
  EXPERIENCE: 'experience',
  WELLNESS: 'wellness',
  PREFERENCE: 'preference',
  TRANSPORT: 'transport',
};

export interface AuditTrail {
  createdAt: string;
  createdBy: string;
  updatedAt: string;
  updatedBy: string;
}

export interface CatalogService extends ServiceKindDetails, AuditTrail {
  serviceId: string;
  kind: ServiceKind;
  section: ServiceSection;
  category: string | null;
  usageType: UsageType;
  name: LocalizedText;
  shortDescription: LocalizedText;
  description: LocalizedText;
  tags: string[];
  order: number;
  featured: boolean;
  cover: CatalogImage | null;
  gallery: CatalogImage[];
  pricing: ServicePricing;
  availability: ServiceAvailability;
  guestInfo: ServiceGuestInfo;
  guestForm: ServiceGuestForm;
  operation: ServiceOperation;
  status: CatalogStatus;
  /** Rate plans that include this service (absent on older services = none). */
  packageInclusions?: PackageInclusion[];
  /** Extra questions asked when booking (absent on older services = none). See service-questions.ts. */
  questions?: ServiceQuestion[];
  /** One cover per item category (absent on older services = none); items then need no photo. */
  categoryCovers?: CategoryCover[];
}

export interface VehicleCapacity {
  passengers: number;
  /** Large suitcases. */
  luggage: number;
  /** Carry-ons besides the large suitcases (absent = none). */
  carryOn?: number;
}

export interface CatalogItem extends AuditTrail {
  itemId: string;
  serviceId: string;
  name: LocalizedText;
  description: LocalizedText;
  /** Grouping inside the service: bar category, menu course, product family... */
  category: string | null;
  image: CatalogImage | null;
  /** Own price; null means the service pricing applies. */
  priceUSD: number | null;
  tags: string[];
  dietaryTags: string[];
  allergens: string[];
  origin: string | null;
  unit: string | null;
  storage: string | null;
  capacity: VehicleCapacity | null;
  /** Bookable only at time slots starting inside this window (absent/null = any slot). */
  timeWindow?: TimeSlot | null;
  order: number;
  status: CatalogStatus;
  /** Admin-only supplier code, unique within the service. */
  sku: string | null;
  /** Admin-only net cost in MXN (per oz when pricingUnit is OZ). */
  netCostMXN: number | null;
  /** Admin-only supplier product page. */
  sourceUrl: string | null;
  /** With OZ, `priceUSD` is USD per ounce and guests pick portions of `portionOzOptions` ounces. */
  pricingUnit: PricingUnit;
  portionOzOptions: number[];
}

/** What an order/booking stores about the service at the moment the guest asked for it. */
export interface ServiceSnapshot {
  serviceId: string;
  serviceName: LocalizedText;
  section: ServiceSection;
  usageType: UsageType;
  pricingMode: PricingMode;
  chargeToFolio: boolean;
  currency: 'USD';
  lines: Array<{
    itemId: string | null;
    name: LocalizedText;
    unitPriceUSD: number | null;
    quantity: number;
    lineTotalUSD: number | null;
    /** Absent on snapshots captured before weight pricing (read as ITEM / null). */
    pricingUnit?: PricingUnit;
    ozPerPortion?: number | null;
  }>;
  totalUSD: number | null;
  capturedAt: string;
}
