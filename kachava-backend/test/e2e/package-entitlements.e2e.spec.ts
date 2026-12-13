import request from 'supertest';
import { createTestApp, ensureResortTimeZone, TestApp } from '../support/test-app';
import { arrivalBody, createTransportService, patchSettings, TRANSPORT_SETTINGS } from '../support/trip-setup';

const ADMIN = '/api/v1/admin';
const CHECK_IN = '2026-12-20';
const CHECK_OUT = '2026-12-24';

const inclusion = (ratePlan: 'STANDARD' | 'VPO', extra: object = {}) => ({ ratePlan, quantity: 1, ...extra });

async function post(t: TestApp, path: string, body: object) {
  return request(t.server()).post(`${ADMIN}${path}`).set(await t.adminHeaders()).send(body);
}

async function createBookingService(t: TestApp, name: string, packageInclusions: object[], kind = 'EXPERIENCE') {
  const res = await post(t, '/services', {
    kind, section: kind === 'BREAKFAST' ? 'DINING' : 'EXPERIENCES', usageType: 'BOOKING',
    name: { en: name, es: name }, shortDescription: { en: 'Short', es: 'Corta' },
    cover: { storagePath: 'catalog/services/cover.jpg' }, status: 'ACTIVE',
    pricing: { mode: 'FIXED', amount: 300, chargeToFolio: true },
    packageInclusions,
  });
  if (res.status !== 201) throw new Error(`service: ${res.status} ${JSON.stringify(res.body)}`);
  return res.body.data.id as string;
}

/** A K’uhul villa by its category name: the preset fills the policy (6 adults + 2 infants). */
async function createKuhulVilla(t: TestApp) {
  const res = await post(t, '/villas', {
    name: 'Villa 101', category: 'Villa K’uhul — Divine', capacity: 8, operationalStatus: 'AVAILABLE',
    housekeepingStatus: 'CLEAN', maintenanceStatus: 'OK',
  });
  if (res.status !== 201) throw new Error(`villa: ${res.status} ${JSON.stringify(res.body)}`);
  return res.body.data;
}

