import type { Firestore } from 'firebase-admin/firestore';
import { PackageInclusion } from '../domain/catalog/catalog.models';
import { StayAggregate } from '../domain/models/domain.models';
import {
  buildPackageEntitlements,
  PackageEntitlement,
  PackageServiceInput,
  rebuildPackageEntitlements,
} from '../domain/stays/package-entitlements';
import { ReservationSource, stayReservationSource } from '../domain/stays/reservation-source';
import { CATALOG_SERVICES_COLLECTION, createFirestore } from '../infrastructure/firebase/firebase-admin.module';
import { RESERVATION_SOURCE_FIELD, STAYS_COLLECTION } from '../infrastructure/repositories/firestore-stay.repository';
import { BRANDING_SERVICES } from '../provisioning/branding/services.data';
import { ProvisionedService } from '../provisioning/branding/branding.types';
import { normalizeName, parseProvisionArgs } from '../provisioning/branding-plan';
import { assertMigrationTarget } from './migrate-flight-transfers';

/**
 * ADR-015, one-off and idempotent. A DRY RUN unless `--apply`:
 * - stays without a `source` get the one their rate plan and Cloudbeds origin give (entitlements are a
 *   snapshot and are left as they are);
 * - catalog inclusions by rate plan become inclusions by source: services the branding provisioner knows
 *   take its approved matrix, any other converts one to one (VPO → DIRECT_VPO, STANDARD → every
 *   Standard source);
 * - with `--rebuild-entitlements`, upcoming and in-house stays get what their source includes now
 *   (e.g. OTA stays gain breakfast), keeping what each stay already used. Departed stays are left alone.
 *
 *   npx ts-node src/scripts/migrate-reservation-sources.ts --project demo-kachava [--rebuild-entitlements] [--apply]
 *   ... --project <prod> --apply --allow-production   (owner approval only)
 */
type LegacyInclusion = Omit<PackageInclusion, 'source'> & { ratePlan?: 'STANDARD' | 'VPO'; source?: ReservationSource };
const STANDARD_SOURCES: ReservationSource[] = ['OTA', 'MARKETING_AGENCY', 'DIRECT_STANDARD'];

export interface StaySourceReport {
  apply: boolean;
  scanned: number;
  written: Array<{ stayId: string; source: ReservationSource; needsReview: boolean }>;
}

export async function migrateStaySources(db: Firestore, options: { apply: boolean }): Promise<StaySourceReport> {
  const snapshot = await db.collection(STAYS_COLLECTION).get();
  const report: StaySourceReport = { apply: options.apply, scanned: snapshot.docs.length, written: [] };
  for (const doc of snapshot.docs) {
    const stay = doc.data() as StayAggregate;
    if (stay.source) continue;
    const source = stayReservationSource(stay);
    report.written.push({ stayId: doc.id, source: source.source, needsReview: source.needsReview });
    if (options.apply) {
      await updateInTransaction(db, STAYS_COLLECTION, doc.id, (data) =>
        data.source ? null : { ...data, source, [RESERVATION_SOURCE_FIELD]: source.source });
    }
  }
  return report;
}

export interface InclusionReport {
  apply: boolean;
  changed: Array<{ serviceId: string; name: string; inclusions: PackageInclusion[] }>;
}

export async function migrateServiceInclusions(
  db: Firestore,
  provisioned: ProvisionedService[],
  options: { apply: boolean },
): Promise<InclusionReport> {
  const report: InclusionReport = { apply: options.apply, changed: [] };
  for (const doc of (await db.collection(CATALOG_SERVICES_COLLECTION).get()).docs) {
    const data = doc.data();
    const legacy = (data.packageInclusions ?? []) as LegacyInclusion[];
    if (!legacy.some((i) => i.ratePlan)) continue;
    const name = String(data.name?.en ?? '');
    const inclusions = desiredInclusions(legacy, provisionedFor(provisioned, name));
    report.changed.push({ serviceId: doc.id, name, inclusions });
    if (options.apply) {
      await updateInTransaction(db, CATALOG_SERVICES_COLLECTION, doc.id, (current) => ({ ...current, packageInclusions: inclusions }));
    }
  }
  return report;
}

export interface EntitlementReport {
  apply: boolean;
  changed: Array<{ stayId: string; source: ReservationSource; before: Array<[string, number]>; after: Array<[string, number]> }>;
}

const DEPARTED: ReadonlyArray<StayAggregate['status']> = ['CHECKED_OUT', 'EXPIRED', 'CANCELLED'];

