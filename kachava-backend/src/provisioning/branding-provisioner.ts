import { INestApplicationContext } from '@nestjs/common';
import { isDeepStrictEqual } from 'util';
import { ResortSettings } from '../domain/models/resort-config.models';
import { normalizePortalContent, PortalContentInput } from '../domain/portal/portal-content';
import {
  SERVICE_ITEM_REPOSITORY_PORT,
  SERVICE_REPOSITORY_PORT,
  ServiceItemRepositoryPort,
  ServiceRepositoryPort,
  SETTINGS_REPOSITORY_PORT,
  SettingsRepositoryPort,
  VILLA_REPOSITORY_PORT,
  VillaRepositoryPort,
} from '../domain/ports/repository.ports';
import { CatalogAdminService } from '../modules/catalog/catalog-admin.service';
import { UpdateSettingsDto } from '../modules/settings/settings.dto';
import { SettingsService } from '../modules/settings/settings.service';
import { UpdateVillaDto } from '../modules/villas/villa.dto';
import { VillasService } from '../modules/villas/villas.service';
import { ItemSpec } from './branding/branding.types';
import { BRANDING_SERVICES } from './branding/services.data';
import { BRANDING_SETTINGS } from './branding/settings.data';
import { BRANDING_VILLAS, VillaWifiTable } from './branding/villas.data';
import { BrandingCatalogStep, CatalogReport, ItemReport, PROVISION_ACTOR, ServiceRefs } from './branding-catalog-step';
import { PhotoLibrary } from './branding-photo-library';
import { BrandingPhotoStep, PhotoReport } from './branding-photo-step';
import { planVillas, planVillaWifi } from './branding-plan';
import { WelcomeSlidesReport, withServiceRefs } from './branding-portal-refs';

export interface ProvisionReport {
  mode: 'dry-run' | 'apply';
  villas: { created: string[]; updated: string[]; unchanged: number; conflicts: string[]; missing: string[]; wifi: string[] };
  settings: { changed: string[] };
  services: CatalogReport;
  items: ItemReport;
  /** Null when no photo bank was given. */
  photos: PhotoReport | null;
  /** Welcome modal slides by provisioning key: shown, or hidden for lack of a service cover. */
  welcomeModal: WelcomeSlidesReport;
}

export interface ProvisionDeps {
  villas: VillasService;
  catalog: CatalogAdminService;
  settings: SettingsService;
  villaRepo: VillaRepositoryPort;
  serviceRepo: ServiceRepositoryPort;
  itemRepo: ServiceItemRepositoryPort;
  settingsRepo: SettingsRepositoryPort;
}

const same = (a: unknown, b: unknown) => isDeepStrictEqual(JSON.parse(JSON.stringify(a ?? null)), JSON.parse(JSON.stringify(b ?? null)));

/**
 * Master branding: the 8 villas, the guest experience settings and the service catalog. Idempotent
 * (a second run changes nothing) and a dry run unless `apply`. Every write goes through the same
 * services as the Command Center, so the admin rules validate it.
 */
export class BrandingProvisioner {
  constructor(private readonly deps: ProvisionDeps) {}

  static fromApp(app: INestApplicationContext): BrandingProvisioner {
    return new BrandingProvisioner({
      villas: app.get(VillasService),
      catalog: app.get(CatalogAdminService),
      settings: app.get(SettingsService),
      villaRepo: app.get(VILLA_REPOSITORY_PORT),
      serviceRepo: app.get(SERVICE_REPOSITORY_PORT),
      itemRepo: app.get(SERVICE_ITEM_REPOSITORY_PORT),
      settingsRepo: app.get(SETTINGS_REPOSITORY_PORT),
    });
  }

