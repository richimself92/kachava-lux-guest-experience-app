import { Inject, Injectable } from '@nestjs/common';
import { CatalogService } from '../../domain/catalog/catalog.models';
import { BusinessRuleError, EntityNotFoundError } from '../../domain/domain-errors';
import {
  SERVICE_REPOSITORY_PORT,
  SERVICE_REQUEST_REPOSITORY_PORT,
  ServiceRepositoryPort,
  ServiceRequestRepositoryPort,
} from '../../domain/ports/repository.ports';

const ISO_DAY = /^\d{4}-\d{2}-\d{2}$/;

/**
 * How many villas a service can serve in the same date and time slot (`availability.maxBookingsPerSlot`,
 * e.g. two chefs for breakfast). A stay's own bookings never block it.
 */
@Injectable()
export class BookingSlotCapacity {
  constructor(
    @Inject(SERVICE_REQUEST_REPOSITORY_PORT) private readonly requests: ServiceRequestRepositoryPort,
    @Inject(SERVICE_REPOSITORY_PORT) private readonly services: ServiceRepositoryPort,
  ) {}

  /** Guest view: the full time slots of a service on a day (404 unknown service, 422 bad date). */
  async fullSlotsFor(serviceId: string, date: string, stayId: string): Promise<{ date: string; fullSlots: string[] }> {
    if (!ISO_DAY.test(date ?? '')) throw new BusinessRuleError('date must be an ISO date (YYYY-MM-DD)');
    const service = await this.services.findById(serviceId);
    if (!service) throw new EntityNotFoundError('Service', serviceId);
    return { date, fullSlots: await this.fullSlots(service, date, stayId) };
  }

  /** 422 when other villas already fill the slot. */
  async assertOpen(service: CatalogService, date: string, slot: string | undefined, stayId: string): Promise<void> {
    if (!slot || !(await this.isFull(service, date, slot, stayId))) return;
    throw new BusinessRuleError(`${slot} on ${date} is fully booked; please choose another time`);
  }

  /** The service's time slots that other villas already fill on [date]. */
  async fullSlots(service: CatalogService, date: string, stayId: string): Promise<string[]> {
    const full: string[] = [];
    for (const slot of service.availability.timeSlots) {
      if (await this.isFull(service, date, slot.start, stayId)) full.push(slot.start);
    }
    return full;
  }

  private async isFull(service: CatalogService, date: string, slot: string, stayId: string): Promise<boolean> {
    const max = service.availability.maxBookingsPerSlot ?? null;
    if (max === null) return false;
    const others = (await this.requests.openStayIdsAt(service.serviceId, `${date}T${slot}`)).filter((id) => id !== stayId);
    return others.length >= max;
  }
}
