import request from 'supertest';
import { SETTINGS_COLLECTION, SETTINGS_DOCUMENT_ID } from '../../src/infrastructure/repositories/firestore-settings.repository';
import { VillaAvailabilityService } from '../../src/modules/villas/villa-availability.service';
import { cloudbedsReservation } from '../support/cloudbeds-fixtures';
import { FakePmsReservations } from '../support/fake-pms-reservations';
import { forbiddenKeysIn } from '../support/guest-view-assertions';
import { storedAlerts } from '../support/stored-alerts';
import { createTestApp, createVillaAndStay, ensureResortTimeZone, TestApp } from '../support/test-app';
import { FixedClock } from '../support/trip-setup';

const ADMIN = '/api/v1/admin';
const OTA_SOURCE = { sourceName: 'Booking.com', sourceID: 'ss-5' };

describe('Welcome email approval', () => {
  let t: TestApp;
  let pms: FakePmsReservations;
  let clock: FixedClock;
  let admin: Record<string, string>;

  const get = async (path: string) => (await request(t.server()).get(`${ADMIN}${path}`).set(admin)).body.data;
  const post = (path: string, body: object = {}) => request(t.server()).post(`${ADMIN}${path}`).set(admin).send(body);
  const patch = (path: string, body: object) => request(t.server()).patch(`${ADMIN}${path}`).set(admin).send(body);
  const mark = (stayId: string, value: string) => post(`/stays/${stayId}/welcome-email/mark`, { mark: value });
  const notices = () => storedAlerts(t.fake, 'RESERVATION').filter((a) => a.targetRef?.type === 'PMS_RESERVATION');
  const syncThat = async (...reservations: ReturnType<typeof cloudbedsReservation>[]) => {
    pms.reservations = reservations;
    return post('/pms/sync');
  };
  const assignOtaStay = async (overrides: Parameters<typeof cloudbedsReservation>[0] = {}) => {
    await syncThat(cloudbedsReservation({ reservationID: 'CB-1', ...OTA_SOURCE, ...overrides }));
    const villa = await post('/villas', {
      name: 'Villa Uno', category: 'Test', capacity: 4, operationalStatus: 'AVAILABLE', housekeepingStatus: 'CLEAN', maintenanceStatus: 'OK',
    });
    return (await post('/pms/reservations/CB-1/assign', { villaId: villa.body.data.id })).body.data.stay;
  };

  beforeEach(async () => {
    pms = new FakePmsReservations();
    clock = new FixedClock(new Date('2026-11-20T15:00:00.000Z'));
    t = await createTestApp(undefined, { clock, pms });
    admin = await t.adminHeaders();
    await ensureResortTimeZone(t);
  });
  afterEach(async () => t.close());

  describe('guest email typed by staff', () => {
    it('test_assignedOtaStay_staysOta_untilStaffTypeTheEmail_whichTheSyncThenKeeps', async () => {
      const { stayId } = await assignOtaStay();
      expect(await get(`/stays/${stayId}`)).toMatchObject({ email: 'lucia@example.com', emailSetByStaff: false });
      const letter = (await post(`/stays/${stayId}/welcome-email/preview`)).body.data;
      expect(letter).toMatchObject({ channel: 'OTA_MESSAGE', blocker: 'OTA_STAY' });
      expect(letter.text).not.toContain('guestId=');

      const saved = await patch(`/stays/${stayId}`, { email: ' real@test.local ' });
      await syncThat(cloudbedsReservation({ reservationID: 'CB-1', ...OTA_SOURCE, guestName: 'Lucia Nueva' }));

      expect(saved.body.data).toMatchObject({ email: 'real@test.local', emailSetByStaff: true });
      expect(await get(`/stays/${stayId}`)).toMatchObject({ guestName: 'Lucia Nueva', email: 'real@test.local', emailSetByStaff: true });
      expect((await post(`/stays/${stayId}/welcome-email/preview`)).body.data).toMatchObject({ channel: 'EMAIL', to: 'real@test.local', blocker: null });
    });

    it('test_anEmailSavedWhileTheSyncRuns_isNotLost', async () => {
      const { stayId } = await assignOtaStay();
      jest.spyOn(t.app.get(VillaAvailabilityService), 'isTakenByAnotherStay').mockImplementationOnce(async () => {
        await patch(`/stays/${stayId}`, { email: 'real@test.local' });
        return false;
      });

      await syncThat(cloudbedsReservation({ reservationID: 'CB-1', ...OTA_SOURCE, endDate: '2026-12-15' }));

      expect(await get(`/stays/${stayId}`)).toMatchObject({ checkOut: '2026-12-15', email: 'real@test.local', emailSetByStaff: true });
    });

    it.each(['', 'nope', null, `${'a'.repeat(250)}@test.local`])('test_email_%s_is400', async (email) => {
      const { stayId } = await createVillaAndStay(t, { villaName: 'Villa Dos', guestName: 'Ana Ruiz' });
      expect((await patch(`/stays/${stayId}`, { email })).status).toBe(400);
    });

    it('test_aStayCreatedByStaff_setsTheFlag_onlyWithAnEmail', async () => {
      const first = await createVillaAndStay(t, { villaName: 'Villa Dos', guestName: 'Ana Ruiz' });
      const second = await post('/stays', {
        guestName: 'Bea Ruiz', villaId: first.villaId, guestsCount: 2, checkIn: '2026-12-10', checkOut: '2026-12-12', email: 'bea@test.local',
      });
      expect((await get(`/stays/${first.stayId}`)).emailSetByStaff).toBe(false);
      expect((await get(`/stays/${second.body.data.stay.stayId}`)).emailSetByStaff).toBe(true);
    });
  });

  describe('preview', () => {
    it('test_preselectsTheCountryLanguage_andStaffWin', async () => {
      const guestList = { '76': { guestEmail: 'lucia@example.com', isMainGuest: true, guestCountry: 'mx' } };
      const { stayId } = await assignOtaStay({ guestList });
      const preview = async (body: object = {}) => (await post(`/stays/${stayId}/welcome-email/preview`, body)).body.data;

      expect(await preview()).toMatchObject({
        language: 'es', suggestedLanguage: 'es', officeHours: { start: '09:00', end: '18:00', open: true },
      });
      expect(await preview({ language: 'en' })).toMatchObject({ language: 'en', suggestedLanguage: 'es' });
      await patch(`/stays/${stayId}`, { language: 'en' });
      expect(await preview()).toMatchObject({ language: 'en', suggestedLanguage: 'es' });
    });

    it('test_guest_neverSeesTheStaffFields', async () => {
      const { stayId, guestTokenUuid } = await assignOtaStay();
      await mark(stayId, 'CONTACT_REQUESTED');
      await patch(`/stays/${stayId}`, { email: 'real@test.local' });

      const guest = await request(t.server()).get(`/api/v1/stays/${guestTokenUuid}`);

      expect(guest.status).toBe(200);
      expect(forbiddenKeysIn(guest.body)).toEqual([]);
    });
  });

  describe('marks and queue', () => {
    it('test_queue_followsAnOtaStay_fromAskingToHandled', async () => {
      const { stayId } = await assignOtaStay();
      const queue = () => get('/welcome-emails');
      expect(await queue()).toMatchObject({ officeHours: { open: true }, rows: [{ stayId, state: 'ASK_CONTACT', source: { source: 'OTA', otaChannel: 'BOOKING_COM' } }] });

      const asked = await mark(stayId, 'CONTACT_REQUESTED');
      expect(asked.status).toBe(200);
      expect(asked.body.data).toEqual({ welcomeMark: { mark: 'CONTACT_REQUESTED', by: expect.any(String), at: '2026-11-20T15:00:00.000Z' } });
      expect((await queue()).rows[0]).toMatchObject({ state: 'WAITING_GUEST', since: '2026-11-20T15:00:00.000Z' });

      await patch(`/stays/${stayId}`, { email: 'real@test.local' });
      expect((await queue()).rows[0].state).toBe('TO_APPROVE');
      await mark(stayId, 'HANDLED');
      expect((await queue()).rows).toEqual([]);
      expect((await mark(stayId, 'REOPEN')).body.data).toEqual({ welcomeMark: null });
      expect((await queue()).rows).toHaveLength(1);
    });

    it('test_aBookingNotConfirmedInCloudbeds_isFlagged_untilItIsConfirmed', async () => {
      const { stayId } = await assignOtaStay({ status: 'not_confirmed' });
      const flags = async () => [
        (await get('/welcome-emails')).rows[0].notConfirmed,
        (await post(`/stays/${stayId}/welcome-email/preview`, {})).body.data.notConfirmed,
      ];
      expect(await flags()).toEqual([true, true]);

      await syncThat(cloudbedsReservation({ reservationID: 'CB-1', ...OTA_SOURCE, status: 'confirmed' }));

      expect(await flags()).toEqual([false, false]);
    });

    it('test_queue_isSortedByCheckIn', async () => {
      const late = await createVillaAndStay(t, { villaName: 'Villa Dos', guestName: 'Ana Ruiz', checkIn: '2026-12-20', checkOut: '2026-12-22' });
      const early = await createVillaAndStay(t, { villaName: 'Villa Tres', guestName: 'Bea Ruiz' });
      expect((await get('/welcome-emails')).rows.map((r: { stayId: string }) => r.stayId)).toEqual([early.stayId, late.stayId]);
    });

    it('test_marks_refuseBadInput_wrongStays_andOtherRoles', async () => {
      const { stayId } = await createVillaAndStay(t, { villaName: 'Villa Dos', guestName: 'Ana Ruiz' });
      const coordinator = await t.staffHeaders('DEPARTMENT_COORDINATOR');
      const concierge = await t.staffHeaders('CONCIERGE_STAFF');
      const queueAs = (headers: Record<string, string>) => request(t.server()).get(`${ADMIN}/welcome-emails`).set(headers);

      expect((await mark(stayId, 'CONTACT_REQUESTED')).status).toBe(422);
      expect((await mark(stayId, 'SENT')).status).toBe(400);
      expect((await mark('missing', 'HANDLED')).status).toBe(404);
      expect((await queueAs(coordinator)).status).toBe(403);
      expect((await queueAs(concierge)).status).toBe(200);
      expect((await queueAs({})).status).toBe(401);
    });
  });

  describe('new booking notice', () => {
    const booking = (reservationID = 'CB-9', overrides = {}) => cloudbedsReservation({ reservationID, ...overrides });

    it('test_theFirstSyncEver_notifiesNothing_norDoItsReservationsLater', async () => {
      await syncThat(booking());
      await syncThat(booking());
      expect(notices()).toEqual([]);
    });

    it('test_aNewReservation_isNotifiedOnce_andOpensWithoutAStay', async () => {
      await syncThat();
      await syncThat(booking(), booking('CB-10', { status: 'canceled' }));
      const [notice] = notices();
      const listed = (await get('/notifications')).find((n: { id: string }) => n.id === notice.alertId);
      await post(`/notifications/${notice.alertId}/read`);
      await syncThat(booking());

      expect(listed).toMatchObject({
        event: 'NEW_RESERVATION', category: 'RESERVATION', guestName: 'Lucia Ferrer', stayId: null, villaId: null, villaName: null,
        targetRef: { type: 'PMS_RESERVATION', id: 'CB-9', stayId: null },
      });
      expect(notices()).toHaveLength(1);
      expect(notices()[0].isAcknowledged).toBe(true);
    });

    it('test_twoOverlappingSyncs_notifyOnce', async () => {
      await syncThat();
      pms.reservations = [booking()];
      await Promise.all([post('/pms/sync'), post('/pms/sync')]);
      expect(notices()).toHaveLength(1);
    });

    it('test_aReinstatedReservation_isNotNotifiedAgain', async () => {
      await syncThat();
      await syncThat(booking());
      await syncThat(booking('CB-9', { status: 'canceled' }));
      await syncThat(booking());
      expect(notices()).toHaveLength(1);
    });

    it('test_aFailedNotice_doesNotLoseTheReservation', async () => {
      await syncThat();
      t.fake.failWritesWith(new Error('UNAVAILABLE'), 'operational_alerts');
      const res = await syncThat(booking());
      t.fake.failWritesWith(null);

      expect(res.body.data).toMatchObject({ newPending: 1 });
      expect((await get('/pms/reservations?inboxStatus=PENDING'))).toHaveLength(1);
      expect((await get('/settings')).pms.lastSyncStatus).toBe('OK');
    });
  });

  describe('office hours settings', () => {
    it('test_defaultsForStoredSettingsWithoutThem_andAreEditable', async () => {
      expect(t.fake.store(SETTINGS_COLLECTION).get(SETTINGS_DOCUMENT_ID)).toBeDefined();
      const stored = { ...t.fake.store(SETTINGS_COLLECTION).get(SETTINGS_DOCUMENT_ID) };
      delete stored.officeHours;
      t.fake.store(SETTINGS_COLLECTION).set(SETTINGS_DOCUMENT_ID, stored);
      expect((await get('/settings')).officeHours).toEqual({ start: '09:00', end: '18:00' });

      const saved = await patch('/settings', { officeHours: { start: '10:00', end: '15:00' } });

      expect(saved.body.data.officeHours).toEqual({ start: '10:00', end: '15:00' });
      expect((await get('/welcome-emails')).officeHours).toEqual({ start: '10:00', end: '15:00', open: true });
    });

    it.each([
      [{ start: '18:00', end: '09:00' }, 422], [{ start: '09:00', end: '09:00' }, 422],
      [{ start: '9:00', end: '18:00' }, 400], [{ start: '09:00' }, 400], [null, 400],
    ])('test_officeHours_%j_is%i', async (officeHours, status) => {
      expect((await patch('/settings', { officeHours })).status).toBe(status);
    });
  });
});
