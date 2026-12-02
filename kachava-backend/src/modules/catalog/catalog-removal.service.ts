import { Inject, Injectable } from '@nestjs/common';
import { EntityConflictError, EntityNotFoundError } from '../../domain/domain-errors';
import {
  SERVICE_ITEM_REPOSITORY_PORT,
  SERVICE_REPOSITORY_PORT,
  SERVICE_REQUEST_REPOSITORY_PORT,
  ServiceItemRepositoryPort,
  ServiceRepositoryPort,
  ServiceRequestRepositoryPort,
  TRIP_REPOSITORY_PORT,
  TripRepositoryPort,
} from '../../domain/ports/repository.ports';

function plural(count: number, noun: string): string {
  return `${count} ${noun}${count === 1 ? '' : 's'}`;
}

/**
 * Permanently deletes a catalog service and its items, active or disabled. Closed bookings, orders
 * and trips keep their ADR-009 snapshot, so history still renders; open ones would lose their
 * service mid-flight, so they must be closed (or the service deactivated) first.
 */
@Injectable()
export class CatalogRemovalService {
  constructor(
    @Inject(SERVICE_REPOSITORY_PORT) private readonly services: ServiceRepositoryPort,
    @Inject(SERVICE_ITEM_REPOSITORY_PORT) private readonly items: ServiceItemRepositoryPort,
    @Inject(SERVICE_REQUEST_REPOSITORY_PORT) private readonly requests: ServiceRequestRepositoryPort,
    @Inject(TRIP_REPOSITORY_PORT) private readonly trips: TripRepositoryPort,
  ) {}

  async removeService(serviceId: string): Promise<{ deleted: true; id: string }> {
    if (!(await this.services.findById(serviceId))) throw new EntityNotFoundError('Service', serviceId);
    await this.assertNothingOpen(serviceId);
    const items = await this.items.list({ serviceId });
    await Promise.all(items.map((item) => this.items.delete(item.itemId)));
    await this.services.delete(serviceId);
    return { deleted: true, id: serviceId };
  }

  private async assertNothingOpen(serviceId: string): Promise<void> {
    const [requests, trips] = await Promise.all([
      this.requests.countOpenForService(serviceId),
      this.trips.countOpenForService(serviceId),
    ]);
    const open = [
      requests ? plural(requests, 'open request') : '',
      trips ? plural(trips, 'open trip') : '',
    ].filter(Boolean).join(', ');
    if (open) {
      throw new EntityConflictError(`Service still has ${open}; close them or deactivate it instead.`);
    }
  }
}
