import { CloudbedsReservation, CloudbedsRoom } from '../../src/domain/pms/pms.models';
import {
  PmsDateRange,
  PmsFetchWindow, PmsReservationsPort, PmsUnavailableError } from '../../src/domain/ports/pms.ports';

/** Test-only PMS port: returns `reservations` / `rooms` (or throws `failure`) and records every window. */
export class FakePmsReservations implements PmsReservationsPort {
  reservations: CloudbedsReservation[] = [];
  rooms: CloudbedsRoom[] = [];
  failure: PmsUnavailableError | null = null;
  readonly windows: PmsFetchWindow[] = [];
  /** Cloudbeds rate ids per promo code (`getRatePlans?promoCode=`). */
  promoRates: Record<string, string[]> = {};
  readonly rateQueries: Array<{ promoCode: string; startDate: string; endDate: string }> = [];
  /** Thrown by the promo rate lookup only (Cloudbeds answers "No rate found" for some ranges). */
  promoFailure: PmsUnavailableError | null = null;

  constructor(private readonly configured = true) {}

  isConfigured(): boolean {
    return this.configured;
  }

  async fetchReservations(window: PmsFetchWindow): Promise<CloudbedsReservation[]> {
    this.windows.push({ ...window });
    if (this.failure) throw this.failure;
    return structuredClone(this.reservations);
  }

  async fetchRateIdsForPromoCode(promoCode: string, range: PmsDateRange): Promise<string[]> {
    this.rateQueries.push({ promoCode, ...range });
    if (this.failure) throw this.failure;
    if (this.promoFailure) throw this.promoFailure;
    return [...(this.promoRates[promoCode] ?? [])];
  }

  async fetchRooms(): Promise<CloudbedsRoom[]> {
    if (this.failure) throw this.failure;
    return structuredClone(this.rooms);
  }
}
