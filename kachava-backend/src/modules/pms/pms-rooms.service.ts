import { Inject, Injectable } from '@nestjs/common';
import { toPmsRooms } from '../../domain/pms/cloudbeds-mapping';
import { PmsNotConfiguredError, PmsUnavailableError } from '../../domain/pms/pms-errors';
import { PmsRoom } from '../../domain/pms/pms.models';
import { PMS_RESERVATIONS_PORT, PmsReservationsPort } from '../../domain/ports/pms.ports';

/** Cloudbeds physical rooms, read live, for mapping each villa to its room. */
@Injectable()
export class PmsRoomsService {
  constructor(@Inject(PMS_RESERVATIONS_PORT) private readonly cloudbeds: PmsReservationsPort) {}

  /** 503 without an API key, 502 when Cloudbeds fails. */
  async list(): Promise<PmsRoom[]> {
    if (!this.cloudbeds.isConfigured()) throw new PmsNotConfiguredError();
    try {
      return toPmsRooms(await this.cloudbeds.fetchRooms());
    } catch (error) {
      if (error instanceof PmsUnavailableError) throw error;
      throw new PmsUnavailableError('Cloudbeds request failed');
    }
  }
}
