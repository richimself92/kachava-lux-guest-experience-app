/** Cloudbeds (PMS) reservation sync: contract in docs/cloudbeds-sync/PLAN.md. */
export const PMS_PROVIDER = 'CLOUDBEDS' as const;
export type PmsProvider = typeof PMS_PROVIDER;

/** Raw Cloudbeds statuses that still need a villa (a reservation with no Kachava stay yet). */
export const PMS_OPEN_STATUSES: readonly string[] = ['not_confirmed', 'confirmed', 'checked_in'];
export const PMS_CANCELED_STATUS = 'canceled';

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
  guestList?: Record<string, CloudbedsGuest>;
  rooms?: Array<{ roomTypeName?: string | null }>;
}

export interface CloudbedsGuest {
  guestEmail?: string | null;
  guestPhone?: string | null;
  guestCellPhone?: string | null;
  isMainGuest?: boolean;
}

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
  roomTypeName: string | null;
  sourceName: string | null;
  modifiedAt: string;
  syncedAt: string;
  stayId: string | null;
  inboxStatus: PmsInboxStatus;
}

/** `StayRecord.pms`: the Cloudbeds reservation a stay was created from. */
export interface StayPmsLink {
  provider: PmsProvider;
  reservationId: string;
  syncedAt: string;
  conflict: string | null;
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
  lastSyncStatus: 'OK' | 'ERROR' | null;
  lastSyncSummary: PmsSyncSummary | null;
  lastError: string | null;
}

/** Wire shape: stored settings plus `configured` (read-only: the API key is present). */
export interface PmsSettingsView extends PmsSettings {
  configured: boolean;
}

export function defaultPmsSettings(): PmsSettings {
  return {
    autoSync: false,
    intervalMinutes: 60,
    lastSyncAt: null,
    lastSyncStatus: null,
    lastSyncSummary: null,
    lastError: null,
  };
}

export function emptySyncSummary(): PmsSyncSummary {
  return { fetched: 0, newPending: 0, updated: 0, cancelled: 0, conflicts: 0, dismissed: 0 };
}
