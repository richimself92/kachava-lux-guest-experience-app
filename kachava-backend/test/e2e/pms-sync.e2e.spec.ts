import request from 'supertest';
import { PmsUnavailableError } from '../../src/domain/ports/pms.ports';
import { REALTIME_SIGNAL_WRITER_PORT } from '../../src/domain/ports/realtime-signal.port';
import { RecordingRealtimeSignalWriter } from '../../src/infrastructure/realtime/recording-realtime-signal.writer';
import { ALERTS_COLLECTION } from '../../src/infrastructure/repositories/firestore-alert.repository';
import { PMS_RESERVATIONS_COLLECTION } from '../../src/infrastructure/repositories/firestore-pms-reservation.repository';
import { cloudbedsReservation } from '../support/cloudbeds-fixtures';
import { FakePmsReservations } from '../support/fake-pms-reservations';
import { createTestApp, createVillaAndStay, ensureResortTimeZone, TestApp } from '../support/test-app';
import { FixedClock } from '../support/trip-setup';

const ADMIN = '/api/v1/admin';
const INTERNAL_SYNC = '/api/v1/internal/pms/sync';
const SYNC_TOKEN = 's'.repeat(40);
const NOW = '2026-11-20T12:00:00.000Z';

describe('Cloudbeds reservation sync', () => {
  let t: TestApp;
  let pms: FakePmsReservations;
  let clock: FixedClock;
  let admin: Record<string, string>;

  const sync = () => request(t.server()).post(`${ADMIN}/pms/sync`).set(admin);
  const settings = async () => (await request(t.server()).get(`${ADMIN}/settings`).set(admin)).body.data;
  const inbox = (query = '') => request(t.server()).get(`${ADMIN}/pms/reservations${query}`).set(admin);
  const assign = (id: string, villaId: string) =>
    request(t.server()).post(`${ADMIN}/pms/reservations/${id}/assign`).set(admin).send({ villaId });
  const stayDetail = async (stayId: string) => (await request(t.server()).get(`${ADMIN}/stays/${stayId}`).set(admin)).body.data;
  const createVilla = async (name: string, capacity = 4) =>
    (await request(t.server()).post(`${ADMIN}/villas`).set(admin).send({
      name, category: 'Test', capacity, operationalStatus: 'AVAILABLE', housekeepingStatus: 'CLEAN', maintenanceStatus: 'OK',
    })).body.data.id as string;

  beforeEach(async () => {
    pms = new FakePmsReservations();
    clock = new FixedClock(new Date(NOW));
    t = await createTestApp(undefined, { clock, pms });
    admin = await t.adminHeaders();
    await ensureResortTimeZone(t);
  });

  afterEach(async () => {
    delete process.env.PMS_SYNC_TOKEN;
    await t.close();
  });

  describe('POST /admin/pms/sync', () => {
    it('test_sync_firstRun_fetchesFromResortTodayAndFillsTheInbox', async () => {
      pms.reservations = [
        cloudbedsReservation({ reservationID: 'CB-1' }),
        cloudbedsReservation({ reservationID: 'CB-2', status: 'canceled' }),
      ];

      const res = await sync();

      expect(res.status).toBe(201);
      expect(res.body.data).toEqual({
        fetched: 2, newPending: 1, updated: 0, cancelled: 0, conflicts: 0, dismissed: 1, lastSyncAt: NOW,
      });
      expect(pms.windows).toEqual([{ checkOutFrom: '2026-11-20' }]);
      expect(t.fake.store(PMS_RESERVATIONS_COLLECTION).get('CB-1')).toMatchObject({ inboxStatus: 'PENDING', adults: 2 });
      expect((await settings()).pms).toEqual({
        autoSync: false, intervalMinutes: 60, configured: true, lastSyncAt: NOW, lastSyncStatus: 'OK',
        lastSyncSummary: { fetched: 2, newPending: 1, updated: 0, cancelled: 0, conflicts: 0, dismissed: 1 },
        lastError: null,
      });
    });

    it('test_sync_nextRun_asksForChangesSinceLastSyncMinusTenMinutes', async () => {
      await sync();
      clock.current = new Date('2026-11-20T13:00:00.000Z');

      await sync();

      expect(pms.windows[1]).toEqual({ modifiedFrom: '2026-11-20T11:50:00.000Z' });
    });

    it('test_sync_sameReservationTwice_isNotNewPendingAgain', async () => {
      pms.reservations = [cloudbedsReservation({ reservationID: 'CB-1' })];
      await sync();

      const again = await sync();

      expect(again.body.data).toMatchObject({ fetched: 1, newPending: 0 });
    });

    it('test_sync_cloudbedsFailure_is502AndRecordsTheError', async () => {
      pms.failure = new PmsUnavailableError('Cloudbeds responded 401: Invalid API key');

      const res = await sync();

      expect(res.status).toBe(502);
      expect(res.body.message).toBe('Cloudbeds responded 401: Invalid API key');
      expect((await settings()).pms).toMatchObject({
        lastSyncStatus: 'ERROR', lastError: 'Cloudbeds responded 401: Invalid API key', lastSyncAt: null,
      });
    });

    it('test_sync_concierge_is403', async () => {
      const concierge = await t.staffHeaders('CONCIERGE_STAFF');

      expect((await request(t.server()).post(`${ADMIN}/pms/sync`).set(concierge)).status).toBe(403);
    });
  });

  describe('GET /admin/pms/reservations', () => {
    beforeEach(async () => {
      pms.reservations = [
        cloudbedsReservation({ reservationID: 'CB-1', guestName: 'Ana Ruiz', startDate: '2026-12-20', endDate: '2026-12-22' }),
        cloudbedsReservation({ reservationID: 'CB-2', guestName: 'Bruno Diaz', startDate: '2026-12-05', endDate: '2026-12-07' }),
        cloudbedsReservation({ reservationID: 'CB-3', guestName: 'Carla Ruiz', status: 'canceled' }),
      ];
      await sync();
    });

    it('test_list_pendingSortedByCheckInWithStandardMeta', async () => {
      const res = await inbox('?inboxStatus=PENDING&sort=checkIn:desc&pageSize=1&page=2');

      expect(res.status).toBe(200);
      expect(res.body.data.map((r: { reservationId: string }) => r.reservationId)).toEqual(['CB-2']);
      expect(res.body.meta).toMatchObject({ page: 2, pageSize: 1, total: 2 });
      expect(res.body.data[0]).toMatchObject({
        guestName: 'Bruno Diaz', adults: 2, children: 1, roomTypeName: 'Ocean Villa', sourceName: 'Booking.com',
        status: 'confirmed', inboxStatus: 'PENDING', stayId: null,
      });
      expect(res.body.data[0].searchKeywords).toBeUndefined();
    });

    it('test_list_searchByGuestName', async () => {
      const res = await inbox('?q=ruiz');

      expect(res.body.data.map((r: { reservationId: string }) => r.reservationId)).toEqual(['CB-3', 'CB-1']);
    });

    it('test_list_concierge_canRead', async () => {
      const concierge = await t.staffHeaders('CONCIERGE_STAFF');

      expect((await request(t.server()).get(`${ADMIN}/pms/reservations`).set(concierge)).status).toBe(200);
    });

    it.each(['?inboxStatus=NEW', '?sort=guestName:asc'])('test_list_invalidQuery_%s_is400', async (query) => {
      expect((await inbox(query)).status).toBe(400);
    });
  });

  describe('POST /admin/pms/reservations/:id/assign', () => {
    it('test_assign_createsTheLinkedStayLikePostStays', async () => {
      pms.reservations = [cloudbedsReservation({ reservationID: 'CB-1' })];
      await sync();
      const villaId = await createVilla('Villa Uno');

      const res = await assign('CB-1', villaId);

      expect(res.status).toBe(201);
      expect(res.body.data.magicLinkUrl).toMatch(/\?guestId=/);
      expect(res.body.data.stay).toMatchObject({
        villaId, checkInDate: '2026-12-10', checkOutDate: '2026-12-14', guestsCount: 3, status: 'PRE_ARRIVAL',
        guestProfile: { name: 'Lucia Ferrer', email: 'lucia@example.com', phone: '+34 600 000 000' },
        pms: { provider: 'CLOUDBEDS', reservationId: 'CB-1', syncedAt: NOW, conflict: null },
      });
      const stayId = res.body.data.stay.stayId;
      expect(t.fake.store(PMS_RESERVATIONS_COLLECTION).get('CB-1')).toMatchObject({ inboxStatus: 'LINKED', stayId });
      expect((await stayDetail(stayId)).pms).toMatchObject({ reservationId: 'CB-1' });
      const folio = await request(t.server()).get(`${ADMIN}/stays/${stayId}/folio`).set(admin);
      expect(folio.body.data.pmsIntegrated).toBe(true);
      expect((await assign('CB-1', villaId)).status).toBe(409);
    });

    it('test_assign_checkInAlreadyPast_isAllowed', async () => {
      pms.reservations = [cloudbedsReservation({ reservationID: 'CB-1', status: 'checked_in', startDate: '2026-11-18' })];
      await sync();

      const res = await assign('CB-1', await createVilla('Villa Uno'));

      expect(res.status).toBe(201);
      expect(res.body.data.stay.checkInDate).toBe('2026-11-18');
    });

    it('test_assign_overlapOrCapacity_isRejectedAndStaysPending', async () => {
      const taken = await createVillaAndStay(t, { villaName: 'Villa Dos', guestName: 'Other', checkIn: '2026-12-11', checkOut: '2026-12-13' });
      pms.reservations = [
        cloudbedsReservation({ reservationID: 'CB-1' }),
        cloudbedsReservation({ reservationID: 'CB-2', adults: '9' }),
      ];
      await sync();

      const overlap = await assign('CB-1', taken.villaId);
      expect(overlap.status).toBe(409);
      expect(overlap.body).toMatchObject({ statusCode: 409, message: 'Villa Villa Dos is already booked for these dates' });
      expect((await assign('CB-2', await createVilla('Villa Tres', 4))).status).toBe(422);
      expect(t.fake.store(PMS_RESERVATIONS_COLLECTION).get('CB-1')).toMatchObject({ inboxStatus: 'PENDING', stayId: null });
    });

    it('test_assign_unknownReservation_is404_andConcierge403', async () => {
      const villaId = await createVilla('Villa Uno');
      const concierge = await t.staffHeaders('CONCIERGE_STAFF');

      expect((await assign('CB-404', villaId)).status).toBe(404);
      expect((await request(t.server()).post(`${ADMIN}/pms/reservations/CB-404/assign`).set(concierge).send({ villaId })).status)
        .toBe(403);
      expect((await assign('CB-404', '')).status).toBe(400);
    });
  });

  describe('linked stays follow Cloudbeds', () => {
    let stayId: string;
    let villaId: string;
    let signals: RecordingRealtimeSignalWriter;

    beforeEach(async () => {
      pms.reservations = [cloudbedsReservation({ reservationID: 'CB-1' })];
      await sync();
      villaId = await createVilla('Villa Uno');
      stayId = (await assign('CB-1', villaId)).body.data.stay.stayId;
      signals = t.app.get(REALTIME_SIGNAL_WRITER_PORT);
      signals.batches.length = 0;
    });

    it('test_sync_changedGuestAndDates_updatesTheStayAndSignals', async () => {
      pms.reservations = [cloudbedsReservation({
        reservationID: 'CB-1', guestName: 'Lucia Ferrer Gil', startDate: '2026-12-11', endDate: '2026-12-16', adults: '1', children: '0',
      })];

      const res = await sync();

      expect(res.body.data).toMatchObject({ fetched: 1, updated: 1, newPending: 0 });
      expect(await stayDetail(stayId)).toMatchObject({
        guestName: 'Lucia Ferrer Gil', checkIn: '2026-12-11', checkOut: '2026-12-16', nights: 5, guestsCount: 1,
        pms: { reservationId: 'CB-1', conflict: null },
      });
      expect(signals.batches.map((b) => b.topic)).toContain('stay');
    });

    it('test_sync_newDatesOverlapAnotherStay_keepsDatesFlagsConflictAndAlertsOnce', async () => {
      const blocker = await request(t.server()).post(`${ADMIN}/stays`).set(admin).send({
        guestName: 'Blocker', villaId, guestsCount: 2, checkIn: '2026-12-20', checkOut: '2026-12-25',
      });
      expect(blocker.status).toBe(201);
      pms.reservations = [cloudbedsReservation({ reservationID: 'CB-1', startDate: '2026-12-18', endDate: '2026-12-22' })];

      const first = await sync();
      await sync();

      expect(first.body.data).toMatchObject({ conflicts: 1, updated: 0 });
      expect(await stayDetail(stayId)).toMatchObject({ checkIn: '2026-12-10', pms: { conflict: 'DATES_OVERLAP' } });
      const alerts = [...t.fake.store(ALERTS_COLLECTION).values()].filter((a) => a.stayId === stayId && a.severity === 'HIGH');
      expect(alerts).toHaveLength(1);
      expect(signals.batches.map((b) => b.topic)).toEqual(expect.arrayContaining(['stay', 'notifications']));
    });

    it('test_sync_canceledInCloudbeds_cancelsTheStay', async () => {
      pms.reservations = [cloudbedsReservation({ reservationID: 'CB-1', status: 'canceled' })];

      const res = await sync();

      expect(res.body.data).toMatchObject({ cancelled: 1 });
      expect(await stayDetail(stayId)).toMatchObject({ status: 'CANCELLED', cancellationReason: 'Cancelled in Cloudbeds' });
    });

    it('test_sync_nothingChanged_publishesNothing', async () => {
      await sync();

      expect(signals.batches).toEqual([]);
    });
  });

  describe('POST /internal/pms/sync (scheduler)', () => {
    const internal = (token?: string) => {
      const req = request(t.server()).post(INTERNAL_SYNC);
      return token === undefined ? req : req.set('X-Sync-Token', token);
    };
    const patchPms = (pmsPatch: Record<string, unknown>) =>
      request(t.server()).patch(`${ADMIN}/settings`).set(admin).send({ pms: pmsPatch });

    it('test_internal_missingOrWrongToken_is401', async () => {
      process.env.PMS_SYNC_TOKEN = SYNC_TOKEN;

      expect((await internal()).status).toBe(401);
      expect((await internal('x'.repeat(40))).status).toBe(401);
      expect((await internal('short')).status).toBe(401);
    });

    it('test_internal_tokenNotConfigured_is401', async () => {
      expect((await internal(SYNC_TOKEN)).status).toBe(401);
    });

    it('test_internal_autoSyncOff_doesNotRun', async () => {
      process.env.PMS_SYNC_TOKEN = SYNC_TOKEN;

      const res = await internal(SYNC_TOKEN);

      expect(res.status).toBe(201);
      expect(res.body.data).toEqual({ ran: false });
      expect(pms.windows).toEqual([]);
    });

    it('test_internal_autoSyncOn_runsOncePerInterval', async () => {
      process.env.PMS_SYNC_TOKEN = SYNC_TOKEN;
      expect((await patchPms({ autoSync: true, intervalMinutes: 30 })).status).toBe(200);

      const first = await internal(SYNC_TOKEN);
      clock.current = new Date('2026-11-20T12:29:00.000Z');
      const tooSoon = await internal(SYNC_TOKEN);
      clock.current = new Date('2026-11-20T12:30:00.000Z');
      const due = await internal(SYNC_TOKEN);

      expect(first.body.data).toEqual({
        ran: true, summary: { fetched: 0, newPending: 0, updated: 0, cancelled: 0, conflicts: 0, dismissed: 0 },
      });
      expect(tooSoon.body.data).toEqual({ ran: false });
      expect(due.body.data.ran).toBe(true);
    });
  });

  describe('settings.pms', () => {
    it('test_patchSettings_acceptsOnlyAutoSyncAndInterval', async () => {
      const res = await request(t.server()).patch(`${ADMIN}/settings`).set(admin)
        .send({ pms: { autoSync: true, intervalMinutes: 15, lastSyncAt: '2020-01-01T00:00:00.000Z', configured: false } });

      expect(res.status).toBe(200);
      expect(res.body.data.pms).toMatchObject({ autoSync: true, intervalMinutes: 15, lastSyncAt: null, configured: true });
      expect((await settings()).pms).toMatchObject({ autoSync: true, intervalMinutes: 15 });
    });

    it('test_patchSettings_partialPms_keepsTheOtherField', async () => {
      await request(t.server()).patch(`${ADMIN}/settings`).set(admin).send({ pms: { intervalMinutes: 180 } });
      await request(t.server()).patch(`${ADMIN}/settings`).set(admin).send({ pms: { autoSync: true } });

      expect((await settings()).pms).toMatchObject({ autoSync: true, intervalMinutes: 180 });
    });

    it.each([{ intervalMinutes: 45 }, { autoSync: 'yes' }])('test_patchSettings_invalidPms_%j_is400', async (pmsPatch) => {
      expect((await request(t.server()).patch(`${ADMIN}/settings`).set(admin).send({ pms: pmsPatch })).status).toBe(400);
    });
  });
});

describe('Cloudbeds sync without an API key', () => {
  it('test_sync_withoutKey_is503AndSettingsSayNotConfigured', async () => {
    delete process.env.CLOUDBEDS_API_KEY;
    const t = await createTestApp();
    const admin = await t.adminHeaders();

    const res = await request(t.server()).post(`${ADMIN}/pms/sync`).set(admin);
    const settings = await request(t.server()).get(`${ADMIN}/settings`).set(admin);
    await t.close();

    expect(res.status).toBe(503);
    expect(res.body.message).toBe('Cloudbeds is not configured');
    expect(settings.body.data.pms.configured).toBe(false);
  });
});
