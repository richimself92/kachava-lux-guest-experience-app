import { Inject, Injectable } from '@nestjs/common';
import { RatePlan } from '../../domain/catalog/catalog.models';
import { SERVICE_REPOSITORY_PORT, ServiceRepositoryPort } from '../../domain/ports/repository.ports';
import { buildPackageEntitlements, PackageEntitlement } from '../../domain/stays/package-entitlements';

/** Reads the catalog's package tags to give a stay the entitlements of its rate plan. */
@Injectable()
export class StayPackageService {
  constructor(@Inject(SERVICE_REPOSITORY_PORT) private readonly services: ServiceRepositoryPort) {}

  async entitlementsFor(ratePlan: RatePlan, nights: number): Promise<PackageEntitlement[]> {
    return buildPackageEntitlements(ratePlan, await this.services.list(), nights);
  }
}
