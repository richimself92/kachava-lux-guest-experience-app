import { RatePlan } from '../catalog/catalog.models';
import { BookingOrigin, PmsBookingChannel } from './booking-origin';
/** Cloudbeds (PMS) reservation sync: contract in docs/cloudbeds-sync/PLAN.md. */
export const PMS_PROVIDER = 'CLOUDBEDS' as const;
export type PmsProvider = typeof PMS_PROVIDER;

/** Raw Cloudbeds statuses that still need a villa (a reservation with no Kachava stay yet). */
export const PMS_OPEN_STATUSES: readonly string[] = ['not_confirmed', 'confirmed', 'checked_in'];
export const PMS_CANCELED_STATUS = 'canceled';
export const PMS_NOT_CONFIRMED_STATUS = 'not_confirmed';

export const PMS_INBOX_STATUSES = ['PENDING', 'LINKED', 'DISMISSED'] as const;
export type PmsInboxStatus = (typeof PMS_INBOX_STATUSES)[number];

export const PMS_SYNC_INTERVALS = [15, 30, 60, 180, 360, 720, 1440] as const;
export type PmsSyncInterval = (typeof PMS_SYNC_INTERVALS)[number];

export const PMS_DATES_OVERLAP = 'DATES_OVERLAP';

/** One `getReservations` item (Cloudbeds API v1.3); counts arrive as strings. */
export interface CloudbedsReservation {
  reservationID: string;
  status: string;
  startDate: string;
  endDate: string;
  guestName: string;
  adults: string | number;
  children: string | number;
  dateModified: string;
  sourceName?: string | null;
  /** `ss-*` third-party (OTA) source, `s-1` booking engine, other `s-*` internal sources. */
  sourceID?: string | null;
  guestList?: Record<string, CloudbedsGuest>;
  /** `roomID` is "" while Cloudbeds has not assigned a physical room yet. */
  /** Each room carries the guest staying in it (`guestID` keys `guestList`); the holder may differ. */
  rooms?: Array<{
    roomID?: string | null;
    roomName?: string | null;
    roomTypeName?: string | null;
    guestID?: string | null;
    guestName?: string | null;
  }>;
}

/** One physical room from `getRooms` (Cloudbeds API v1.3). */
export interface CloudbedsRoom {
  roomID: string;
  roomName: string;
  roomTypeName: string;
  maxGuests?: number;
}

/** The Cloudbeds room a Kachava villa stands for (`Villa.pmsRoom`, `GET /admin/pms/rooms`). */
export interface PmsRoom {
  roomId: string;
  roomName: string;
  roomTypeName: string;
}

export interface CloudbedsGuest {
  guestEmail?: string | null;
  /** Undocumented format; only a two-letter code is used. */
  guestCountry?: string | null;
  guestPhone?: string | null;
  guestCellPhone?: string | null;
  isMainGuest?: boolean;
  /** Rooms booked for this guest (`includeGuestsDetails`): the rate each one was booked on. */
  rooms?: CloudbedsGuestRoom[];
  unassignedRooms?: CloudbedsGuestRoom[];
}

export interface CloudbedsGuestRoom {
  rateID?: string | number | null;
  ratePlanName?: string | null;
}

/**
 * Promo code of the VPO package rate in Cloudbeds: the booking engine of www.vpo.kachavalux.com
 * books with it, and a reservation is VPO when a room was booked on a rate carrying it.
 */

/** `pms_reservations/{reservationId}`: the last synced copy of a Cloudbeds reservation. */
export interface PmsReservation {
  reservationId: string;
  provider: PmsProvider;
  status: string;
  guestName: string;
  email: string | null;
  phone: string | null;
  adults: number;
  children: number;
  checkIn: string;
  checkOut: string;
  /** First assigned Cloudbeds room, or null while unassigned. */
  roomId: string | null;
  roomTypeName: string | null;
  sourceName: string | null;
  /** Absent on rows synced before booking origins existed. */
  sourceId?: string | null;
  origin?: BookingOrigin<PmsBookingChannel> | null;
  modifiedAt: string;
  syncedAt: string;
  stayId: string | null;
  inboxStatus: PmsInboxStatus;
  /** VPO when a room was booked on a rate with the KACHAVAVPO promo code; absent on older rows (= STANDARD). */
  ratePlan?: RatePlan;
  ratePlanName?: string | null;
  /** Two-letter country of the main guest (upper case); null when unknown, absent on older rows. */
  guestCountry?: string | null;
}

