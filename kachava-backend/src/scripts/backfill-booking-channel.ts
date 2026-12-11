import type { Firestore } from 'firebase-admin/firestore';
import { BookingChannel, stayOriginOf } from '../domain/pms/booking-origin';
import { StayAggregate } from '../domain/models/domain.models';
import { createFirestore } from '../infrastructure/firebase/firebase-admin.module';
import { BOOKING_CHANNEL_FIELD, STAYS_COLLECTION } from '../infrastructure/repositories/firestore-stay.repository';
import { assertMigrationTarget, parseMigrationArgs } from './migrate-flight-transfers';

/**
 * One-off, idempotent backfill of the derived `bookingChannel` field (`GET /admin/stays?origin=`)
 * on stays written before it existed. Only that field changes; linked stays without an origin
 * get theirs from the next full Cloudbeds sync.
 *
 *   npm run backfill:booking-channel -- --dry-run
 *
 * Production additionally needs `--allow-production` (owner approval only).
 */
export interface BookingChannelReport {
  dryRun: boolean;
  scanned: number;
  /** Stays updated (on --dry-run: the ones that would be). */
  written: Array<{ stayId: string; channel: BookingChannel }>;
}

export async function backfillBookingChannel(db: Firestore, options: { dryRun: boolean }): Promise<BookingChannelReport> {
  const snapshot = await db.collection(STAYS_COLLECTION).get();
  const report: BookingChannelReport = { dryRun: options.dryRun, scanned: snapshot.docs.length, written: [] };
  for (const doc of snapshot.docs) {
    const channel = stayOriginOf(doc.data() as Pick<StayAggregate, 'pms'>)?.channel;
    if (!channel || doc.data()[BOOKING_CHANNEL_FIELD] === channel) continue;
    if (!options.dryRun) await writeChannel(db, doc.id, channel);
    report.written.push({ stayId: doc.id, channel });
  }
  return report;
}

/** Read-modify-write in a transaction: a stay edited meanwhile is re-read, never overwritten. */
function writeChannel(db: Firestore, stayId: string, channel: BookingChannel): Promise<void> {
  return db.runTransaction(async (tx) => {
    const ref = db.collection(STAYS_COLLECTION).doc(stayId);
    const current = await tx.get(ref);
    if (current.exists) tx.set(ref, { ...current.data(), [BOOKING_CHANNEL_FIELD]: channel });
  });
}

async function main(): Promise<void> {
  const args = parseMigrationArgs(process.argv.slice(2));
  assertMigrationTarget(process.env, args);
  const report = await backfillBookingChannel(createFirestore(), { dryRun: args.dryRun });
  process.stdout.write(`${JSON.stringify(report, null, 2)}\n`);
}

if (require.main === module) {
  main().catch((error: unknown) => {
    process.stderr.write(`${error instanceof Error ? error.message : String(error)}\n`);
    process.exitCode = 1;
  });
}
