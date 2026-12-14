import { NestFactory } from '@nestjs/core';
import * as crypto from 'crypto';
import { AppModule } from '../app.module';
import { CatalogItem, CatalogService } from '../domain/catalog/catalog.models';
import {
  CATALOG_IMAGE_STORAGE_PORT,
  CatalogImageStoragePort,
  SERVICE_ITEM_REPOSITORY_PORT,
  SERVICE_REPOSITORY_PORT,
  ServiceItemRepositoryPort,
  ServiceRepositoryPort,
} from '../domain/ports/repository.ports';
import { CatalogAdminService } from '../modules/catalog/catalog-admin.service';
import { PRESTOCKING_CATEGORY_PHOTOS } from '../provisioning/branding/prestocking-official.data';
import { parseProvisionArgs } from '../provisioning/branding-plan';
import { brandingPhotoPath, LocalPhotoLibrary } from '../provisioning/branding-photo-library';
import { planPrestockingCovers } from '../provisioning/prestocking-images';
import { assertMigrationTarget } from './migrate-flight-transfers';

/**
 * Villa Pre-Stocking photos: one cover per category on the service (11 licensed stock photos in
 * `Kachava_lux_photo_bank_organized/services/prestocking/`, credits in CREDITS.md); items go without photo,
 * so category photos earlier set on items are removed (staff uploads are kept). A DRY RUN unless `--apply`.
 *
 *   npx ts-node src/scripts/sync-prestocking-images.ts --project demo-kachava [--apply]   (emulator env as provision:branding:local)
 *   ... --project <prod> [--apply --allow-production] [--no-photos: files already uploaded]   (owner approval)
 */
const BANK = '../Kachava_lux_photo_bank_organized';
const FOLDER = 'services/prestocking';
const ACTOR = 'script:sync-prestocking-images';
const PREFIX = brandingPhotoPath(FOLDER, 'x.jpg').replace(/x\.jpg$/, '');
const pathOf = (photo: { file: string }) => brandingPhotoPath(FOLDER, photo.file);
/** Generic descriptions (sizes, "Bakery"...) name no brand; everything else is a brand to review. */
const GENERIC = /^(\d|[0-9.,]+ ?(g|kg|ml|l)\b|bakery|artisan|fresh|plain|premium|local|usda|jumbo|90%|atlantic|yellowfin|natural)/i;

async function stockingItems(services: ServiceRepositoryPort, items: ServiceItemRepositoryPort) {
  const stocking = (await services.list({ kind: 'VILLA_STOCKING' })) as CatalogService[];
  if (stocking.length !== 1) throw new Error(`Expected one Villa Pre-Stocking service, found ${stocking.length}`);
  return { service: stocking[0], items: (await items.list({ serviceId: stocking[0].serviceId })) as CatalogItem[] };
}

async function brokenCovers(service: CatalogService, storage: CatalogImageStoragePort): Promise<string[]> {
  const broken: string[] = [];
  for (const cover of service.categoryCovers ?? []) {
    const ok = (await fetch(storage.publicUrl(cover.image.storagePath), { method: 'HEAD' }).catch(() => null))?.ok;
    if (!ok) broken.push(cover.category);
  }
  return broken;
}

async function main(): Promise<void> {
  const args = parseProvisionArgs(process.argv.slice(2));
  process.env.FIREBASE_PROJECT_ID = args.project;
  assertMigrationTarget(process.env, { dryRun: !args.apply, allowProduction: args.allowProduction || !args.apply });
  process.env.STAFF_JWT_SECRET ||= crypto.randomBytes(32).toString('hex');
  const app = await NestFactory.createApplicationContext(AppModule, { logger: ['error', 'warn'] });
  try {
    const storage = app.get<CatalogImageStoragePort>(CATALOG_IMAGE_STORAGE_PORT);
    const repo = { services: app.get<ServiceRepositoryPort>(SERVICE_REPOSITORY_PORT), items: app.get<ServiceItemRepositoryPort>(SERVICE_ITEM_REPOSITORY_PORT) };
    const { service, items } = await stockingItems(repo.services, repo.items);
    const plan = planPrestockingCovers(items, PRESTOCKING_CATEGORY_PHOTOS, pathOf, PREFIX);
    const library = new LocalPhotoLibrary(args.photosDir || BANK, storage);
    const problems = Object.values(PRESTOCKING_CATEGORY_PHOTOS).map((p) => library.problem(p.file)).filter(Boolean);
    if (problems.length > 0) throw new Error(`Category photos missing: ${problems.join('; ')}`);
    if (args.apply) {
      // --no-photos: the files are already in the bucket (e.g. `gcloud storage cp`, when user credentials
      // cannot sign upload URLs); the broken-cover check below still verifies every one.
      const upload = args.photosDir !== false;
      for (const photo of Object.values(PRESTOCKING_CATEGORY_PHOTOS)) if (upload) await library.upload(photo.file, pathOf(photo));
      const catalog = app.get(CatalogAdminService);
      await catalog.updateService(service.serviceId, { categoryCovers: plan.covers } as never, ACTOR);
      for (const c of plan.clearItems) await catalog.updateItem(service.serviceId, c.itemId, { image: null } as never, ACTOR);
    }
    const after = args.apply ? await stockingItems(repo.services, repo.items) : { service, items };
    const active = after.items.filter((i) => i.status === 'ACTIVE');
    const report = {
      mode: args.apply ? 'apply' : 'dry-run',
      activeItems: active.length,
      categoryCovers: plan.covers.length,
      itemPhotosRemoved: plan.clearItems.length,
      itemsWithAPhoto: active.filter((i) => i.image).length,
      ownPhotoKept: plan.keptOwn,
      categoriesWithoutCover: plan.categoriesWithoutCover,
      brokenCovers: args.apply ? await brokenCovers(after.service, storage) : 'checked with --apply',
      brandRightsReview: {
        note: 'Category covers are generic licensed stock photos (no brands). Review any product photo staff upload that shows a brand.',
        brandedItems: active.filter((i) => !GENERIC.test(i.description.en.trim())).length,
      },
    };
    process.stdout.write(`${JSON.stringify(report, null, 2)}\n`);
  } finally {
    await app.close();
  }
}

if (require.main === module) {
  main().catch((error: unknown) => {
    process.stderr.write(`[sync-prestocking-images] ${error instanceof Error ? error.message : String(error)}\n`);
    process.exit(1);
  });
}
