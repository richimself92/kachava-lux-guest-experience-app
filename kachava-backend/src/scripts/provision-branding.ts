import { NestFactory } from '@nestjs/core';
import * as crypto from 'crypto';
import * as fs from 'fs';
import { AppModule } from '../app.module';
import { CATALOG_IMAGE_STORAGE_PORT } from '../domain/ports/repository.ports';
import { ItemSpec } from '../provisioning/branding/branding.types';
import { parseVillaWifi, VillaWifiTable } from '../provisioning/branding/villas.data';
import { parseProvisionArgs, ProvisionArgs } from '../provisioning/branding-plan';
import { LocalPhotoLibrary } from '../provisioning/branding-photo-library';
import { BrandingProvisioner } from '../provisioning/branding-provisioner';
import { parsePrestockingFile } from './import-prestocking';
import { assertMigrationTarget } from './migrate-flight-transfers';

/**
 * Master branding provisioner: the 8 villas, the guest experience settings (EN + ES) and the
 * service catalog. A DRY RUN unless `--apply`; idempotent.
 *
 *   npm run provision:branding:local                      # dry run against the run-local.sh emulator
 *   npm run provision:branding:local -- --apply           # write to the emulator
 *   npm run provision:branding -- --project <id> [--apply] [--prestocking <json>] [--photos <dir> | --no-photos]
 *     [--wifi <json>] [--allow-production]
 *
 * Villa Wi-Fi passwords never live in the source: they come from a local JSON file (default
 * `../.local-data/villa-wifi.json`, gitignored) `{ "Villa 101": { "ssid": "...", "password": "..." } }`.
 * Without the file the villas' Wi-Fi is left as it is.
 *
 * Photos come from `../Kachava_lux_photo_bank_organized` when present (selection in
 * `provisioning/branding/photos.data.ts`); they are uploaded only with `--apply`.
 *
 * Same live-guard as the runtime (emulators outside production). Writing to production also needs
 * `--allow-production`, which only the owner may approve.
 */
const DEFAULT_PRESTOCKING = '../doc/catalog/prestocking-2027.json';
const DEFAULT_PHOTO_BANK = '../Kachava_lux_photo_bank_organized';
const DEFAULT_WIFI_FILE = '../.local-data/villa-wifi.json';

/** The villa Wi-Fi from the local file, or undefined (none given and the default file is absent). */
function villaWifi(file: string | null): VillaWifiTable | undefined {
  const path = file ?? DEFAULT_WIFI_FILE;
  if (!fs.existsSync(path)) {
    if (file) throw new Error(`Villa Wi-Fi file not found: ${path}`);
    return undefined;
  }
  return parseVillaWifi(JSON.parse(fs.readFileSync(path, 'utf8')));
}

/** The bank folder to use, or null (none given and the default bank is absent, or `--no-photos`). */
function photoBank(dir: string | null | false): string | null {
  if (dir === false) return null;
  if (dir && !fs.existsSync(dir)) throw new Error(`Photo bank not found: ${dir}`);
  return dir ?? (fs.existsSync(DEFAULT_PHOTO_BANK) ? DEFAULT_PHOTO_BANK : null);
}

function prestockingItems(file: string | null): ItemSpec[] {
  const path = file ?? DEFAULT_PRESTOCKING;
  if (!fs.existsSync(path)) {
    if (file) throw new Error(`Pre-stocking file not found: ${path}`);
    return [];
  }
  return parsePrestockingFile(JSON.parse(fs.readFileSync(path, 'utf8'))).rows.map((row) => ({
    sku: row.sku, name: row.name, category: row.category, priceUSD: row.priceUSD, netCostMXN: row.netCostMXN,
    sourceUrl: row.sourceUrl, pricingUnit: row.pricingUnit, portionOzOptions: row.portionOzOptions, order: row.order,
  }));
}

export async function provisionBranding(args: ProvisionArgs): Promise<void> {
  process.env.FIREBASE_PROJECT_ID = args.project;
  // A dry run only reads, so it may inspect production; real writes there need --allow-production.
  assertMigrationTarget(process.env, { dryRun: !args.apply, allowProduction: args.allowProduction || !args.apply });
  const prestocking = prestockingItems(args.prestockingFile);
  const bank = photoBank(args.photosDir);
  const wifi = villaWifi(args.wifiFile);
  // The app context needs a staff-token secret; this process never issues tokens, so a random one
  // that dies with it is enough when none is configured.
  process.env.STAFF_JWT_SECRET ||= crypto.randomBytes(32).toString('hex');
  const app = await NestFactory.createApplicationContext(AppModule, { logger: ['error', 'warn'] });
  try {
    const photos = bank ? new LocalPhotoLibrary(bank, app.get(CATALOG_IMAGE_STORAGE_PORT)) : undefined;
    const report = await BrandingProvisioner.fromApp(app).run({ apply: args.apply, prestocking, photos, wifi });
    if (!wifi) process.stdout.write(`No villa Wi-Fi file (${args.wifiFile ?? DEFAULT_WIFI_FILE}): Wi-Fi left as it is.\n`);
    process.stdout.write(`${JSON.stringify(report, null, 2)}\n`);
    if (!args.apply) process.stdout.write('\nDry run: nothing was written. Re-run with --apply to provision.\n');
  } finally {
    await app.close();
  }
}

if (require.main === module) {
  provisionBranding(parseProvisionArgs(process.argv.slice(2))).catch((error: unknown) => {
    process.stderr.write(`[provision-branding] ${error instanceof Error ? error.message : String(error)}\n`);
    process.exit(1);
  });
}
