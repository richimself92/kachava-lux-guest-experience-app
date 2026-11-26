import { toPmsReservation } from '../../src/domain/pms/cloudbeds-mapping';
import { PmsReservation } from '../../src/domain/pms/pms.models';
import {
  FirestorePmsReservationRepository,
  PMS_RESERVATIONS_COLLECTION,
} from '../../src/infrastructure/repositories/firestore-pms-reservation.repository';
import { FirestoreStayRepository } from '../../src/infrastructure/repositories/firestore-stay.repository';
import { cloudbedsReservation } from '../support/cloudbeds-fixtures';
import { FakeFirestore } from '../support/fake-firestore';
import { stayFixture } from '../support/stay-fixtures';

const AT = '2026-11-25T12:00:00.000Z';

function pmsReservation(id: string, overrides: Parameters<typeof cloudbedsReservation>[0] = {}): PmsReservation {
  return toPmsReservation(cloudbedsReservation({ reservationID: id, ...overrides }), { syncedAt: AT, stayId: null });
}

describe('FirestorePmsReservationRepository (pms_reservations)', () => {
  let fake: FakeFirestore;
  let repo: FirestorePmsReservationRepository;

  beforeEach(() => {
    fake = new FakeFirestore();
    repo = new FirestorePmsReservationRepository(fake.asFirestore());
  });

  it('test_save_thenFindById_roundTripsWithoutStorageOnlyFields', async () => {
    await repo.save(pmsReservation('CB-1'));

    expect(await repo.findById('CB-1')).toEqual(pmsReservation('CB-1'));
    expect(fake.store(PMS_RESERVATIONS_COLLECTION).get('CB-1')).toMatchObject({ searchKeywords: expect.arrayContaining(['ferrer', 'cb-1']) });
    expect(await repo.findById('missing')).toBeNull();
  });

  it('test_findById_documentSavedBeforeRoomId_readsRoomIdNull', async () => {
    const { roomId: _roomId, ...legacy } = pmsReservation('CB-1');
    fake.store(PMS_RESERVATIONS_COLLECTION).set('CB-1', legacy);

    expect((await repo.findById('CB-1'))?.roomId).toBeNull();
  });

  it('test_page_filtersByInboxStatusSearchesAndOrdersByCheckIn', async () => {
    await repo.save(pmsReservation('CB-1', { guestName: 'Ana Ruiz', startDate: '2026-12-20', endDate: '2026-12-22' }));
    await repo.save(pmsReservation('CB-2', { guestName: 'Bruno Ruiz', startDate: '2026-12-05', endDate: '2026-12-07' }));
    await repo.save(pmsReservation('CB-3', { guestName: 'Carla Ruiz', status: 'canceled' }));

    const pending = await repo.page({ inboxStatus: 'PENDING', direction: 'asc', page: 1, pageSize: 25 });
    const byName = await repo.page({ q: 'bruno', direction: 'asc', page: 1, pageSize: 25 });
    const byId = await repo.page({ q: 'cb-3', direction: 'desc', page: 1, pageSize: 25 });
    const secondPage = await repo.page({ direction: 'desc', page: 2, pageSize: 1 });

    expect(pending.data.map((r) => r.reservationId)).toEqual(['CB-2', 'CB-1']);
    expect(pending.meta).toEqual({ page: 1, pageSize: 25, total: 2 });
    expect(byName.data.map((r) => r.reservationId)).toEqual(['CB-2']);
    expect(byId.data.map((r) => r.reservationId)).toEqual(['CB-3']);
    expect(secondPage.meta.total).toBe(3);
    expect(secondPage.data).toHaveLength(1);
  });
});

describe('FirestoreStayRepository PMS lookup', () => {
  it('test_findByPmsReservationId_returnsTheLinkedStayOnly', async () => {
    const stays = new FirestoreStayRepository(new FakeFirestore().asFirestore());
    const link = { provider: 'CLOUDBEDS' as const, reservationId: 'CB-9', syncedAt: AT, conflict: null };
    await stays.createStay(stayFixture({ stayId: 'stay-linked', pms: link }));
    await stays.createStay(stayFixture({ stayId: 'stay-local', guestTokenUuid: '22222222-2222-4222-8222-222222222222' }));

    expect((await stays.findByPmsReservationId('CB-9'))?.stayId).toBe('stay-linked');
    expect(await stays.findByPmsReservationId('CB-404')).toBeNull();
  });

  it('test_updateStay_withAlert_writesTheAlertInTheSameTransaction', async () => {
    const fake = new FakeFirestore();
    const stays = new FirestoreStayRepository(fake.asFirestore());
    await stays.createStay(stayFixture());

    await stays.updateStay('stay-test-1', (s) => ({ ...s, guestsCount: 4 }), (s) => ({
      alertId: 'alt_1', stayId: s.stayId, villaId: s.villaId, villaName: s.villaName, guestNames: '',
      category: 'RESERVATION', severity: 'HIGH', title: 't', summary: 's', sourceDocumentPath: '',
      assignedDepartment: null, isAcknowledged: false, acknowledgedByStaffId: null, acknowledgedAt: null, createdAt: AT,
    }));

    expect(fake.store('operational_alerts').get('alt_1')).toMatchObject({ stayId: 'stay-test-1' });
  });
});
