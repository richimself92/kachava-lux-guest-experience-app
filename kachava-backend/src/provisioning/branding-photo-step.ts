import { CatalogImage, CatalogItem, CatalogService } from '../domain/catalog/catalog.models';
import { Villa } from '../domain/models/resort-config.models';
import { heroImageOf } from '../domain/villas/villa-policy';
import { ServiceItemRepositoryPort, ServiceRepositoryPort, VillaRepositoryPort } from '../domain/ports/repository.ports';
import { CatalogAdminService } from '../modules/catalog/catalog-admin.service';
import { UpdateItemDto } from '../modules/catalog/dto/item.dto';
import { UpdateServiceDto } from '../modules/catalog/dto/service.dto';
import { UpdateVillaDto } from '../modules/villas/villa.dto';
import { VillasService } from '../modules/villas/villas.service';
import { ITEM_PHOTOS, PhotoSet, PhotoSpec, SERVICE_PHOTOS, VILLA_PHOTO } from './branding/photos.data';
import { BRANDING_SERVICES } from './branding/services.data';
import { ProvisionedService } from './branding/branding.types';
import { PROVISION_ACTOR, ServiceRefs } from './branding-catalog-step';
import { brandingPhotoPath, isBrandingPhoto, PhotoLibrary } from './branding-photo-library';

export interface PhotoReport {
  /** Photos sent to storage (or that a dry run would send). */
  uploaded: number;
  /** Services and villas whose photos are set by this run. */
  assigned: string[];
  /** Services and villas with photos uploaded by staff: never replaced. */
  kept: string[];
  /** Bank files that could not be used (left out). */
  problems: string[];
  /** DISABLED services switched to ACTIVE because they got their first cover from the bank. */
  activated: string[];
}

export interface PhotoStepDeps {
  catalog: CatalogAdminService;
  villas: VillasService;
  serviceRepo: ServiceRepositoryPort;
  villaRepo: VillaRepositoryPort;
  itemRepo: ServiceItemRepositoryPort;
}

interface Upload { file: string; image: CatalogImage }

const paths = (images: Array<CatalogImage | null | undefined>) => images.map((i) => i?.storagePath ?? null);
const sameImages = (current: Array<CatalogImage | null | undefined>, desired: Upload[]) =>
  JSON.stringify(paths(current)) === JSON.stringify(desired.map((u) => u.image.storagePath));

/** Covers, galleries and villa heroes from the photo bank. Staff uploads always win. */
export class BrandingPhotoStep {
  readonly report: PhotoReport = { uploaded: 0, assigned: [], kept: [], problems: [], activated: [] };
  private readonly sent = new Set<string>();

  constructor(private readonly deps: PhotoStepDeps, private readonly library: PhotoLibrary, private readonly apply: boolean) {}

  async run(refs: ServiceRefs): Promise<void> {
    const services = new Map((await this.deps.serviceRepo.list()).map((s) => [s.serviceId, s]));
    for (const entry of BRANDING_SERVICES) {
      const photos = SERVICE_PHOTOS[entry.key];
      const ref = refs.get(entry.key);
      if (!photos || !ref) continue;
      const current = ref.id ? services.get(ref.id) ?? null : null;
      const cover = await this.syncService(entry, photos, ref.id, current);
      if (cover) refs.set(entry.key, { id: ref.id, cover });
    }
    for (const entry of BRANDING_SERVICES) await this.syncItems(entry, refs.get(entry.key)?.id ?? null);
    for (const villa of await this.deps.villaRepo.list()) await this.syncVilla(villa);
  }

