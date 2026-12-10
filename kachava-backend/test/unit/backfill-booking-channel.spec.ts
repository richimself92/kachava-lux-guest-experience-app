import { STAYS_COLLECTION } from '../../src/infrastructure/repositories/firestore-stay.repository';
import { backfillBookingChannel } from '../../src/scripts/backfill-booking-channel';
import { FakeFirestore } from '../support/fake-firestore';
import { stayFixture } from '../support/stay-fixtures';

const PMS = { provider: 'CLOUDBEDS', reservationId: 'CB-1', syncedAt: 'x', conflict: null };

function storeWithStays(): FakeFirestore {
  const fake = new FakeFirestore();
  const stays = fake.store(STAYS_COLLECTION);
  stays.set('manual', JSON.parse(JSON.stringify(stayFixture({ stayId: 'manual' }))));
  stays.set('ota', JSON.parse(JSON.stringify(stayFixture({ stayId: 'ota', pms: { ...PMS, origin: { channel: 'OTA', label: 'Expedia' } } as never }))));
  stays.set('unsynced', JSON.parse(JSON.stringify(stayFixture({ stayId: 'unsynced', pms: { ...PMS } as never }))));
  stays.set('done', { ...JSON.parse(JSON.stringify(stayFixture({ stayId: 'done' }))), bookingChannel: 'MANUAL' });
  return fake;
}

describe('backfill of the stay booking channel (origin filter)', () => {
  it('test_dryRun_reportsTheStaysWithoutWriting', async () => {
    const fake = storeWithStays();

    const report = await backfillBookingChannel(fake.asFirestore(), { dryRun: true });

    expect(report).toEqual({ dryRun: true, scanned: 4, written: [{ stayId: 'manual', channel: 'MANUAL' }, { stayId: 'ota', channel: 'OTA' }] });
    expect(fake.store(STAYS_COLLECTION).get('manual')?.bookingChannel).toBeUndefined();
  });

  it('test_run_setsOnlyTheChannel_andIsIdempotent', async () => {
    const fake = storeWithStays();
    const before = { ...fake.store(STAYS_COLLECTION).get('manual') };

    await backfillBookingChannel(fake.asFirestore(), { dryRun: false });
    const second = await backfillBookingChannel(fake.asFirestore(), { dryRun: false });

    expect(fake.store(STAYS_COLLECTION).get('manual')).toEqual({ ...before, bookingChannel: 'MANUAL' });
    expect(fake.store(STAYS_COLLECTION).get('ota')?.bookingChannel).toBe('OTA');
    expect(fake.store(STAYS_COLLECTION).get('unsynced')?.bookingChannel).toBeUndefined();
    expect(second.written).toEqual([]);
  });
});
