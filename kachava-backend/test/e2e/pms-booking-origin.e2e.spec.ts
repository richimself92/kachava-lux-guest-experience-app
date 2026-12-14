import request from 'supertest';
import { PMS_RESERVATIONS_COLLECTION } from '../../src/infrastructure/repositories/firestore-pms-reservation.repository';
import { cloudbedsReservation } from '../support/cloudbeds-fixtures';
import { FakePmsReservations } from '../support/fake-pms-reservations';
import { createTestApp, ensureResortTimeZone, TestApp } from '../support/test-app';
import { FixedClock } from '../support/trip-setup';

const ADMIN = '/api/v1/admin';
const NOW = '2026-11-20T12:00:00.000Z';
const EXPEDIA = { sourceID: 'ss-949071-1', sourceName: 'Expedia' };
const WEBSITE = { sourceID: 's-1', sourceName: 'Website/Booking Engine' };
const WALK_IN = { sourceID: 's-2', sourceName: 'Walk-In' };
const SAIL = { sourceID: 's-9', sourceName: 'SAIL' };
const ON_VPO_RATE = { guestList: { '76': { guestEmail: 'v@example.com', isMainGuest: true, rooms: [{ rateID: '901', ratePlanName: 'VPO' }] } } };

describe('Booking origin of Cloudbeds reservations and stays', () => {
  let t: TestApp;
  let pms: FakePmsReservations;
  let clock: FixedClock;
  let admin: Record<string, string>;

  const sync = () => request(t.server()).post(`${ADMIN}/pms/sync`).set(admin);
  const assign = async (id: string, villaId: string) =>
    (await request(t.server()).post(`${ADMIN}/pms/reservations/${id}/assign`).set(admin).send({ villaId })).body.data.stay.stayId as string;
  const stayDetail = async (stayId: string) => (await request(t.server()).get(`${ADMIN}/stays/${stayId}`).set(admin)).body.data;
  const stays = (query: string) => request(t.server()).get(`${ADMIN}/stays${query}`).set(admin);
  const createVilla = async (name: string) => (await request(t.server()).post(`${ADMIN}/villas`).set(admin).send({
    name, category: 'Test', capacity: 4, operationalStatus: 'AVAILABLE', housekeepingStatus: 'CLEAN', maintenanceStatus: 'OK',
  })).body.data.id as string;

  beforeEach(async () => {
    pms = new FakePmsReservations();
    clock = new FixedClock(new Date(NOW));
    t = await createTestApp(undefined, { clock, pms });
    admin = await t.adminHeaders();
    await ensureResortTimeZone(t);
    await request(t.server()).patch(`${ADMIN}/settings`).set(admin)
      .send({ pms: { vpoRule: { ratePlanNames: [], promoCodes: ['KACHAVAVPO'] } } });
  });

  afterEach(async () => {
    await t.close();
  });

  it('test_inbox_rowsCarrySourceIdAndOrigin', async () => {
    pms.reservations = [cloudbedsReservation({ reservationID: 'CB-1', ...EXPEDIA })];
    await sync();

    const res = await request(t.server()).get(`${ADMIN}/pms/reservations`).set(admin);

    expect(res.body.data[0]).toMatchObject({ sourceId: 'ss-949071-1', sourceName: 'Expedia', origin: { channel: 'OTA', label: 'Expedia' } });
  });

  it('test_assign_storesTheOriginOnTheStay_andRowsShowIt', async () => {
    pms.reservations = [cloudbedsReservation({ reservationID: 'CB-1', ...EXPEDIA })];
    await sync();

    const stayId = await assign('CB-1', await createVilla('Villa Uno'));

    const detail = await stayDetail(stayId);
    expect(detail.origin).toEqual({ channel: 'OTA', label: 'Expedia' });
    expect(detail.pms.origin).toEqual({ channel: 'OTA', label: 'Expedia' });
    expect((await stays('')).body.data[0].origin).toEqual({ channel: 'OTA', label: 'Expedia' });
  });

  it('test_resync_sourceChanged_updatesTheStayOrigin', async () => {
    pms.reservations = [cloudbedsReservation({ reservationID: 'CB-1', ...WALK_IN })];
    await sync();
    const stayId = await assign('CB-1', await createVilla('Villa Uno'));
    pms.reservations = [cloudbedsReservation({ reservationID: 'CB-1', ...WEBSITE })];

    const res = await sync();

    expect(res.body.data).toMatchObject({ updated: 1 });
    expect((await stayDetail(stayId)).origin).toEqual({ channel: 'WEBSITE', label: 'kachavalux.com' });
  });

  it('test_listedAgencySource_isAnAgencyOrigin_andAMarketingAgencyStay', async () => {
    await request(t.server()).patch(`${ADMIN}/settings`).set(admin).send({ pms: { agencyRule: { sourceNames: ['sail'] } } });
    pms.reservations = [cloudbedsReservation({ reservationID: 'CB-1', ...SAIL })];
    await sync();

    const stayId = await assign('CB-1', await createVilla('Villa Uno'));

    const detail = await stayDetail(stayId);
    expect(detail.origin).toEqual({ channel: 'AGENCY', label: 'SAIL' });
    expect(detail.source).toMatchObject({ source: 'MARKETING_AGENCY', agencyName: 'SAIL', needsReview: false });
    expect((await stays('?origin=AGENCY')).body.data.map((r: { origin: { label: string } }) => r.origin.label)).toEqual(['SAIL']);
  });

  it('test_agencyListedLater_theNextSyncMovesTheStayToMarketingAgency', async () => {
    pms.reservations = [cloudbedsReservation({ reservationID: 'CB-1', ...SAIL })];
    await sync();
    const stayId = await assign('CB-1', await createVilla('Villa Uno'));
    expect((await stayDetail(stayId)).source).toMatchObject({ source: 'DIRECT_STANDARD', needsReview: true });
    await request(t.server()).patch(`${ADMIN}/settings`).set(admin).send({ pms: { agencyRule: { sourceNames: ['SAIL'] } } });

    await sync();

    expect((await stayDetail(stayId)).source).toMatchObject({ source: 'MARKETING_AGENCY', agencyName: 'SAIL' });
  });

  it('test_manualStay_isKachavaManual', async () => {
    const created = await request(t.server()).post(`${ADMIN}/stays`).set(admin).send({
      guestName: 'Walk Up', villaId: await createVilla('Villa Uno'), guestsCount: 2, checkIn: '2026-12-20', checkOut: '2026-12-25',
    });

    expect((await stayDetail(created.body.data.stay.stayId)).origin).toEqual({ channel: 'MANUAL', label: 'Kachava' });
  });

  it('test_list_filtersByOrigin', async () => {
    pms.promoRates = { KACHAVAVPO: ['901'] };
    pms.reservations = [
      cloudbedsReservation({ reservationID: 'CB-1', ...EXPEDIA, startDate: '2026-12-01', endDate: '2026-12-03' }),
      cloudbedsReservation({ reservationID: 'CB-2', ...WEBSITE, ...ON_VPO_RATE, startDate: '2026-12-05', endDate: '2026-12-07' }),
    ];
    await sync();
    const villaId = await createVilla('Villa Uno');
    await assign('CB-1', villaId);
    await assign('CB-2', villaId);
    await request(t.server()).post(`${ADMIN}/stays`).set(admin).send({
      guestName: 'Walk Up', villaId, guestsCount: 2, checkIn: '2026-12-20', checkOut: '2026-12-25',
    });

    const names = async (origin: string) => (await stays(`?origin=${origin}`)).body.data.map((r: { guestName: string; origin: { label: string } }) => r.origin.label);

    expect(await names('OTA')).toEqual(['Expedia']);
    expect(await names('VPO')).toEqual(['Landing VPO']);
    expect(await names('MANUAL')).toEqual(['Kachava']);
    expect(await names('WEBSITE')).toEqual([]);
    expect((await stays('?origin=AIRBNB')).status).toBe(400);
  });

  it('test_vpoRateNoLongerSelling_keepsTheReservationVpo_andIsNotExposed', async () => {
    pms.promoRates = { KACHAVAVPO: ['901'] };
    pms.reservations = [cloudbedsReservation({ reservationID: 'CB-1', ...WEBSITE, ...ON_VPO_RATE })];
    await sync();
    pms.promoRates = {};
    clock.current = new Date('2026-11-21T12:00:00.000Z');

    await sync();

    expect(t.fake.store(PMS_RESERVATIONS_COLLECTION).get('CB-1')).toMatchObject({ ratePlan: 'VPO', origin: { channel: 'VPO' } });
    const settings = (await request(t.server()).get(`${ADMIN}/settings`).set(admin)).body.data;
    expect(settings.pms.vpoRateIds).toBeUndefined();
  });

  it('test_noReservationsFetched_keepsTheKnownVpoRates', async () => {
    pms.promoRates = { KACHAVAVPO: ['901'] };
    pms.reservations = [cloudbedsReservation({ reservationID: 'CB-1', ...ON_VPO_RATE })];
    await sync();
    pms.reservations = [];
    await sync();
    pms.promoRates = {};
    pms.reservations = [cloudbedsReservation({ reservationID: 'CB-1', ...ON_VPO_RATE })];

    await sync();

    expect(t.fake.store(PMS_RESERVATIONS_COLLECTION).get('CB-1')).toMatchObject({ ratePlan: 'VPO' });
  });
});