  /** Returns the cover the service ends up with when it comes from the bank. */
  private async syncService(
    entry: ProvisionedService, photos: PhotoSet, id: string | null, current: CatalogService | null,
  ): Promise<CatalogImage | null> {
    const name = entry.service.name.en;
    if (current && !isOwned([current.cover, ...current.gallery])) {
      this.report.kept.push(name);
      return null;
    }
    const uploads = this.usable(`services/${entry.key}`, [photos.cover, ...photos.gallery], photos.cover);
    if (uploads.length === 0) return null;
    if (current && sameImages([current.cover, ...current.gallery], uploads)) return current.cover;
    const [cover, ...gallery] = uploads.map((u) => u.image);
    const activate = firstCoverOfDisabled(entry, current);
    if (activate) this.report.activated.push(name);
    await this.assign(name, uploads, () => this.deps.catalog.updateService(
      id as string, { cover, gallery, ...(activate ? { status: 'ACTIVE' } : {}) } as UpdateServiceDto, PROVISION_ACTOR));
    return cover;
  }

  /** Menu item photos by SKU (items without an image, or with a bank one); staff uploads are kept. */
  private async syncItems(entry: ProvisionedService, serviceId: string | null): Promise<void> {
    const bySku = ITEM_PHOTOS[entry.key];
    if (!bySku || !serviceId) return;
    for (const item of await this.deps.itemRepo.list({ serviceId })) {
      const spec = item.sku ? bySku[item.sku] : undefined;
      if (spec) await this.syncItem(entry, serviceId, item, spec);
    }
  }

  private async syncItem(entry: ProvisionedService, serviceId: string, item: CatalogItem, spec: PhotoSpec): Promise<void> {
    const name = `${entry.service.name.en} · ${item.name.en}`;
    if (!isOwned([item.image])) {
      this.report.kept.push(name);
      return;
    }
    const uploads = this.usable(`services/${entry.key}/items`, [spec], spec);
    if (uploads.length === 0 || sameImages([item.image], uploads)) return;
    await this.assign(name, uploads, () => this.deps.catalog.updateItem(
      serviceId, item.itemId, { image: uploads[0].image } as UpdateItemDto, PROVISION_ACTOR));
  }

  private async syncVilla(villa: Villa): Promise<void> {
    const hero = heroImageOf(villa.heroImage);
    if (hero && !isBrandingPhoto(hero.storagePath)) {
      this.report.kept.push(villa.name);
      return;
    }
    const uploads = this.usable('villas', [VILLA_PHOTO], VILLA_PHOTO);
    if (uploads.length === 0 || sameImages([hero], uploads)) return;
    await this.assign(villa.name, uploads, () =>
      this.deps.villas.update(villa.villaId, { heroImage: uploads[0].image } as UpdateVillaDto, PROVISION_ACTOR));
  }

  /** The uploadable photos; none when the required one is unusable (problems are reported). */
  private usable(folder: string, specs: PhotoSpec[], required: PhotoSpec): Upload[] {
    const uploads: Upload[] = [];
    for (const spec of specs) {
      const problem = this.library.problem(spec.file);
      if (problem) {
        this.report.problems.push(problem);
        if (spec === required) return [];
        continue;
      }
      uploads.push({
        file: spec.file,
        image: { storagePath: brandingPhotoPath(folder, spec.file), alt: spec.alt, usageRightsConfirmed: false },
      });
    }
    return uploads;
  }

  private async assign(name: string, uploads: Upload[], write: () => Promise<unknown>): Promise<void> {
    this.report.assigned.push(name);
    const fresh = uploads.filter((u) => !this.sent.has(u.image.storagePath));
    fresh.forEach((u) => this.sent.add(u.image.storagePath));
    this.report.uploaded += fresh.length;
    if (!this.apply) return;
    for (const upload of fresh) await this.library.upload(upload.file, upload.image.storagePath);
    await write();
  }
}

/**
 * A service waiting only for its cover (new, or DISABLED without one) goes live with it; services
 * staff disabled after they had a cover, and the ones kept disabled on purpose, are not touched.
 */
function firstCoverOfDisabled(entry: ProvisionedService, current: CatalogService | null): boolean {
  if (entry.forceDisabled) return false;
  return !current || (current.status === 'DISABLED' && !current.cover);
}

/** Empty or bank-provisioned images may be (re)placed; any staff upload makes them staff-owned. */
function isOwned(images: Array<CatalogImage | null | undefined>): boolean {
  return images.every((image) => !image || isBrandingPhoto(image.storagePath));
}
