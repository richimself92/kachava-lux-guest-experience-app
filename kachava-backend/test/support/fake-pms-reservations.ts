import { CloudbedsReservation, CloudbedsRoom } from '../../src/domain/pms/pms.models';
import { PmsFetchWindow, PmsReservationsPort, PmsUnavailableError } from '../../src/domain/ports/pms.ports';

/** Test-only PMS port: returns `reservations` / `rooms` (or throws `failure`) and records every window. */
export class FakePmsReservations implements PmsReservationsPort {
  reservations: CloudbedsReservation[] = [];
  rooms: CloudbedsRoom[] = [];
  failure: PmsUnavailableError | null = null;
  readonly windows: PmsFetchWindow[] = [];

  constructor(private readonly configured = true) {}

  isConfigured(): boolean {
    return this.configured;
  }

  async fetchReservations(window: PmsFetchWindow): Promise<CloudbedsReservation[]> {
    this.windows.push({ ...window });
    if (this.failure) throw this.failure;
    return structuredClone(this.reservations);
  }

  async fetchRooms(): Promise<CloudbedsRoom[]> {
    if (this.failure) throw this.failure;
    return structuredClone(this.rooms);
  }
}
