import { PaginatedResult } from '../../common/listing/list-query';
export { PmsUnavailableError } from '../pms/pms-errors';
import { CloudbedsReservation, CloudbedsRoom, PmsInboxStatus, PmsReservation } from '../pms/pms.models';

export const PMS_RESERVATIONS_PORT = Symbol('PMS_RESERVATIONS_PORT');
export const PMS_RESERVATION_REPOSITORY_PORT = Symbol('PMS_RESERVATION_REPOSITORY_PORT');

/** What to fetch: changes since an instant (ISO), or (first run) stays leaving on/after a date. */
export interface PmsFetchWindow {
  /** Property wall time `YYYY-MM-DD HH:mm:ss`: Cloudbeds reads it in the property's time zone, not UTC. */
  modifiedFrom?: string;
  checkOutFrom?: string;
}

/** Outbound read of PMS reservations (Cloudbeds). */
export interface PmsReservationsPort {
  /** False when no API key is configured: the sync is unavailable. */
  isConfigured(): boolean;
  /** Every reservation in the window, all pages; PmsUnavailableError on failure. */
  fetchReservations(window: PmsFetchWindow): Promise<CloudbedsReservation[]>;
  /** Every physical room of the property, all pages; PmsUnavailableError on failure. */
  fetchRooms(): Promise<CloudbedsRoom[]>;
  /** Ids of the rates whose rate plan carries `promoCode` in the range; PmsUnavailableError on failure. */
  fetchRateIdsForPromoCode(promoCode: string, range: PmsDateRange): Promise<string[]>;
}

/** ISO calendar days, `endDate` inclusive (Cloudbeds `getRatePlans`). */
export interface PmsDateRange {
  startDate: string;
  endDate: string;
}

export interface PmsReservationPageQuery {
  inboxStatus?: PmsInboxStatus;
  q?: string;
  direction: 'asc' | 'desc';
  page: number;
  pageSize: number;
}

/** `pms_reservations/{reservationId}`. */
export interface PmsReservationRepositoryPort {
  findById(reservationId: string): Promise<PmsReservation | null>;
  save(reservation: PmsReservation): Promise<void>;
  /** Filter by inbox status, search guest name / reservation id, ordered by check-in. */
  page(query: PmsReservationPageQuery): Promise<PaginatedResult<PmsReservation>>;
}
