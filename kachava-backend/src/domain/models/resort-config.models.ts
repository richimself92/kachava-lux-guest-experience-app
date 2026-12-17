import { AuditTrail, CatalogImage, LocalizedText } from '../catalog/catalog.models';
import { defaultPmsSettings, PmsRoom, PmsSettings } from '../pms/pms.models';
import { DEFAULT_OFFICE_HOURS, OfficeHours } from '../time/office-hours';
import { emptyPortalContent, PortalContent } from '../portal/portal-content';

/** Configuration entities created from the admin. Nothing here has a value preloaded in code. */
export const VILLA_OPERATIONAL_STATUSES = ['AVAILABLE', 'OCCUPIED', 'CLEANING', 'MAINTENANCE', 'BLOCKED'] as const;
export const VILLA_HOUSEKEEPING_STATUSES = ['CLEAN', 'DIRTY', 'IN_PROGRESS'] as const;
export const VILLA_MAINTENANCE_STATUSES = ['OK', 'ISSUE_REPORTED', 'IN_MAINTENANCE'] as const;

export type VillaOperationalStatus = (typeof VILLA_OPERATIONAL_STATUSES)[number];
export type VillaHousekeepingStatus = (typeof VILLA_HOUSEKEEPING_STATUSES)[number];
export type VillaMaintenanceStatus = (typeof VILLA_MAINTENANCE_STATUSES)[number];

export interface Villa extends AuditTrail {
  villaId: string;
  name: string;
  category: string;
  /** Maximum number of guests. */
  capacity: number;
  wifi: { ssid: string; password: string };
  operationalStatus: VillaOperationalStatus;
  housekeepingStatus: VillaHousekeepingStatus;
  maintenanceStatus: VillaMaintenanceStatus;
  maintenanceNote: string;
  isActive: boolean;
  /** The Cloudbeds room this villa stands for (unique per roomId); absent/null = not mapped. */
  pmsRoom?: PmsRoom | null;
  /** Residence facts (absent on villas created before Phase 2). */
  bedrooms?: number | null;
  bathrooms?: number | null;
  areaSqFt?: number | null;
  /** Occupancy policy; when both are set they replace `capacity` for stay validation. */
  maxAdults?: number | null;
  maxChildrenUnder3?: number | null;
  /** Catalog upload (`catalog/...`) or its bare storage path; null = the guest app's default photo. */
  heroImage?: CatalogImage | string | null;
  highlights?: LocalizedText | null;
}

export interface TransportProvider extends AuditTrail {
  providerId: string;
  name: string;
  phone: string;
  email: string;
  isActive: boolean;
}

export interface AirportSetting {
  code: string;
  name: string;
  departureBufferHours: number;
  isActive: boolean;
}

/** House policies and the fees applied to a stay (percentages are 0–100). */
export interface StayPolicies {
  /** `HH:mm` resort time. */
  quietHoursStart: string;
  quietHoursEnd: string;
  maxPets: number;
  petsMaxCombinedLbs: number;
  smokingAllowed: boolean;
  eventsOnRequest: boolean;
  securityDepositUsdPerNight: number;
  securityDepositMaxNights: number;
  serviceFeePercent: number;
  vatPercent: number;
  lodgingTaxPercent: number;
  sanitationFeeUsdPerPerson: number;
}

/**
 * Resort settings. A null/empty value means "not configured yet"; only Cloudbeds, the digital
 * check-in options and the office hours have code defaults.
 */
export interface ResortSettings {
  checkInTime: string | null;
  checkOutTime: string | null;
  timeZone: string | null;
  airports: AirportSetting[];
  transportAlertLeadHours: number | null;
  /** Cloudbeds sync: staff options plus the last run's outcome. */
  pms: PmsSettings;
  /** Digital check-in / express check-out (defaults: window 2 days, clean-villa gate on, rest off). */
  checkInDaysBeforeArrival: number;
  allowGuestIdUpload: boolean;
  requireReleaseWaiver: boolean;
  releaseWaiverText: LocalizedText;
  autoCheckInRequiresCleanVilla: boolean;
  allowSelfCheckOut: boolean;
  /** Guest Home content (welcome, directory, map, featured slides, contact & socials); empty until set. */
  portalContent: PortalContent;
  /** House policies, deposit and fees; null until configured. */
  stayPolicies: StayPolicies | null;
  /** When staff answer guests; only a warning when approving welcome emails outside them. */
  officeHours: OfficeHours;
  updatedAt: string | null;
  updatedBy: string | null;
}

export function unconfiguredSettings(): ResortSettings {
  return {
    checkInTime: null,
    checkOutTime: null,
    timeZone: null,
    airports: [],
    transportAlertLeadHours: null,
    pms: defaultPmsSettings(),
    ...defaultGuestCheckInSettings(),
    portalContent: emptyPortalContent(),
    stayPolicies: null,
    officeHours: { ...DEFAULT_OFFICE_HOURS },
    updatedAt: null,
    updatedBy: null,
  };
}

export type GuestCheckInSettings = Pick<
  ResortSettings,
  | 'checkInDaysBeforeArrival'
  | 'allowGuestIdUpload'
  | 'requireReleaseWaiver'
  | 'releaseWaiverText'
  | 'autoCheckInRequiresCleanVilla'
  | 'allowSelfCheckOut'
>;

export function defaultGuestCheckInSettings(): GuestCheckInSettings {
  return {
    checkInDaysBeforeArrival: 2,
    allowGuestIdUpload: false,
    requireReleaseWaiver: false,
    releaseWaiverText: { en: '', es: '' },
    autoCheckInRequiresCleanVilla: true,
    allowSelfCheckOut: false,
  };
}
