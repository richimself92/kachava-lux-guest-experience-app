import request from 'supertest';
import { FakeFirestore } from '../support/fake-firestore';
import { createTestApp, createVillaAndStay, TestApp } from '../support/test-app';
import { FixedClock, patchSettings } from '../support/trip-setup';

const ADMIN = '/api/v1/admin';
const t2 = (en: string, es = en) => ({ en, es });
const DAY = '2026-12-02';

/** In-villa breakfast: one dish per guest (several dishes per booking) and two villas per time slot. */
describe('Breakfast: dishes per guest and villas per time slot', () => {
  let t: TestApp;
  let admin: Record<string, string>;
  let serviceId: string;
  let chilaquiles: string;
  let benedict: string;
  const villas: string[] = [];

  beforeEach(async () => {
    t = await createTestApp(new FakeFirestore(), { clock: new FixedClock() });
    admin = await t.adminHeaders();
    villas.length = 0;
    for (const name of ['Villa 101', 'Villa 102', 'Villa 103']) {
      villas.push((await createVillaAndStay(t, { villaName: name, guestName: `Guest ${name}` })).guestTokenUuid);
    }
    const breakfast = await request(t.server()).post(`${ADMIN}/services`).set(admin).send({
      kind: 'BREAKFAST', section: 'DINING', usageType: 'BOOKING', name: t2('In-villa breakfast'),
      shortDescription: t2('Served in your dining room'), cover: { storagePath: 'catalog/services/cover.jpg' }, status: 'ACTIVE',
      pricing: { mode: 'FIXED', chargeToFolio: true },
      availability: { timeSlots: [{ start: '08:00', end: '09:00' }, { start: '09:00', end: '10:00' }], maxBookingsPerSlot: 2 },
    });
    expect(breakfast.status).toBe(201);
    serviceId = breakfast.body.data.id;
    const dish = async (name: string, priceUSD: number) => (await request(t.server())
      .post(`${ADMIN}/services/${serviceId}/items`).set(admin).send({ name: t2(name), priceUSD, status: 'ACTIVE' })).body.data.id;
    chilaquiles = await dish('Kachava Chilaquiles', 24);
    benedict = await dish('Yucatán Benedict', 28);
  });

  afterEach(() => t.close());

  const book = (villa: number, body: Record<string, unknown> = {}) =>
    request(t.server()).post(`/api/v1/stays/${villas[villa]}/bookings`).send({
      serviceId, scheduledDate: DAY, scheduledTimeSlot: '08:00', items: [{ itemId: chilaquiles, quantity: 1 }], ...body,
    });

  it('test_admin_keepsTheVillasPerTimeSlot', async () => {
    const res = await request(t.server()).get(`${ADMIN}/services/${serviceId}`).set(admin);

    expect(res.body.data.availability.maxBookingsPerSlot).toBe(2);
  });

  it('test_oneBooking_carriesADishPerGuest_upToTheGuestsOnTheReservation', async () => {
    const res = await book(0, { items: [{ itemId: chilaquiles, quantity: 1 }, { itemId: benedict, quantity: 1 }] });

    expect(res.status).toBe(201);
    expect(res.body.data.snapshot.lines.map((l: { itemId: string; quantity: number }) => [l.itemId, l.quantity]))
      .toEqual([[chilaquiles, 1], [benedict, 1]]);
    expect(res.body.data.snapshot.totalUSD).toBe(52);
  });

  it('test_moreDishesThanGuests_is422', async () => {
    const res = await book(0, { items: [{ itemId: chilaquiles, quantity: 2 }, { itemId: benedict, quantity: 1 }] });

    expect(res.status).toBe(422);
    expect(JSON.stringify(res.body)).toContain('one dish per guest');
  });

  it('test_breakfastOnTheArrivalDay_beforeCheckIn_is422_andTheNextMorningWorks', async () => {
    await patchSettings(t, { timeZone: 'America/Cancun', checkInTime: '15:00', checkOutTime: '11:00' });

    const early = await book(0, { scheduledDate: '2026-12-01' });
    const nextMorning = await book(0, { scheduledDate: '2026-12-02' });

    expect(early.status).toBe(422);
    expect(JSON.stringify(early.body)).toContain('Your stay starts at 15:00 on 2026-12-01');
    expect(nextMorning.status).toBe(201);
  });

  it('test_autoConfirm_confirmsTheBookingAtOnce_inTheGuestViewAndTheInbox', async () => {
    const patch = await request(t.server()).patch(`${ADMIN}/services/${serviceId}`).set(admin)
      .send({ availability: { autoConfirm: true } });
    expect(patch.status).toBe(200);
    expect(patch.body.data.availability.autoConfirm).toBe(true);

    const res = await book(0);
    const inbox = await request(t.server()).get(`${ADMIN}/requests?usageType=BOOKING`).set(admin);

    expect(res.status).toBe(201);
    expect(res.body.data.status).toBe('CONFIRMED');
    expect(inbox.body.data[0].status).toBe('CONFIRMED');
  });

  it('test_withoutAutoConfirm_theBookingWaitsForStaff', async () => {
    const res = await book(0);

    expect(res.body.data.status).toBe('REQUESTED');
  });

  it('test_aThirdVilla_inAFullTimeSlot_is422_andAnotherTimeStillWorks', async () => {
    expect((await book(0)).status).toBe(201);
    expect((await book(1)).status).toBe(201);

    const third = await book(2);
    const later = await book(2, { scheduledTimeSlot: '09:00' });

    expect(third.status).toBe(422);
    expect(JSON.stringify(third.body)).toContain('fully booked');
    expect(later.status).toBe(201);
  });

  it('test_aCancelledBooking_freesItsTimeSlot', async () => {
    const first = await book(0);
    await book(1);
    await request(t.server()).post(`/api/v1/stays/${villas[0]}/bookings/${first.body.data.bookingId}/cancel`).send({});

    expect((await book(2)).status).toBe(201);
  });

  it('test_guest_seesTheFullTimeSlots_ofOtherVillas', async () => {
    await book(0);
    await book(1);
    const fullFor = async (villa: number) => (await request(t.server())
      .get(`/api/v1/stays/${villas[villa]}/services/${serviceId}/full-slots?date=${DAY}`)).body.data;

    expect(await fullFor(2)).toEqual({ date: DAY, fullSlots: ['08:00'] });
    expect(await fullFor(0)).toEqual({ date: DAY, fullSlots: [] });
  });
});
