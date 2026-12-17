import type { WelcomeMark } from '../email/welcome-approval';
import type { WelcomeEmailRecord } from '../email/welcome-email';
import type { GuestCelebration, GuestPets } from '../stays/guest-extras';
import { RatePlan } from '../catalog/catalog.models';
import { StayPmsLink } from '../pms/pms.models';
import { PackageEntitlement } from '../stays/package-entitlements';
import type { StaySource } from '../stays/reservation-source';
export type StayLifecycleStatus =
  | 'PRE_ARRIVAL'
  | 'ACTIVE_STAY'
  | 'CHECKED_OUT'
  | 'EXPIRED'
  | 'CANCELLED';

export const RBAC_ROLES = ['HOST_ADMIN', 'CONCIERGE_STAFF', 'DEPARTMENT_COORDINATOR'] as const;
export type RbacRole = (typeof RBAC_ROLES)[number];

export const DEPARTMENTS = [
  'CONCIERGE',
  'CULINARY',
  'MARINE',
  'TRANSPORT',
  'HOUSEKEEPING',
  'ENGINEERING',
  'WELLNESS',
] as const;
export type Department = (typeof DEPARTMENTS)[number];

export type AlertCategory =
  | 'CONCIERGE'
  | 'BOOKING'
  | 'LARDER'
  | 'TRANSFER'
  | 'MIDSTAY'
  | 'CHECKIN'
  | 'CHECKOUT'
  | 'DIETARY'
  | 'RESERVATION';

export type AlertSeverity = 'NORMAL' | 'HIGH' | 'URGENT';

export interface GuestProfile {
  name: string;
  lastNameNormalized: string;
  partner: string;
  celebration: string;
  folioCard: string;
  dietaryProfile: string;
  allergies: string;
  inVillaBar: string;
  communicationPref: string;
  phone: string;
  email: string;
  /** Staff typed the email: the Cloudbeds sync keeps it and OTA guests can be emailed (staff-only). */
  emailSetByStaff?: boolean;
  avatarUrl: string;
  /** Guest language (e.g. `en`, `es`) set by staff; null/absent when unknown. */
  language?: string | null;
}

export interface StayStatusChange {
  from: StayLifecycleStatus;
  to: StayLifecycleStatus;
  at: string;
  by: string;
  reason: string | null;
}

export interface HostInfo {
  staffId: string;
  name: string;
  shortName: string;
  role: string;
  avatarUrl: string;
  whatsappPhone: string;
  isOnline: boolean;
}

export interface VillaAccess {
  digitalKeyStatus: 'ACTIVE' | 'INACTIVE';
  wifiSsid: string;
  wifiPasscode: string;
  climateTempF: number;
  plungePoolTempF: number;
  humidityPercent: number;
  emergencyContact: string;
}

export interface FlightTransfer {
  arrivalDate?: string;
  arrivalAirport: string;
  airline: string;
  flightNumber: string;
  arrivalTime?: string;
  terminal?: string;
  estimatedLanding: string;
  partySize: number;
  luggageCount?: number;
  luggageChecked: number;
  luggageCarryOn: number;
  notes?: string;
  status: string;
  assignedStaffId: string;
  assignedStaffName?: string;
  assignedDriver: string;
  assignedDepartment: Department;
  notifiedAt: string | null;
  driverRole: string;
  driverPhone: string;
  driverAvatarUrl: string;
  vehicleModel: string;
  fleetNumber: string;
  meetingPoint?: string;
  departureFlightNumber: string;
  departureRoute: string;
  departureTimeLabel: string;
  lateCheckoutRequested: boolean;
  adminDispatchNotes: string;
}

export interface Personalization {
  currentStep: number;
  tripPurpose: string;
  occasionDetails: string;
  selectedInterests: string[];
  dietary: string;
  dietaryAllergies?: string[];
  allergies: string;
  villaScent: string;
  scentProfile?: string;
  pillowType: string;
  pillowSelection?: string;
  temperatureCurve?: string;
  lightingRhythm?: string;
  housekeepingCadence?: string;
  commChannel: string;
  /** The guest's celebration, from 1.2 Preferences (absent = not answered). */
  celebration?: GuestCelebration | null;
  /** Whether the guest travels with pets, and which (absent = not answered). */
  pets?: GuestPets | null;
  updatedAt: string;
}

