import { isDeepStrictEqual } from 'util';
import { assembleUpdatedItem, assembleUpdatedService, DeepPartial } from '../domain/catalog/catalog-assembly';
import { CatalogImage, CatalogItem, CatalogService, PackageInclusion } from '../domain/catalog/catalog.models';
import { ServiceItemRepositoryPort, ServiceRepositoryPort } from '../domain/ports/repository.ports';
import { CatalogAdminService } from '../modules/catalog/catalog-admin.service';
import { CreateItemDto } from '../modules/catalog/dto/item.dto';
import { CreateServiceDto, UpdateServiceDto } from '../modules/catalog/dto/service.dto';
import { ItemSpec, ProvisionedService } from './branding/branding.types';
import { matchService, normalizeName } from './branding-plan';

export const PROVISION_ACTOR = 'script:provision-branding';

export interface CatalogReport {
  created: string[];
  updated: string[];
  unchanged: number;
  /** Same name, different kind: the kind of a service cannot change, so it is left as is. */
  conflicts: string[];
  /** Services without a cover stay DISABLED until staff upload one. */
  disabledUntilCover: string[];
  /** Existing services that are not part of the master branding; left as they are. */
  untouched: string[];
}

export interface ItemReport {
  created: number;
  updated: number;
  unchanged: number;
}

/** Provisioned service ids and covers by provisioning key (for the Home slides). */
export type ServiceRefs = Map<string, { id: string | null; cover: CatalogImage | null }>;

/** Plain-data comparison (undefined fields dropped, key order ignored). */
const same = (a: unknown, b: unknown) => isDeepStrictEqual(JSON.parse(JSON.stringify(a)), JSON.parse(JSON.stringify(b)));

/** Items created before SKUs (e.g. by hand in the Command Center) match by their English name. */
const sameNameWithoutSku = (existing: CatalogItem[], spec: ItemSpec) =>
  existing.find((i) => !i.sku && normalizeName(i.name.en) === normalizeName(spec.name.en));

const keepAudit = <T extends { updatedAt: string; updatedBy: string }>(current: T) =>
  ({ updatedAt: current.updatedAt, updatedBy: current.updatedBy });

/** Services and items: created through the admin rules, updated only when they differ. */
export class BrandingCatalogStep {
  readonly report: CatalogReport = { created: [], updated: [], unchanged: 0, conflicts: [], disabledUntilCover: [], untouched: [] };
  readonly items: ItemReport = { created: 0, updated: 0, unchanged: 0 };
  readonly refs: ServiceRefs = new Map();

  constructor(
    private readonly catalog: CatalogAdminService,
    private readonly services: ServiceRepositoryPort,
    private readonly itemRepo: ServiceItemRepositoryPort,
    private readonly apply: boolean,
  ) {}

  async run(entries: ProvisionedService[], prestocking: ItemSpec[]): Promise<void> {
    const existing = await this.services.list();
    const matched = new Set<string>();
    for (const entry of entries) {
      const match = matchService(existing, entry);
      if (match) matched.add(match.serviceId);
      await this.provision(entry, match, entry.prestockingItems ? prestocking : entry.items);
    }
    this.report.untouched = existing.filter((s) => !matched.has(s.serviceId)).map((s) => s.name.en || s.name.es);
  }

  private async provision(entry: ProvisionedService, match: CatalogService | null, specItems: ItemSpec[]): Promise<void> {
    const name = entry.service.name.en;
    if (match && match.kind !== entry.service.kind) {
      this.report.conflicts.push(`${match.name.en} is ${match.kind}, expected ${entry.service.kind}`);
      return;
    }
    if (!match?.cover) this.report.disabledUntilCover.push(name);
    if (!match) return this.provisionNew(entry, specItems);
    const itemIds = await this.upsertItems(match.serviceId, specItems, await this.itemRepo.list({ serviceId: match.serviceId }));
    const dto = this.desiredDto(entry, itemIds);
    this.refs.set(entry.key, { id: match.serviceId, cover: match.cover });
    if (same(assembleUpdatedService(match, dto as DeepPartial<CatalogService>, keepAudit(match)), match)) {
      this.report.unchanged += 1;
      return;
    }
    this.report.updated.push(name);
    if (this.apply) await this.catalog.updateService(match.serviceId, dto, PROVISION_ACTOR);
  }

  /** New services start DISABLED: a service cannot be active without a cover photo. */
  private async provisionNew(entry: ProvisionedService, specItems: ItemSpec[]): Promise<void> {
    this.report.created.push(entry.service.name.en);
    if (!this.apply) {
      this.items.created += specItems.length;
      this.refs.set(entry.key, { id: null, cover: null });
      return;
    }
    const created = await this.catalog.createService(
      { ...entry.service, status: 'DISABLED' } as CreateServiceDto, PROVISION_ACTOR,
    );
    this.refs.set(entry.key, { id: created.id, cover: null });
    const itemIds = await this.upsertItems(created.id, specItems, []);
    if (entry.inclusionItemSku) {
      await this.catalog.updateService(created.id, { packageInclusions: this.inclusions(entry, itemIds) }, PROVISION_ACTOR);
    }
  }

  private desiredDto(entry: ProvisionedService, itemIds: Map<string, string>): UpdateServiceDto {
    return {
      ...entry.service,
      ...(entry.forceDisabled ? { status: 'DISABLED' } : {}),
      packageInclusions: this.inclusions(entry, itemIds),
    } as UpdateServiceDto;
  }

  private inclusions(entry: ProvisionedService, itemIds: Map<string, string>): PackageInclusion[] {
    const itemId = entry.inclusionItemSku ? itemIds.get(entry.inclusionItemSku) ?? null : null;
    return (entry.service.packageInclusions ?? []).map((i) => ({ ...(i as PackageInclusion), itemId }));
  }

  /** Items by SKU; returns every provisioned SKU's item id. Other items of the service are kept. */
  private async upsertItems(serviceId: string, specs: ItemSpec[], existing: CatalogItem[]): Promise<Map<string, string>> {
    const ids = new Map(existing.filter((i) => i.sku).map((i) => [i.sku as string, i.itemId]));
    for (const spec of specs) {
      const current = existing.find((i) => i.sku === spec.sku) ?? sameNameWithoutSku(existing, spec);
      // An item matched by name gets this SKU now, so inclusions must point at it on this very run.
      if (current) ids.set(spec.sku, current.itemId);
      if (!current) {
        this.items.created += 1;
        if (this.apply) ids.set(spec.sku, (await this.catalog.createItem(serviceId, spec as CreateItemDto, PROVISION_ACTOR)).id);
      } else if (same(assembleUpdatedItem(current, spec as DeepPartial<CatalogItem>, keepAudit(current)), current)) {
        this.items.unchanged += 1;
      } else {
        this.items.updated += 1;
        if (this.apply) await this.catalog.updateItem(serviceId, current.itemId, spec, PROVISION_ACTOR);
      }
    }
    return ids;
  }
}
