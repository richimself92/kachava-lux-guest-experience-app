import request from 'supertest';
import { FakeFirestore } from '../support/fake-firestore';
import { createTestApp, createVillaAndStay, TestApp } from '../support/test-app';
import { FixedClock } from '../support/trip-setup';

const ADMIN = '/api/v1/admin';
const t2 = (en: string, es = en) => ({ en, es });

const GOLF_QUESTIONS = [
  { id: 'handicap', label: t2('Handicap'), type: 'TEXT', options: [], perGuest: true, required: false, showIf: null },
  { id: 'club_rental', label: t2('Club rental'), type: 'YES_NO', options: [], perGuest: true, required: true, showIf: null },
  {
    id: 'hand', label: t2('Hand'), type: 'CHOICE', perGuest: true, required: true,
    options: [{ id: 'right', label: t2('Right-handed') }, { id: 'left', label: t2('Left-handed') }],
    showIf: { questionId: 'club_rental', equals: 'true' },
  },
];

/** Extra booking questions (golf, pillows) and option time windows, end to end. */
describe('Service questions and option time windows', () => {
  let t: TestApp;
  let admin: Record<string, string>;
  let stayPath: string;
  let golfId: string;
  let afternoonId: string;

  beforeEach(async () => {
    t = await createTestApp(new FakeFirestore(), { clock: new FixedClock() });
    admin = await t.adminHeaders();
    await request(t.server()).patch(`${ADMIN}/settings`).set(admin).send({ timeZone: 'America/Cancun' });
    stayPath = `/api/v1/stays/${(await createVillaAndStay(t, { villaName: 'Villa Sol', guestName: 'Ana Ruiz' })).guestTokenUuid}`;
    const golf = await request(t.server()).post(`${ADMIN}/services`).set(admin).send({
      kind: 'EXPERIENCE', section: 'EXPERIENCES', usageType: 'BOOKING', name: t2('Golf'),
      shortDescription: t2('Short'), cover: { storagePath: 'catalog/services/cover.jpg' }, status: 'ACTIVE',
      pricing: { mode: 'PER_PERSON', chargeToFolio: true },
      availability: { timeSlots: [{ start: '14:00', end: '14:20' }, { start: '16:20', end: '16:40' }] },
      questions: GOLF_QUESTIONS,
    });
    expect(golf.status).toBe(201);
    golfId = golf.body.data.id;
    const item = await request(t.server()).post(`${ADMIN}/services/${golfId}/items`).set(admin).send({
      name: t2('18 holes · Afternoon'), priceUSD: 209, status: 'ACTIVE', timeWindow: { start: '14:00', end: '16:00' },
    });
    expect(item.status).toBe(201);
    afternoonId = item.body.data.id;
  });

  afterEach(() => t.close());

  const book = (body: Record<string, unknown>) => request(t.server()).post(`${stayPath}/bookings`).send({
    serviceId: golfId, itemId: afternoonId, scheduledDate: '2026-12-02', scheduledTimeSlot: '14:00', partySize: 2, ...body,
  });

  it('test_admin_rejectsAQuestionDependingOnAnUnknownQuestion', async () => {
    const res = await request(t.server()).patch(`${ADMIN}/services/${golfId}`).set(admin).send({
      questions: [{ ...GOLF_QUESTIONS[2], showIf: { questionId: 'nope', equals: 'true' } }],
    });

    expect(res.status).toBe(422);
    expect(JSON.stringify(res.body)).toContain('unknown or later question');
  });

  it('test_guestCatalog_carriesTheQuestionsAndTheOptionWindow', async () => {
    const res = await request(t.server()).get('/api/v1/catalog/services');
    const golf = res.body.data.find((s: { id: string }) => s.id === golfId);

    expect(golf.questions.map((q: { id: string }) => q.id)).toEqual(['handicap', 'club_rental', 'hand']);
    expect(golf.items[0].timeWindow).toEqual({ start: '14:00', end: '16:00' });
  });

  it('test_booking_withoutEachPlayersAnswers_is422', async () => {
    const res = await book({ metadata: { guestAnswers: [{ club_rental: true }] } });

    expect(res.status).toBe(422);
    expect(JSON.stringify(res.body)).toContain('answers are needed for each of the 2 guests');
  });

  it('test_booking_outsideTheOptionWindow_is422', async () => {
    const res = await book({
      scheduledTimeSlot: '16:20', metadata: { guestAnswers: [{ club_rental: false }, { club_rental: false }] },
    });

    expect(res.status).toBe(422);
    expect(res.body.message).toContain('only available from 14:00 to 16:00');
  });

  it('test_completeAnswers_book_andStaffReadThemInTheQueue', async () => {
    const res = await book({
      metadata: {
        notes: 'Birthday round',
        guestAnswers: [{ handicap: '12', club_rental: false }, { club_rental: true, hand: 'left' }],
      },
    });
    expect(res.status).toBe(201);

    const queue = await request(t.server()).get(`${ADMIN}/requests?section=EXPERIENCES`).set(admin);
    const row = queue.body.data.find((r: { notes: string }) => r.notes.includes('Birthday'));

    expect(row.notes).toBe(
      'Birthday round\nGuest 1: Handicap 12 · Club rental No\nGuest 2: Club rental Yes · Hand Left-handed',
    );
  });

  describe('orders (Villa Pre-Stocking: no prices, substitution preference, special requests)', () => {
    let stockingId: string;
    let chipsId: string;
    const SUBSTITUTION = {
      id: 'substitution', label: t2('Substitution preference', 'Preferencia de sustitución'), type: 'CHOICE',
      perGuest: false, required: true, showIf: null,
      options: [
        { id: 'exact', label: t2('Exact products only', 'Solo productos exactos'), help: t2('Omit the item if it is unavailable.', 'Omitir el artículo si no está disponible.') },
        { id: 'similar', label: t2('Similar alternatives accepted', 'Acepto alternativas similares') },
        { id: 'contact', label: t2('Contact me first', 'Contáctame primero') },
      ],
    };
    const SPECIAL = {
      id: 'special_requests', label: t2('Special requests', 'Solicitudes especiales'), type: 'TEXT', perGuest: false,
      required: false, showIf: null, options: [], help: t2('Brand, pack size and quantity.', 'Marca, presentación y cantidad.'),
    };

    beforeEach(async () => {
      const svc = await request(t.server()).post(`${ADMIN}/services`).set(admin).send({
        kind: 'VILLA_STOCKING', section: 'IN_VILLA', usageType: 'ORDER', name: t2('Villa Pre-Stocking'),
        shortDescription: t2('Short'), cover: { storagePath: 'catalog/services/cover.jpg' }, status: 'ACTIVE',
        pricing: { mode: 'ON_REQUEST', chargeToFolio: false, note: t2('No payment is charged now.', 'No se realiza ningún cargo.') },
        stocking: { maxPerItem: null, orderDeadlineHoursBeforeCheckIn: null, askSubstitutions: false },
        questions: [SUBSTITUTION, SPECIAL],
      });
      expect(svc.status).toBe(201);
      stockingId = svc.body.data.id;
      const item = await request(t.server()).post(`${ADMIN}/services/${stockingId}/items`).set(admin)
        .send({ name: t2('Potato crisps', 'Papas fritas'), priceUSD: null, status: 'ACTIVE', category: 'Snacks | Botanas' });
      expect(item.status).toBe(201);
      chipsId = item.body.data.id;
    });

    const order = (body: Record<string, unknown>) =>
      request(t.server()).put(`${stayPath}/orders/${stockingId}`).send({ items: [{ itemId: chipsId, quantity: 2 }], ...body });

    it('test_theRequiredSubstitutionPreference_is422WhenMissing', async () => {
      const res = await order({});

      expect(res.status).toBe(422);
      expect(res.body.message).toContain('"substitution" is required');
    });

    it('test_anOrderWithoutPrices_isAccepted_andStaffReadTheAnswers', async () => {
      const res = await order({ answers: { substitution: 'contact', special_requests: 'Oat milk, Silk, 2 cartons' } });
      expect(res.status).toBe(200);

      const queue = await request(t.server()).get(`${ADMIN}/requests?section=IN_VILLA`).set(admin);
      const row = queue.body.data.find((r: { serviceId: string }) => r.serviceId === stockingId);
      expect(row.quantity).toBe(2);
      expect(row.notes).toBe('Substitution preference Contact me first · Special requests Oat milk, Silk, 2 cartons');
    });

    it('test_theGuestCatalog_carriesTheQuestionAndOptionHelp', async () => {
      const res = await request(t.server()).get('/api/v1/catalog/services');
      const stocking = res.body.data.find((s: { id: string }) => s.id === stockingId);

      expect(stocking.questions[0].options[0].help.es).toBe('Omitir el artículo si no está disponible.');
      expect(stocking.questions[1].help.en).toBe('Brand, pack size and quantity.');
    });
  });
});
