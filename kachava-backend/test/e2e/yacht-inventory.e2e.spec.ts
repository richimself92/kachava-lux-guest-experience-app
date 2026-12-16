import request from 'supertest';
import { FakeFirestore } from '../support/fake-firestore';
import { createTestApp, createVillaAndStay, TestApp } from '../support/test-app';
import { FixedClock } from '../support/trip-setup';

const ADMIN = '/api/v1/admin';
const t2 = (en: string, es = en) => ({ en, es });
const DAY = '2026-12-02';

/** One yacht for every villa: first come, first served, and only during the guest's own stay. */
describe('Yacht inventory: one boat shared by all villas', () => {
  let t: TestApp;
  let serviceId: string;
  const villas: string[] = [];

  beforeEach(async () => {
    t = await createTestApp(new FakeFirestore(), { clock: new FixedClock() });
    const admin = await t.adminHeaders();
    villas.length = 0;
    for (const name of ['Villa 101', 'Villa 102']) {
      villas.push((await createVillaAndStay(t, { villaName: name, guestName: `Guest ${name}` })).guestTokenUuid);
    }
    const yacht = await request(t.server()).post(`${ADMIN}/services`).set(admin).send({
      kind: 'EXPERIENCE', section: 'EXPERIENCES', usageType: 'BOOKING', name: t2('Private Yacht'),
      shortDescription: t2('Four hours aboard'), cover: { storagePath: 'catalog/services/cover.jpg' }, status: 'ACTIVE',
      pricing: { mode: 'ON_REQUEST', chargeToFolio: true },
      availability: {
        timeSlots: [{ start: '09:00', end: '13:00' }, { start: '11:00', end: '15:00' }, { start: '14:00', end: '18:00' }],
        durationMinutes: 240, maxBookingsPerSlot: 1,
      },
    });
    expect(yacht.status).toBe(201);
    serviceId = yacht.body.data.id;
  });

  afterEach(() => t.close());

  const book = (villa: number, body: Record<string, unknown> = {}) =>
    request(t.server()).post(`/api/v1/stays/${villas[villa]}/bookings`).send({
      serviceId, scheduledDate: DAY, scheduledTimeSlot: '09:00', partySize: 2, ...body,
    });

  const fullFor = async (villa: number) => (await request(t.server())
    .get(`/api/v1/stays/${villas[villa]}/services/${serviceId}/full-slots?date=${DAY}`)).body.data.fullSlots;

  it('test_aMorningBooking_blocksTheSameAndOverlappingTimes_forOtherVillas', async () => {
    expect((await book(0)).status).toBe(201);

    const same = await book(1);
    const overlapping = await book(1, { scheduledTimeSlot: '11:00' });
    const afternoon = await book(1, { scheduledTimeSlot: '14:00' });

    expect(same.status).toBe(422);
    expect(overlapping.status).toBe(422);
    expect(JSON.stringify(overlapping.body)).toContain('fully booked');
    expect(afternoon.status).toBe(201);
  });

  it('test_otherGuests_seeTheTakenAndOverlappingTimes_asFull', async () => {
    await book(0);

    expect(await fullFor(1)).toEqual(['09:00', '11:00']);
    expect(await fullFor(0)).toEqual([]);
  });

  it('test_aCancelledYacht_isOpenAgain', async () => {
    const first = await book(0);
    await request(t.server()).post(`/api/v1/stays/${villas[0]}/bookings/${first.body.data.bookingId}/cancel`).send({});

    expect((await book(1, { scheduledTimeSlot: '11:00' })).status).toBe(201);
  });

  it('test_changingABooking_intoATakenTime_is422', async () => {
    await book(0);
    const mine = await book(1, { scheduledTimeSlot: '14:00' });

    const res = await request(t.server())
      .patch(`/api/v1/stays/${villas[1]}/bookings/${mine.body.data.bookingId}`).send({ scheduledTimeSlot: '11:00' });

    expect(res.status).toBe(422);
    expect(JSON.stringify(res.body)).toContain('fully booked');
  });

  it('test_aGuest_booksOnlyFromArrivalToDepartureDay', async () => {
    const before = await book(0, { scheduledDate: '2026-11-30' });
    const after = await book(0, { scheduledDate: '2026-12-05' });
    const departureDay = await book(0, { scheduledDate: '2026-12-04' });

    expect(before.status).toBe(422);
    expect(JSON.stringify(before.body)).toContain('during your stay');
    expect(after.status).toBe(422);
    expect(departureDay.status).toBe(201);
  });

  it('test_changingABooking_outsideTheStay_is422', async () => {
    const mine = await book(0);

    const res = await request(t.server())
      .patch(`/api/v1/stays/${villas[0]}/bookings/${mine.body.data.bookingId}`).send({ scheduledDate: '2026-12-09' });

    expect(res.status).toBe(422);
    expect(JSON.stringify(res.body)).toContain('during your stay');
  });
});