describe('Villa policy, rate plans and package entitlements', () => {
  let t: TestApp;
  let yacht: string;
  let breakfast: string;
  let golf: string;
  let lux: string;
  let villaId: string;

  beforeEach(async () => {
    t = await createTestApp();
    await ensureResortTimeZone(t);
    await patchSettings(t, TRANSPORT_SETTINGS);
    yacht = await createBookingService(t, 'Yacht', [inclusion('VPO')]);
    breakfast = await createBookingService(t, 'Breakfast', [inclusion('VPO', { perNight: true })], 'BREAKFAST');
    golf = await createBookingService(t, 'Golf', [
      inclusion('VPO', { quantity: 2, choiceGroup: 'BESPOKE_CHOICE', choiceOption: 'GOLF' }),
    ]);
    lux = await createTransportService(t, { packageInclusions: [inclusion('VPO')] });
    await createTransportService(t, { name: { en: 'Standard', es: 'Estándar' }, packageInclusions: [inclusion('STANDARD')] });
    villaId = (await createKuhulVilla(t)).id;
  });

  afterEach(async () => t.close());

  async function createStay(body: object = {}) {
    return post(t, '/stays', {
      guestName: 'Vera Package', villaId, checkIn: CHECK_IN, checkOut: CHECK_OUT,
      ratePlan: 'VPO', adultsCount: 2, childrenUnder3Count: 1, reservationCode: 'KL-1001', ...body,
    });
  }

  describe('villas', () => {
    it('test_categoryPreset_fillsTheVillaPolicy_whenNotGiven', async () => {
      const res = await request(t.server()).get(`${ADMIN}/villas/${villaId}`).set(await t.adminHeaders());
      expect(res.body.data).toMatchObject({
        bedrooms: 3, bathrooms: 3.5, areaSqFt: 2560, maxAdults: 6, maxChildrenUnder3: 2, heroImage: null,
      });
      expect(res.body.data.highlights.en).toContain('Santo Tomás marble');
    });

    it('test_aVillaOfTheRetiredVipCategory_keepsItsOwnValues', async () => {
      const res = await post(t, '/villas', {
        name: 'Legacy VIP', category: 'KAAN_VIP', capacity: 6, bedrooms: 2, maxAdults: 4, maxChildrenUnder3: 2,
        operationalStatus: 'AVAILABLE', housekeepingStatus: 'CLEAN', maintenanceStatus: 'OK',
      });
      expect(res.status).toBe(201);
      expect(res.body.data).toMatchObject({ category: 'KAAN_VIP', bedrooms: 2, maxAdults: 4, highlights: null });
    });

    it('test_villaFields_roundTrip_andHeroImageMustBeACatalogUpload', async () => {
      const headers = await t.adminHeaders();
      const ok = await request(t.server()).patch(`${ADMIN}/villas/${villaId}`).set(headers).send({
        heroImage: { storagePath: 'catalog/villas/vip.jpg', alt: { en: 'Facade', es: 'Fachada' }, usageRightsConfirmed: true },
        highlights: { en: 'Roman bath', es: 'Baño romano' },
        maxAdults: 3,
      });
      expect(ok.status).toBe(200);
      expect(ok.body.data).toMatchObject({ maxAdults: 3, highlights: { en: 'Roman bath' } });
      expect(ok.body.data.heroImage.storagePath).toBe('catalog/villas/vip.jpg');
      const bad = await request(t.server()).patch(`${ADMIN}/villas/${villaId}`).set(headers)
        .send({ heroImage: 'https://elsewhere.test/x.jpg' });
      expect(bad.status).toBe(422);
    });
  });

  describe('stays', () => {
    it('test_vpoStay_storesPartyCode_andBuildsEntitlementsFromTheCatalog', async () => {
      const res = await createStay();
      expect(res.status).toBe(201);
      const stay = res.body.data.stay;
      expect(stay).toMatchObject({
        ratePlan: 'VPO', adultsCount: 2, childrenUnder3Count: 1, guestsCount: 3, reservationCode: 'KL-1001',
      });
      expect(stay.packageEntitlements.map((e: { serviceId: string; includedQuantity: number }) => [e.serviceId, e.includedQuantity]))
        .toEqual(expect.arrayContaining([[yacht, 1], [breakfast, 4], [golf, 2], [lux, 2]]));
      expect(stay.packageEntitlements).toHaveLength(4);
    });

    it('test_standardStay_onlyGetsTheStandardTransfer', async () => {
      const stay = (await createStay({ ratePlan: 'STANDARD' })).body.data.stay;
      expect(stay.packageEntitlements).toHaveLength(1);
      expect(stay.packageEntitlements[0].includedQuantity).toBe(2);
    });

    it('test_noRatePlan_isStandard', async () => {
      const stay = (await createStay({ ratePlan: undefined })).body.data.stay;
      expect(stay.ratePlan).toBe('STANDARD');
    });

    it.each([
      [{ adultsCount: 7 }, 'at most 6 adults'],
      [{ childrenUnder3Count: 3 }, 'at most 2 children under 3'],
      [{ adultsCount: 0 }, 'at least 1 adult'],
    ])('test_occupancy_%j_is422', async (body, message) => {
      const res = await createStay(body);
      expect(res.status).toBe(422);
      expect(JSON.stringify(res.body)).toContain(message);
    });

    it('test_patchRatePlan_rebuildsEntitlements', async () => {
      const stay = (await createStay({ ratePlan: 'STANDARD' })).body.data.stay;
      const res = await request(t.server()).patch(`${ADMIN}/stays/${stay.stayId}`).set(await t.adminHeaders())
        .send({ ratePlan: 'VPO', adultsCount: 3, childrenUnder3Count: 0, reservationCode: 'KL-2' });
      expect(res.status).toBe(200);
      expect(res.body.data).toMatchObject({ ratePlan: 'VPO', adultsCount: 3, childrenUnder3Count: 0, reservationCode: 'KL-2' });
      expect(res.body.data.packageEntitlements).toHaveLength(4);
      const tooMany = await request(t.server()).patch(`${ADMIN}/stays/${stay.stayId}`).set(await t.adminHeaders())
        .send({ adultsCount: 7 });
      expect(tooMany.status).toBe(422);
    });
  });

  describe('reservation edge cases', () => {
    it('test_emptyPatch_is422_andChangesNothing', async () => {
      const stay = (await createStay()).body.data.stay;
      const res = await request(t.server()).patch(`${ADMIN}/stays/${stay.stayId}`).set(await t.adminHeaders()).send({});
      expect(res.status).toBe(422);
      const after = await request(t.server()).get(`${ADMIN}/stays/${stay.stayId}`).set(await t.adminHeaders());
      expect(after.body.data).toMatchObject({ ratePlan: 'VPO', adultsCount: 2 });
    });

    it('test_patch_cannotMoveTheDates_soEntitlementsOnlyFollowPlanAndPms', async () => {
      // Dates come from the reservation (or Cloudbeds); an admin PATCH with dates alone changes nothing.
      const stay = (await createStay()).body.data.stay;
      const res = await request(t.server()).patch(`${ADMIN}/stays/${stay.stayId}`).set(await t.adminHeaders())
        .send({ checkOut: '2026-12-22' });
      expect(res.status).toBe(422);
      const after = await request(t.server()).get(`${ADMIN}/stays/${stay.stayId}`).set(await t.adminHeaders());
      expect(after.body.data).toMatchObject({ checkOut: CHECK_OUT, nights: 4 });
    });

    it('test_defaultTestClock_isPinned_soStaysBeforeTheRealDateAreStillUpcoming', async () => {
      // The real calendar is past 2026-11-21; the pinned test clock (2026-11-20) keeps it upcoming.
      const res = await createStay({ checkIn: '2026-11-21', checkOut: '2026-11-23' });
      expect(res.status).toBe(201);
    });
  });

  describe('guest bookings and trips', () => {
    let guest: string;

    beforeEach(async () => {
      guest = `/api/v1/stays/${(await createStay()).body.data.stay.guestTokenUuid}`;
    });

    const book = (serviceId: string) =>
      request(t.server()).post(`${guest}/bookings`).send({ serviceId, scheduledDate: '2026-12-21' });

    it('test_guestView_showsTheVillaHeroHighlightsAndFacts', async () => {
      await request(t.server()).patch(`${ADMIN}/villas/${villaId}`).set(await t.adminHeaders()).send({
        heroImage: { storagePath: 'catalog/villas/vip.jpg', alt: { en: 'Facade', es: 'Fachada' } },
      });
      const villa = (await request(t.server()).get(guest)).body.data.villa;
      expect(villa).toMatchObject({ category: 'Villa K’uhul — Divine', bedrooms: 3, bathrooms: 3.5, areaSqFt: 2560 });
      expect(villa.heroImage).toMatchObject({ storagePath: 'catalog/villas/vip.jpg', alt: { en: 'Facade' } });
      expect(villa.heroImage.url).toContain('catalog/villas/vip.jpg');
      expect(villa.highlights.es).toContain('mármol Santo Tomás');
      expect(villa).not.toHaveProperty('maxAdults');
    });

    it('test_entitledBooking_isComplimentary_andFolioShowsTheSaving', async () => {
      const first = await book(yacht);
      expect(first.status).toBe(201);
      expect(first.body.data).toMatchObject({ isComplimentary: true, priceChargedUSD: 0, originalValuationUSD: 300 });
      const view = (await request(t.server()).get(guest)).body.data;
      expect(view.folioSummary).toMatchObject({ complimentarySavingsUSD: 300, incidentalsSubtotalUSD: 0 });
      expect(view.folioItems[0]).toMatchObject({ isComplimentary: true, chargedAmountUSD: 0 });
      expect(view.ratePlan).toBe('VPO');
      expect(view.packageEntitlements.find((e: { serviceId: string }) => e.serviceId === yacht))
        .toMatchObject({ includedQuantity: 1, usedQuantity: 1, remainingQuantity: 0 });
    });

    it('test_beyondTheEntitlement_isCharged', async () => {
      await book(yacht);
      const second = await book(yacht);
      expect(second.body.data).toMatchObject({ isComplimentary: false, priceChargedUSD: 300 });
    });

    it('test_cancellingAComplimentaryBooking_releasesTheUnit', async () => {
      const booking = (await book(yacht)).body.data;
      await request(t.server()).post(`${guest}/bookings/${booking.bookingId}/cancel`);
      const view = (await request(t.server()).get(guest)).body.data;
      expect(view.packageEntitlements.find((e: { serviceId: string }) => e.serviceId === yacht).remainingQuantity).toBe(1);
      expect((await book(yacht)).body.data.isComplimentary).toBe(true);
    });

    it('test_changingTheParty_keepsAComplimentaryBookingFree', async () => {
      const booking = (await book(golf)).body.data;
      const res = await request(t.server()).patch(`${guest}/bookings/${booking.bookingId}`).send({ partySize: 3 });
      expect(res.body.data).toMatchObject({ isComplimentary: true, priceChargedUSD: 0 });
    });

    it('test_entitledAirportTrip_isComplimentary_andCancelReleasesIt', async () => {
      const trip = await request(t.server()).post(`${guest}/trips`)
        .send(arrivalBody(lux, { flight: { airline: 'Test Air', number: 'TA 1', scheduledAt: '2026-12-20T14:30' } }));
      expect(trip.status).toBe(201);
      expect(trip.body.data.isComplimentary).toBe(true);
      const used = (await request(t.server()).get(guest)).body.data.packageEntitlements
        .find((e: { serviceId: string }) => e.serviceId === lux);
      expect(used).toMatchObject({ usedQuantity: 1, remainingQuantity: 1 });
      await request(t.server()).post(`${guest}/trips/${trip.body.data.tripId}/cancel`);
      const released = (await request(t.server()).get(guest)).body.data.packageEntitlements
        .find((e: { serviceId: string }) => e.serviceId === lux);
      expect(released.usedQuantity).toBe(0);
    });
  });
});
