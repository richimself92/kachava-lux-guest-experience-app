import { Inject, Injectable } from '@nestjs/common';
import { ReservationSource } from '../../domain/stays/reservation-source';
import { SERVICE_REPOSITORY_PORT, ServiceRepositoryPort } from '../../domain/ports/repository.ports';
import { LocalizedText } from '../../domain/catalog/catalog.models';
import { BusinessRuleError } from '../../domain/domain-errors';
import { buildPackageEntitlements, PackageEntitlement } from '../../domain/stays/package-entitlements';

export type StayEntitlementInput = Pick<PackageEntitlement, 'serviceId' | 'includedQuantity'> &
  Partial<Pick<PackageEntitlement, 'itemId' | 'choiceGroup' | 'choiceOption'>>;

/** Reads the catalog's inclusions to give a stay the entitlements of its reservation source. */
@Injectable()
export class StayPackageService {
  constructor(@Inject(SERVICE_REPOSITORY_PORT) private readonly services: ServiceRepositoryPort) {}

  async entitlementsFor(source: ReservationSource, nights: number): Promise<PackageEntitlement[]> {
    return buildPackageEntitlements(source, await this.services.list(), nights);
  }

  async serviceNames(): Promise<Map<string, LocalizedText>> {
    return new Map((await this.services.list()).map((s) => [s.serviceId, { ...s.name }]));
  }

  /** A staff-set list for one stay: every service must exist (422 otherwise). */
  async staffEntitlements(list: StayEntitlementInput[]): Promise<PackageEntitlement[]> {
    const known = new Set((await this.services.list()).map((s) => s.serviceId));
    const unknown = list.filter((e) => !known.has(e.serviceId)).map((e) => `${e.serviceId} is not a catalog service`);
    if (unknown.length > 0) throw new BusinessRuleError('Invalid package entitlements', unknown);
    return list.map((e) => ({
      serviceId: e.serviceId, itemId: e.itemId ?? null, includedQuantity: e.includedQuantity, usedQuantity: 0,
      choiceGroup: e.choiceGroup ?? null, choiceOption: e.choiceOption ?? null,
    }));
  }
}