  /** `wifi`: the villa Wi-Fi from the local file (passwords never live in the source); absent = Wi-Fi untouched. */
  async run(options: {
    apply: boolean; prestocking?: ItemSpec[]; photos?: PhotoLibrary; wifi?: VillaWifiTable;
  }): Promise<ProvisionReport> {
    const { portalContent, ...baseSettings } = BRANDING_SETTINGS;
    // Airports first: airport transfers may only reference configured airports.
    const changed = await this.syncSettings(baseSettings, options.apply);
    const villas = await this.syncVillas(options.apply, options.wifi ?? {});
    const catalog = new BrandingCatalogStep(this.deps.catalog, this.deps.serviceRepo, this.deps.itemRepo, options.apply);
    await catalog.run(BRANDING_SERVICES, options.prestocking ?? []);
    const photos = await this.syncPhotos(catalog, options.photos, options.apply);
    const { content, welcome } = withServiceRefs(portalContent as PortalContentInput, catalog.refs);
    const portal = { portalContent: content };
    changed.push(...(await this.syncSettings(portal as UpdateSettingsDto, options.apply)));
    return {
      mode: options.apply ? 'apply' : 'dry-run',
      villas,
      settings: { changed },
      services: catalog.report,
      items: catalog.items,
      photos,
      welcomeModal: welcome,
    };
  }

  /** Bank photos after the catalog (they need the service ids); covers set here count as covered. */
  private async syncPhotos(catalog: BrandingCatalogStep, library: PhotoLibrary | undefined, apply: boolean) {
    if (!library) return null;
    const step = new BrandingPhotoStep(this.deps, library, apply);
    await step.run(catalog.refs);
    const covered = new Set(step.report.assigned);
    catalog.report.disabledUntilCover = catalog.report.disabledUntilCover.filter((name) => !covered.has(name));
    return step.report;
  }

  private async syncVillas(apply: boolean, wifiTable: VillaWifiTable): Promise<ProvisionReport['villas']> {
    const existing = await this.deps.villaRepo.list();
    const plan = planVillas(existing, BRANDING_VILLAS);
    const wifi = planVillaWifi(existing, wifiTable);
    if (apply) {
      // Through VillasService so open stays on the villa Wi-Fi follow it.
      for (const u of wifi) await this.deps.villas.update(u.villa.villaId, { wifi: u.wifi }, PROVISION_ACTOR);
      for (const spec of plan.creates) await this.deps.villas.create(spec, PROVISION_ACTOR);
      for (const { villa, spec, fields } of plan.updates) {
        const patch = Object.fromEntries(fields.map((f) => [f, spec[f as keyof typeof spec]]));
        await this.deps.villas.update(villa.villaId, patch as UpdateVillaDto, PROVISION_ACTOR);
      }
    }
    return {
      created: plan.creates.map((v) => v.name),
      updated: plan.updates.map((u) => u.villa.name),
      unchanged: plan.unchanged.length,
      conflicts: plan.conflicts.map((v) => `${v.name} (${v.category})`),
      missing: plan.missing.map((v) => v.name),
      wifi: wifi.map((u) => u.villa.name),
    };
  }

  /** Writes only the settings that differ; returns their names. */
  private async syncSettings(patch: UpdateSettingsDto, apply: boolean): Promise<string[]> {
    const current = await this.deps.settingsRepo.get();
    const desired = desiredSettings(current, patch);
    const changed = Object.keys(desired).filter(
      (key) => !same(current[key as keyof ResortSettings], comparable(key, desired[key as keyof UpdateSettingsDto])),
    );
    if (apply && changed.length > 0) {
      const write = Object.fromEntries(changed.map((key) => [key, desired[key as keyof UpdateSettingsDto]]));
      await this.deps.settings.update(write as UpdateSettingsDto, PROVISION_ACTOR);
    }
    return changed;
  }
}

/** Airports are merged by code (staff entries win); every other value is the branding one. */
function desiredSettings(current: ResortSettings, patch: UpdateSettingsDto): UpdateSettingsDto {
  if (!patch.airports) return patch;
  const known = new Set(current.airports.map((a) => a.code));
  const added = patch.airports.filter((a) => !known.has(a.code)).map((a) => ({ ...a, isActive: true }));
  return { ...patch, airports: [...current.airports, ...added] };
}

/** The stored shape of a patch value, to compare with the current settings. */
function comparable(key: string, value: unknown): unknown {
  if (key === 'portalContent') return normalizePortalContent(value as PortalContentInput);
  if (key === 'airports') return (value as Array<Record<string, unknown>>).map((a) => ({ ...a, isActive: a.isActive ?? true }));
  return value;
}