/** Open stays' entitlements from the catalog as migrated (read in memory, so a dry run shows the outcome). */
export async function rebuildStayEntitlements(
  db: Firestore,
  provisioned: ProvisionedService[],
  options: { apply: boolean },
): Promise<EntitlementReport> {
  const services = await migratedServices(db, provisioned);
  const report: EntitlementReport = { apply: options.apply, changed: [] };
  for (const doc of (await db.collection(STAYS_COLLECTION).get()).docs) {
    const stay = doc.data() as StayAggregate;
    if (DEPARTED.includes(stay.status)) continue;
    const source = stayReservationSource(stay).source;
    const before = stay.packageEntitlements ?? [];
    const after = rebuildPackageEntitlements(before, buildPackageEntitlements(source, services, stay.nights));
    if (JSON.stringify(after) === JSON.stringify(before)) continue;
    report.changed.push({ stayId: doc.id, source, before: summary(before), after: summary(after) });
    if (options.apply) {
      await updateInTransaction(db, STAYS_COLLECTION, doc.id, (data) => ({ ...data, packageEntitlements: after }));
    }
  }
  return report;
}

async function migratedServices(db: Firestore, provisioned: ProvisionedService[]): Promise<PackageServiceInput[]> {
  return (await db.collection(CATALOG_SERVICES_COLLECTION).get()).docs.map((doc) => {
    const data = doc.data();
    const legacy = (data.packageInclusions ?? []) as LegacyInclusion[];
    const inclusions = legacy.some((i) => i.ratePlan)
      ? desiredInclusions(legacy, provisionedFor(provisioned, String(data.name?.en ?? '')))
      : (legacy as PackageInclusion[]);
    return { serviceId: doc.id, kind: data.kind, packageInclusions: inclusions };
  });
}

function summary(list: PackageEntitlement[]): Array<[string, number]> {
  return list.map((e) => [e.serviceId, e.includedQuantity]);
}

function provisionedFor(provisioned: ProvisionedService[], name: string): ProvisionedService | null {
  const key = normalizeName(name);
  return provisioned.find((p) => [p.service.name.en, ...p.aliases].map(normalizeName).includes(key)) ?? null;
}

/** The approved matrix (keeping the item a legacy inclusion pointed at), else a one-to-one conversion. */
function desiredInclusions(legacy: LegacyInclusion[], entry: ProvisionedService | null): PackageInclusion[] {
  if (entry) {
    const itemId = legacy.find((i) => i.itemId)?.itemId ?? null;
    return ((entry.service.packageInclusions ?? []) as PackageInclusion[]).map((i) => ({ ...i, itemId: i.itemId ?? itemId }));
  }
  return legacy.flatMap(({ ratePlan, source, ...rest }) => {
    const sources = source ? [source] : ratePlan === 'VPO' ? ['DIRECT_VPO' as const] : STANDARD_SOURCES;
    return sources.map((s) => ({ ...rest, source: s }));
  });
}

/** Read-modify-write in a transaction: a document edited meanwhile is re-read, never overwritten. */
function updateInTransaction(
  db: Firestore,
  collection: string,
  id: string,
  change: (data: Record<string, unknown>) => Record<string, unknown> | null,
): Promise<void> {
  return db.runTransaction(async (tx) => {
    const ref = db.collection(collection).doc(id);
    const current = await tx.get(ref);
    const next = current.exists ? change(current.data() as Record<string, unknown>) : null;
    if (next) tx.set(ref, next);
  });
}

const REBUILD_FLAG = '--rebuild-entitlements';

async function main(): Promise<void> {
  const argv = process.argv.slice(2);
  const rebuild = argv.includes(REBUILD_FLAG);
  const args = parseProvisionArgs(argv.filter((a) => a !== REBUILD_FLAG));
  process.env.FIREBASE_PROJECT_ID = args.project;
  assertMigrationTarget(process.env, { dryRun: !args.apply, allowProduction: args.allowProduction || !args.apply });
  const db = createFirestore();
  const report = {
    stays: await migrateStaySources(db, { apply: args.apply }),
    entitlements: rebuild ? await rebuildStayEntitlements(db, BRANDING_SERVICES, { apply: args.apply }) : 'skipped',
    catalog: await migrateServiceInclusions(db, BRANDING_SERVICES, { apply: args.apply }),
  };
  process.stdout.write(`${JSON.stringify(report, null, 2)}\n`);
}

if (require.main === module) {
  main().catch((error: unknown) => {
    process.stderr.write(`[migrate-reservation-sources] ${error instanceof Error ? error.message : String(error)}\n`);
    process.exitCode = 1;
  });
}