export interface FolioSummary {
  complimentarySavingsUSD: number;
  incidentalsSubtotalUSD: number;
  ecologicalLevyUSD: number;
  finalSettledTotalUSD: number;
  paymentStatus: 'PRE_AUTHORIZED' | 'SETTLED' | 'WAIVED';
  isCheckedOut: boolean;
  checkedOutAt: string | null;
  approvedByStaffId: string | null;
}

/** CHECKED_IN: the stay moved in-house; VILLA_PREPARING: the host finalizes at the villa welcome. */
export type DigitalCheckInOutcome = 'CHECKED_IN' | 'VILLA_PREPARING' | 'AWAITING_ARRIVAL';

export interface DigitalCheckIn {
  status: 'NOT_STARTED' | 'COMPLETED';
  completedAt?: string;
  outcome?: DigitalCheckInOutcome;
  /** Private `/private/stays/<stayId>/concierge/identity-document/...` upload; staff-only. */
  idDocumentStoragePath?: string | null;
  guestConfirmedDetails?: boolean;
  /** Everyone on the reservation, lead guest first (staff-only: passport data). */
  partyGuests?: PartyGuest[];
}

/** One person of the reservation as registered at check-in ('' / null = not given). */
export interface PartyGuest {
  fullName: string;
  nationality: string;
  /** YYYY-MM-DD. */
  dateOfBirth: string | null;
  passportNumber: string;
  /** Private `/private/stays/<stayId>/concierge/identity-document/...` upload; staff-only. */
  passportPhotoPath: string | null;
}

export interface ReleaseWaiver {
  signed: boolean;
  signedByName?: string;
  signedAt?: string;
}

export interface StayRecord {
  stayId: string;
  guestTokenUuid: string;
  magicLinkUrl?: string;
  status: StayLifecycleStatus;
  villaId: string;
  villaName: string;
  suiteName: string;
  sqft: string;
  stayDatesLabel: string;
  checkInDate?: string;
  checkOutDate?: string;
  checkInTimestamp: string;
  checkOutTimestamp: string;
  nights: number;
  guestsCount: number;
  selectedSignaturePrivilege: 'massage' | 'golf';
  guestProfile: GuestProfile;
  hostInfo: HostInfo;
  villaAccess: VillaAccess;
  flightTransfer: FlightTransfer;
  personalization: Personalization;
  folioSummary: FolioSummary;
  /** Staff-only notes (never in the guest view). */
  internalNotes?: string;
  /** Staff check-in / check-out / cancel moves (absent on older stays). */
  statusHistory?: StayStatusChange[];
  cancellationReason?: string | null;
  /** ADR-012 signal doc id (`s_<uuid>`), rotated with the guest token; absent on older stays. */
  realtimeChannelId?: string;
  /** When staff last read the guest conversation (Messages inbox); absent = never. */
  conversationReadAt?: string | null;
  /** Guest journey tasks skipped with "Not now" (`<step>:<taskId>`); absent on older stays. */
  skippedTaskIds?: string[];
  /** Guest journey tasks the guest marked done without a request (e.g. "I arrange my own"). */
  completedTaskIds?: string[];
  /** Cloudbeds reservation this stay was created from; absent on stays created in Kachava. */
  pms?: StayPmsLink;
  /** Rate plan (absent on older stays = STANDARD); follows `source` (DIRECT_VPO = VPO). */
  ratePlan?: RatePlan;
  /** Where the reservation came from (ADR-015); absent on older stays (see stayReservationSource). */
  source?: StaySource;
  /** Party split checked against the villa policy; `guestsCount` = adults + children under 3. */
  adultsCount?: number;
  childrenUnder3Count?: number;
  /** Booking reference shown to staff (e.g. the Cloudbeds reservation id). */
  reservationCode?: string | null;
  /** What the rate plan includes and how much was used (absent on older stays = none). */
  packageEntitlements?: PackageEntitlement[];
  /** Guest digital check-in (absent = not started). */
  digitalCheckIn?: DigitalCheckIn;
  /** Release & villa liability waiver signature (absent = not signed). */
  releaseWaiver?: ReleaseWaiver;
  /** When the guest asked for express check-out (staff still close the folio and check out). */
  selfCheckOutRequestedAt?: string | null;
  /** Last welcome email attempt (staff-only; absent = never sent). */
  welcomeEmail?: WelcomeEmailRecord | null;
  /** What staff did about the welcome outside the app (staff-only; absent/null = nothing). */
  welcomeMark?: WelcomeMark | null;
  createdAt: string;
  updatedAt: string;
}
