import request from 'supertest';
import { storedAlerts } from '../support/stored-alerts';
import { createTestApp, ensureResortTimeZone, TestApp } from '../support/test-app';
import { FixedClock, TRIP_NOW } from '../support/trip-setup';

const ADMIN = '/api/v1/admin';
/** Resort day 2026-11-20 is TRIP_NOW; the stay arrives the 21st and leaves the 24th. */
const ARRIVAL_DAY = new Date('2026-11-21T16:00:00.000Z');
const DEPARTURE_DAY = new Date('2026-11-24T15:00:00.000Z');

describe('Digital villa check-in, release waiver and express check-out', () => {
  let t: TestApp;
  let clock: FixedClock;
  let villaId: string;
  let stayId: string;
  let guest: string;

  async function admin() {
    return t.adminHeaders();
  }

  async function settings(body: object) {
    const res = await request(t.server()).patch(`${ADMIN}/settings`).set(await admin()).send(body);
    expect(res.status).toBe(200);
    return res.body.data;
  }

  async function villa(body: object) {
    await request(t.server()).patch(`${ADMIN}/villas/${villaId}`).set(await admin()).send(body);
  }

  const LEAD = { fullName: 'Ana Check', nationality: 'Mexico', dateOfBirth: '1990-04-12', passportNumber: 'G123' };
  const SECOND = { fullName: 'Leo Check', nationality: 'Mexico', dateOfBirth: '2015-06-01', passportNumber: 'G456' };
  /** The test stays are for 2 guests: both passports are required. */
  const checkIn = (body: object = {}) =>
    request(t.server()).post(`${guest}/digital-checkin`)
      .send({ guestConfirmedDetails: true, partyGuests: [LEAD, SECOND], ...body });
  const idPhoto = (name: string) => `/private/stays/${stayId}/concierge/identity-document/${name}`;

  beforeEach(async () => {
    clock = new FixedClock(TRIP_NOW);
    t = await createTestApp(undefined, { clock });
    await ensureResortTimeZone(t);
    const v = await request(t.server()).post(`${ADMIN}/villas`).set(await admin()).send({
      name: 'Ka’an 1', category: 'KAAN', capacity: 8, operationalStatus: 'AVAILABLE',
      housekeepingStatus: 'CLEAN', maintenanceStatus: 'OK',
    });
    villaId = v.body.data.id;
    const s = await request(t.server()).post(`${ADMIN}/stays`).set(await admin()).send({
      guestName: 'Ana Check', villaId, checkIn: '2026-11-21', checkOut: '2026-11-24', adultsCount: 2,
    });
    stayId = s.body.data.stay.stayId;
    guest = `/api/v1/stays/${s.body.data.stay.guestTokenUuid}`;
  });

  afterEach(async () => t.close());

  it('test_settings_haveCheckInDefaults_andAreEditable', async () => {
    const current = (await request(t.server()).get(`${ADMIN}/settings`).set(await admin())).body.data;
    expect(current).toMatchObject({
      checkInDaysBeforeArrival: 2, allowGuestIdUpload: false, requireReleaseWaiver: false,
      releaseWaiverText: { en: '', es: '' }, autoCheckInRequiresCleanVilla: true, allowSelfCheckOut: false,
    });
    const updated = await settings({
      checkInDaysBeforeArrival: 3, allowGuestIdUpload: true, requireReleaseWaiver: true,
      releaseWaiverText: { en: 'I release…', es: 'Libero…' }, allowSelfCheckOut: true,
    });
    expect(updated).toMatchObject({ checkInDaysBeforeArrival: 3, releaseWaiverText: { es: 'Libero…' } });
    expect((await request(t.server()).patch(`${ADMIN}/settings`).set(await admin())
      .send({ checkInDaysBeforeArrival: 31 })).status).toBe(400);
  });

  it('test_beforeArrivalDay_completesAndAwaitsArrival_andAlertsTheHost', async () => {
    const res = await checkIn();
    expect(res.status).toBe(201);
    expect(res.body.data.status).toBe('PRE_ARRIVAL');
    expect(res.body.data.digitalCheckIn).toMatchObject({ status: 'COMPLETED', outcome: 'AWAITING_ARRIVAL' });
    expect(storedAlerts(t.fake, 'CHECKIN')).toHaveLength(1);
    expect((await checkIn()).status).toBe(422);
  });

  it('test_anyTimeBeforeArrival_theOldDayWindowNoLongerBlocks', async () => {
    await settings({ checkInDaysBeforeArrival: 0 });
    expect((await checkIn()).status).toBe(201);
  });

  it('test_withoutEveryGuestsPassport_is422_andStoresNothing', async () => {
    expect((await checkIn({ partyGuests: [] })).status).toBe(422);
    expect((await checkIn({ partyGuests: [LEAD] })).status).toBe(422);
    expect((await checkIn({ partyGuests: [LEAD, { ...SECOND, passportNumber: '' }] })).status).toBe(422);
    expect((await checkIn({ partyGuests: [LEAD, SECOND, LEAD] })).status).toBe(422);
    expect(storedAlerts(t.fake, 'CHECKIN')).toHaveLength(0);
  });

  it('test_party_staffSeeEveryone_theGuestOnlyTheCount', async () => {
    const res = await checkIn();
    expect(res.status).toBe(201);
    expect(res.body.data.digitalCheckIn).toEqual({
      status: 'COMPLETED', completedAt: expect.any(String), outcome: 'AWAITING_ARRIVAL',
      guestConfirmedDetails: true, idDocumentUploaded: false, partyGuestsCount: 2,
    });
    expect(JSON.stringify(res.body.data)).not.toContain('G123');
    const detail = (await request(t.server()).get(`${ADMIN}/stays/${stayId}`).set(await admin())).body.data;
    expect(detail.digitalCheckIn.partyGuests).toEqual([
      { ...LEAD, hasPassportPhoto: false },
      { ...SECOND, hasPassportPhoto: false },
    ]);
  });

  it('test_arrivalDay_cleanAvailableVilla_checksTheStayIn', async () => {
    clock.current = ARRIVAL_DAY;
    const res = await checkIn();
    expect(res.body.data).toMatchObject({ status: 'ACTIVE_STAY', digitalCheckIn: { outcome: 'CHECKED_IN' } });
  });

  it('test_arrivalDay_dirtyVilla_isVillaPreparing_forTheHost', async () => {
    await villa({ housekeepingStatus: 'DIRTY' });
    clock.current = ARRIVAL_DAY;
    const res = await checkIn();
    expect(res.body.data).toMatchObject({ status: 'PRE_ARRIVAL', digitalCheckIn: { outcome: 'VILLA_PREPARING' } });
    const detail = (await request(t.server()).get(`${ADMIN}/stays/${stayId}`).set(await admin())).body.data;
    expect(detail).toMatchObject({
      digitalCheckIn: { status: 'COMPLETED', outcome: 'VILLA_PREPARING', idDocumentUploaded: false },
      villaHousekeepingStatus: 'DIRTY',
      releaseWaiver: { signed: false },
      selfCheckOutRequestedAt: null,
    });
  });

  describe('edge cases', () => {
    const sign = (fullName: string) => request(t.server()).post(`${guest}/release-waiver`).send({ fullName });

    it('test_checkIn_withoutConfirmingTheDetails_is422_andStoresNothing', async () => {
      const res = await checkIn({ guestConfirmedDetails: false });
      expect(res.status).toBe(422);
      const stay = (await request(t.server()).get(`${ADMIN}/stays/${stayId}`).set(await admin())).body.data;
      expect(stay.digitalCheckIn?.status ?? 'NOT_STARTED').not.toBe('COMPLETED');
      expect(storedAlerts(t.fake, 'CHECKIN')).toHaveLength(0);
    });

    it('test_identityPath_escapingTheStayFolder_is422', async () => {
      await settings({ allowGuestIdUpload: true });
      const escape = `/private/stays/${stayId}/concierge/identity-document/../../../other/concierge/identity-document/p.jpg`;
      expect((await checkIn({ partyGuests: [{ ...LEAD, passportPhotoPath: escape }] })).status).toBe(422);
      expect((await checkIn({ partyGuests: [{ ...LEAD, passportPhotoPath: idPhoto('') }] })).status).toBe(422);
    });

    it('test_waiver_secondSignature_is422_andKeepsTheFirstSignature', async () => {
      await settings({ requireReleaseWaiver: true, releaseWaiverText: { en: 'Waiver', es: 'Exención' } });
      expect((await sign('Ana Check')).status).toBe(201);

      const again = await sign('Someone Else');

      expect(again.status).toBe(422);
      const stay = (await request(t.server()).get(`${ADMIN}/stays/${stayId}`).set(await admin())).body.data;
      expect(stay.releaseWaiver).toMatchObject({ signed: true, signedByName: 'Ana Check' });
      expect(storedAlerts(t.fake, 'CHECKIN')).toHaveLength(1);
    });

    it('test_waiver_blankName_is422', async () => {
      await settings({ requireReleaseWaiver: true, releaseWaiverText: { en: 'Waiver', es: 'Exención' } });
      expect((await sign('   ')).status).toBe(422);
    });

    it('test_checkIn_onArrivalDay_whenAnotherGuestIsStillInTheVilla_waitsForTheVilla', async () => {
      const other = await request(t.server()).post(`${ADMIN}/stays`).set(await admin()).send({
        guestName: 'Late Leaver', villaId, checkIn: '2026-11-20', checkOut: '2026-11-21', adultsCount: 2,
      });
      await request(t.server()).patch(`${ADMIN}/stays/${other.body.data.stay.stayId}`).set(await admin())
        .send({ action: 'CHECK_IN' });
      clock.current = ARRIVAL_DAY;

      const res = await checkIn();

      expect(res.status).toBe(201);
      expect(res.body.data.status).toBe('PRE_ARRIVAL');
      expect(res.body.data.digitalCheckIn.outcome).toBe('VILLA_PREPARING');
    });
  });

  describe('identity document', () => {
    const uploadUrl = () => request(t.server()).post(`${guest}/digital-checkin/upload-url`)
      .send({ fileName: 'passport.jpg', contentType: 'image/jpeg', fileSizeBytes: 1000 });

    it('test_disabled_is422', async () => {
      expect((await uploadUrl()).status).toBe(422);
      expect((await checkIn({ partyGuests: [{ ...LEAD, passportPhotoPath: idPhoto('p.jpg') }] })).status).toBe(422);
    });

    it('test_enabled_storesOwnUpload_andOnlyHostAdminPreviewsIt', async () => {
      await settings({ allowGuestIdUpload: true });
      const signed = (await uploadUrl()).body.data;
      expect(signed.storagePath).toMatch(new RegExp(`^/private/stays/${stayId}/concierge/identity-document/`));
      const foreign = '/private/stays/other/concierge/identity-document/p.jpg';
      const kid = { ...SECOND, passportPhotoPath: idPhoto('leo.jpg') };
      expect((await checkIn({ partyGuests: [{ ...LEAD, passportPhotoPath: foreign }, kid] })).status).toBe(422);
      expect((await checkIn()).status).toBe(422); // the resort asks for every guest's passport photo
      expect((await checkIn({ partyGuests: [{ ...LEAD, passportPhotoPath: signed.storagePath }, SECOND] })).status)
        .toBe(422);
      const res = await checkIn({ partyGuests: [{ ...LEAD, passportPhotoPath: signed.storagePath }, kid] });
      expect(res.body.data.digitalCheckIn).toMatchObject({ idDocumentUploaded: true });
      expect(JSON.stringify(res.body.data)).not.toContain('identity-document');

      const preview = await request(t.server()).get(`${ADMIN}/stays/${stayId}/id-document`).set(await admin());
      expect(preview.status).toBe(200);
      expect(preview.body.data.url).toContain(signed.storagePath.split('/').pop());
      const second = await request(t.server()).get(`${ADMIN}/stays/${stayId}/id-document?guest=1`).set(await admin());
      expect(second.body.data.url).toContain('leo.jpg');
      expect((await request(t.server()).get(`${ADMIN}/stays/${stayId}/id-document?guest=2`).set(await admin())).status)
        .toBe(404);
      const host = await request(t.server()).get(`${ADMIN}/stays/${stayId}/id-document`)
        .set(await t.staffHeaders('CONCIERGE_STAFF'));
      expect(host.status).toBe(403);
    });
  });

  it('test_requiredWaiver_isSignedBeforeCheckIn_andAlerts', async () => {
    await settings({ requireReleaseWaiver: true, releaseWaiverText: { en: 'Waiver', es: 'Exención' } });
    expect((await checkIn()).status).toBe(422);
    const signed = await request(t.server()).post(`${guest}/release-waiver`).send({ fullName: 'Ana Check' });
    expect(signed.status).toBe(201);
    expect(signed.body.data.releaseWaiver).toMatchObject({ signed: true, signedByName: 'Ana Check' });
    expect((await checkIn()).status).toBe(201);
    expect(storedAlerts(t.fake, 'CHECKIN').map((a) => a.title)).toEqual(
      expect.arrayContaining([expect.stringContaining('waiver'), expect.stringContaining('check-in')]),
    );
  });

  it('test_guestView_publishesThePetPolicy_onlyWhenSet', async () => {
    expect((await request(t.server()).get(guest)).body.data.petPolicy).toBeNull();
    await settings({
      stayPolicies: {
        quietHoursStart: '23:00', quietHoursEnd: '07:00', maxPets: 2, petsMaxCombinedLbs: 20, smokingAllowed: false,
        eventsOnRequest: true, securityDepositUsdPerNight: 300, securityDepositMaxNights: 4, serviceFeePercent: 5,
        vatPercent: 16, lodgingTaxPercent: 3, sanitationFeeUsdPerPerson: 4,
      },
    });
    const view = (await request(t.server()).get(guest)).body.data;
    expect(view.petPolicy).toEqual({ maxPets: 2, maxCombinedLbs: 20 });
    expect(view.stayPolicies).toBeUndefined();
  });

  it('test_guestView_publishesTheCheckInOptions_withoutPrivatePaths', async () => {
    await settings({ requireReleaseWaiver: true, releaseWaiverText: { en: 'Waiver', es: 'Exención' } });
    const view = (await request(t.server()).get(guest)).body.data;
    expect(view.checkInOptions).toEqual({
      allowGuestIdUpload: false, requireReleaseWaiver: true,
      releaseWaiverText: { en: 'Waiver', es: 'Exención' }, allowSelfCheckOut: false,
    });
    expect(view.digitalCheckIn).toEqual({ status: 'NOT_STARTED', idDocumentUploaded: false, partyGuestsCount: 0 });
    expect(view.releaseWaiver).toEqual({ signed: false });
  });

  it('test_expressCheckOut_onDepartureDay_notifiesTheHost_withoutCheckingOut', async () => {
    clock.current = ARRIVAL_DAY;
    await checkIn();
    expect((await request(t.server()).post(`${guest}/express-checkout`)).status).toBe(422);
    await settings({ allowSelfCheckOut: true });
    expect((await request(t.server()).post(`${guest}/express-checkout`)).status).toBe(422);

    clock.current = DEPARTURE_DAY;
    const res = await request(t.server()).post(`${guest}/express-checkout`);
    expect(res.status).toBe(201);
    expect(res.body.data).toMatchObject({ status: 'ACTIVE_STAY', selfCheckOutRequestedAt: DEPARTURE_DAY.toISOString() });
    expect(storedAlerts(t.fake, 'CHECKOUT')).toHaveLength(1);
    const folio = await request(t.server()).get(`${ADMIN}/stays/${stayId}/folio`).set(await admin());
    expect(folio.status).toBe(200);
  });
});
