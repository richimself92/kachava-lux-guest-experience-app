import request from 'supertest';
import { createTestApp, ensureResortTimeZone, TestApp } from '../support/test-app';

const ADMIN = '/api/v1/admin';
const CHECK_IN = '2026-12-20';
const CHECK_OUT = '2026-12-24';
type Source = 'OTA' | 'MARKETING_AGENCY' | 'DIRECT_STANDARD' | 'DIRECT_VPO';
const included = (source: Source, extra: object = {}) => ({ source, quantity: 1, ...extra });

describe('Inclusions by reservation source (ADR-015)', () => {
  let t: TestApp;
  let villaId: string;
  let breakfast: string;
  let yacht: string;

  const post = async (path: string, body: object) =>
    request(t.server()).post(`${ADMIN}${path}`).set(await t.adminHeaders()).send(body);
  const patch = async (path: string, body: object) =>
    request(t.server()).patch(`${ADMIN}${path}`).set(await t.adminHeaders()).send(body);
  const get = async (path: string) => request(t.server()).get(`${ADMIN}${path}`).set(await t.adminHeaders());

  async function service(name: string, kind: string, packageInclusions: object[]) {
    const res = await post('/services', {
      kind, section: kind === 'BREAKFAST' ? 'DINING' : 'EXPERIENCES', usageType: 'BOOKING',
      name: { en: name, es: name }, shortDescription: { en: 'Short', es: 'Corta' },
      cover: { storagePath: 'catalog/services/cover.jpg' }, status: 'ACTIVE',
      pricing: { mode: 'FIXED', amount: 300, chargeToFolio: true }, packageInclusions,
    });
    if (res.status !== 201) throw new Error(`service: ${res.status} ${JSON.stringify(res.body)}`);
    return res.body.data.id as string;
  }

  const createStay = (body: object) => post('/stays', {
    guestName: 'Ana Source', villaId, checkIn: CHECK_IN, checkOut: CHECK_OUT, adultsCount: 2, ...body,
  });
  const entitlements = async (stayId: string) =>
    (await get(`/stays/${stayId}`)).body.data.packageEntitlements.map((e: { serviceId: string; includedQuantity: number }) =>
      [e.serviceId, e.includedQuantity]);

  beforeEach(async () => {
    t = await createTestApp();
    await ensureResortTimeZone(t);
    breakfast = await service('Breakfast', 'BREAKFAST',
      (['OTA', 'MARKETING_AGENCY', 'DIRECT_VPO'] as const).map((s) => included(s, { perNight: true })));
    yacht = await service('Yacht', 'EXPERIENCE', [included('DIRECT_VPO')]);
    const villa = await post('/villas', {
      name: 'Villa 101', category: 'KUHUL', capacity: 8, operationalStatus: 'AVAILABLE',
      housekeepingStatus: 'CLEAN', maintenanceStatus: 'OK',
    });
    villaId = villa.body.data.id;
  });

  afterEach(async () => t.close());

  it('test_anOtaStay_getsBreakfastEveryNight_andShowsItsSource', async () => {
    const res = await createStay({ source: 'OTA', otaChannel: 'BOOKING_COM' });

    expect(res.status).toBe(201);
    const stayId = res.body.data.stay.stayId;
    expect(await entitlements(stayId)).toEqual([[breakfast, 4]]);
    const detail = (await get(`/stays/${stayId}`)).body.data;
    expect(detail).toMatchObject({
      ratePlan: 'STANDARD',
      source: { source: 'OTA', otaChannel: 'BOOKING_COM', agencyName: null, needsReview: false, setByStaff: true },
    });
    expect(detail.packageEntitlements[0]).toMatchObject({ serviceId: breakfast, serviceName: { en: 'Breakfast', es: 'Breakfast' } });
  });

  it('test_aLegacyRatePlan_isStillAccepted_asTheDirectSources', async () => {
    const vpo = (await createStay({ ratePlan: 'VPO' })).body.data.stay.stayId;
    expect((await get(`/stays/${vpo}`)).body.data.source).toMatchObject({ source: 'DIRECT_VPO' });
    // Catalog order: two services created in the same instant may list either way.
    const list = await entitlements(vpo);
    expect(list).toHaveLength(2);
    expect(list).toEqual(expect.arrayContaining([[breakfast, 4], [yacht, 1]]));
  });

  it('test_staffMoveTheSource_rebuildsTheEntitlements_keepingWhatWasUsed', async () => {
    const stayId = (await createStay({ source: 'DIRECT_STANDARD' })).body.data.stay.stayId;
    expect(await entitlements(stayId)).toEqual([]);

    const res = await patch(`/stays/${stayId}`, { source: 'MARKETING_AGENCY', agencyName: ' Lux Travel ' });

    expect(res.status).toBe(200);
    expect(res.body.data.source).toMatchObject({ source: 'MARKETING_AGENCY', agencyName: 'Lux Travel', needsReview: false });
    expect(res.body.data.ratePlan).toBe('STANDARD');
    expect(await entitlements(stayId)).toEqual([[breakfast, 4]]);
  });

  it('test_staffOverrideTheEntitlements_ofOneStay', async () => {
    const stayId = (await createStay({ source: 'OTA' })).body.data.stay.stayId;

    const res = await patch(`/stays/${stayId}`, { packageEntitlements: [
      { serviceId: breakfast, includedQuantity: 2 },
      { serviceId: yacht, includedQuantity: 1 },
    ] });

    expect(res.status).toBe(200);
    expect(await entitlements(stayId)).toEqual([[breakfast, 2], [yacht, 1]]);
    expect((await patch(`/stays/${stayId}`, { packageEntitlements: [{ serviceId: 'nope', includedQuantity: 1 }] })).status).toBe(422);
  });

  it('test_theGuest_seesTheExperienceMode_butNotTheAgency', async () => {
    const vpo = (await createStay({ source: 'DIRECT_VPO' })).body.data.stay.guestTokenUuid;
    const agency = await post('/stays', {
      guestName: 'Bo Agency', villaId, checkIn: '2027-01-10', checkOut: '2027-01-12', adultsCount: 2,
      source: 'MARKETING_AGENCY', agencyName: 'Lux Travel',
    });

    const vpoView = (await request(t.server()).get(`/api/v1/stays/${vpo}`)).body.data;
    const agencyView = (await request(t.server()).get(`/api/v1/stays/${agency.body.data.stay.guestTokenUuid}`)).body.data;

    expect(vpoView).toMatchObject({ reservationSource: 'DIRECT_VPO', experienceMode: 'PACKAGE', ratePlan: 'VPO' });
    expect(agencyView).toMatchObject({ reservationSource: 'MARKETING_AGENCY', experienceMode: 'A_LA_CARTE' });
    expect(JSON.stringify(agencyView)).not.toContain('Lux Travel');
  });

  it('test_theStaysList_filtersBySource_andShowsIt', async () => {
    await createStay({ source: 'OTA', otaChannel: 'AIRBNB' });
    await post('/stays', {
      guestName: 'Dee Direct', villaId, checkIn: '2027-01-10', checkOut: '2027-01-12', adultsCount: 2,
    });

    const ota = await get('/stays?source=OTA');

    expect(ota.body.meta.total).toBe(1);
    expect(ota.body.data[0]).toMatchObject({ guestName: 'Ana Source', source: { source: 'OTA', otaChannel: 'AIRBNB' } });
    expect((await get('/stays?source=DIRECT_STANDARD')).body.meta.total).toBe(1);
  });
});