/** `StayRecord.pms`: the Cloudbeds reservation a stay was created from. */
export interface StayPmsLink {
  provider: PmsProvider;
  reservationId: string;
  syncedAt: string;
  conflict: string | null;
  /** Where the reservation came from; Cloudbeds wins on every sync. Absent until synced. */
  origin?: BookingOrigin<PmsBookingChannel> | null;
  /** The party Cloudbeds last sent; while it stays the same, the split staff confirmed stands. */
  party?: { adults: number; children: number };
  /**
   * Cloudbeds children whose ages the Resort Host still has to confirm (Cloudbeds sends no ages;
   * only under-3s are free, older children count as adults). Cleared when staff edit the party.
   */
  childrenToConfirm?: number;
  /** Two-letter country of the main guest: only a hint for the email language. Staff-only. */
  guestCountry?: string | null;
  /** Cloudbeds has not confirmed the booking yet: staff are warned before welcoming the guest. Staff-only. */
  notConfirmed?: boolean;
}

export interface PmsSyncSummary {
  fetched: number;
  newPending: number;
  updated: number;
  cancelled: number;
  conflicts: number;
  dismissed: number;
}

/** Stored part of `ResortSettings.pms`. */
export interface PmsSettings {
  autoSync: boolean;
  intervalMinutes: PmsSyncInterval;
  lastSyncAt: string | null;
  /** Last run started by the scheduler; only it decides when the next one is due. */
  lastScheduledSyncAt?: string | null;
  lastSyncStatus: 'OK' | 'ERROR' | null;
  lastSyncSummary: PmsSyncSummary | null;
  lastError: string | null;
  /** Every rate id ever seen for the VPO promo codes (only grows; absent until the first sync). */
  vpoRateIds?: string[];
  /** How staff recognise a VPO booking (editable in Settings; absent = nothing is VPO). */
  vpoRule?: VpoRule;
  /** Cloudbeds sources that are marketing agencies (editable in Settings; absent = none). */
  agencyRule?: AgencyRule;
}

/** A booking comes from a marketing agency when its Cloudbeds source name is listed here (ADR-015). */
export interface AgencyRule {
  sourceNames: string[];
}

/** Trimmed, single-spaced, blank-free; names differing only in case count once (the first wins). */
export function normalizeAgencyRule(rule: Partial<AgencyRule> | undefined): AgencyRule {
  const names = (rule?.sourceNames ?? []).map((v) => v.trim().replace(/\s+/g, ' ')).filter(Boolean);
  const seen = new Set<string>();
  return { sourceNames: names.filter((n) => !seen.has(n.toUpperCase()) && !!seen.add(n.toUpperCase())) };
}

/** A booking is VPO when a room's rate plan name or promo code is listed here. */
export interface VpoRule {
  ratePlanNames: string[];
  promoCodes: string[];
}

/** Trimmed, blank-free, de-duplicated; promo codes upper-cased like Cloudbeds compares them. */
export function normalizeVpoRule(rule: Partial<VpoRule> | undefined): VpoRule {
  const clean = (values: string[] | undefined, upper: boolean) =>
    [...new Set((values ?? []).map((v) => v.trim().replace(/\s+/g, ' ')).map((v) => (upper ? v.toUpperCase() : v)).filter(Boolean))];
  return { ratePlanNames: clean(rule?.ratePlanNames, false), promoCodes: clean(rule?.promoCodes, true) };
}

/**
 * Wire shape: stored settings plus read-only `configured` (the API key is present) and
 * `checkEveryMinutes` (how often the Cloud Scheduler calls the sync route).
 */
export interface PmsSettingsView extends Omit<PmsSettings, 'vpoRateIds' | 'vpoRule' | 'agencyRule'> {
  configured: boolean;
  checkEveryMinutes: number;
  vpoRule: VpoRule;
  agencyRule: AgencyRule;
}

export function defaultPmsSettings(): PmsSettings {
  return {
    autoSync: false,
    intervalMinutes: 1440,
    lastSyncAt: null,
    lastSyncStatus: null,
    lastSyncSummary: null,
    lastError: null,
  };
}

export function emptySyncSummary(): PmsSyncSummary {
  return { fetched: 0, newPending: 0, updated: 0, cancelled: 0, conflicts: 0, dismissed: 0 };
}
