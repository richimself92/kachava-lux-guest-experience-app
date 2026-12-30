import request from 'supertest';
import { SERVICE_REQUESTS_COLLECTION } from '../../src/infrastructure/repositories/firestore-service-request.repository';
import { FakeFirestore } from '../support/fake-firestore';
import { createTestApp, createVillaAndStay, TestApp } from '../support/test-app';
import { FixedClock } from '../support/trip-setup';

const ADMIN = '/api/v1/admin';

/** Section request queues (`/admin/requests`) and the staff roster (`/admin/staff`). */
describe('Request queue and staff roster', () => {
  let t: TestApp;
  let admin: Record<string, string>;

  beforeEach(async () => {
    // Pinned before the hardcoded 2026-12 stay dates (check-ins may not be in the past).
    t = await createTestApp(new FakeFirestore(), { clock: new FixedClock() });
    admin = await t.adminHeaders();
  });

  afterEach(() => t.close());

  describe('request queue', () => {
    let stayPath: string;
    let cenoteId: string;
    let bar: { serviceId: string; itemId: string };

    async function activeService(body: Record<string, unknown>): Promise<string> {
      const res = await request(t.server()).post(`${ADMIN}/services`).set(admin).send({
        shortDescription: { en: 'Short', es: 'Corta' },
        cover: { storagePath: 'catalog/services/cover.jpg' },
        status: 'ACTIVE',
        ...body,
      });
      expect(res.status).toBe(201);
      return res.body.data.id;
    }

    const list = (qs: string) => request(t.server()).get(`${ADMIN}/requests?${qs}`).set(admin);
    const move = (id: string, body: Record<string, unknown>) =>
      request(t.server()).post(`${ADMIN}/requests/${id}/transition`).set(admin).send(body);
    const book = (date: string) => request(t.server()).post(`${stayPath}/bookings`)
      .send({ serviceId: cenoteId, scheduledDate: date, scheduledTimeSlot: '10:00', partySize: 3 });

    beforeEach(async () => {
      await request(t.server()).patch(`${ADMIN}/settings`).set(admin).send({ timeZone: 'America/Cancun' });
      const created = await createVillaAndStay(t, { villaName: 'Villa Sol', guestName: 'Ana Ruiz' });
      stayPath = `/api/v1/stays/${created.guestTokenUuid}`;
      cenoteId = await activeService({
        kind: 'EXPERIENCE', section: 'EXPERIENCES', usageType: 'BOOKING', name: { en: 'Cenote swim', es: 'Nado en cenote' },
        pricing: { mode: 'PER_PERSON', amount: 50, chargeToFolio: true },
      });
      const barId = await activeService({
        kind: 'BAR', section: 'DINING', usageType: 'ORDER', name: { en: 'Lux bar', es: 'Bar Lux' },
        pricing: { mode: 'PER_UNIT', chargeToFolio: true },
      });
      const item = await request(t.server()).post(`${ADMIN}/services/${barId}/items`).set(admin)
        .send({ name: { en: 'Mojito', es: 'Mojito' }, priceUSD: 12, status: 'ACTIVE' });
      bar = { serviceId: barId, itemId: item.body.data.id };
    });

    it('test_list_returnsOnlyTheSectionsBookingsAndOrdersAsDataAndMeta', async () => {
      expect((await book('2026-12-02')).status).toBe(201);
      await request(t.server()).put(`${stayPath}/orders/${bar.serviceId}`).send({ items: [{ itemId: bar.itemId, quantity: 2 }] });

      const experiences = await list('section=EXPERIENCES');
      const dining = await list('section=DINING');

      expect(experiences.status).toBe(200);
      expect(experiences.body.meta).toMatchObject({ page: 1, total: 1 });
      expect(experiences.body.data[0]).toMatchObject({
        kind: 'BOOKING', guestName: 'Ana Ruiz', villaName: 'Villa Sol', at: '2026-12-02T10:00',
        quantity: 3, status: 'RECEIVED', serviceName: { en: 'Cenote swim', es: 'Nado en cenote' },
      });
      expect(experiences.body.data[0].id).toBe(experiences.body.data[0].requestId);
      // The inbox groups requests by reservation: each row names its stay's dates.
      expect(experiences.body.data[0].stayDates).toEqual({ checkIn: '2026-12-01', checkOut: '2026-12-04' });
      expect(dining.body.data).toHaveLength(1);
      expect(dining.body.data[0]).toMatchObject({ kind: 'ORDER', quantity: 2, status: 'RECEIVED', totalUSD: 24 });
      expect(dining.body.data[0].searchKeywords).toBeUndefined();
    });

    it('test_list_filtersByStatusDateAndSearchAndSortsByDate', async () => {
      const first = (await book('2026-12-02')).body.data.bookingId;
      await book('2026-12-03');
      await move(first, { action: 'CONFIRM' });

      const confirmed = await list('section=EXPERIENCES&status=CONFIRMED');
      const open = await list('section=EXPERIENCES&status=OPEN');
      const dayTwo = await list('section=EXPERIENCES&from=2026-12-03&to=2026-12-03');
      const byGuest = await list('section=EXPERIENCES&q=ruiz');
      const byService = await list('section=EXPERIENCES&q=cenote');
      const none = await list('section=EXPERIENCES&q=zzz');
      const desc = await list('section=EXPERIENCES&sort=at:desc');

      expect(confirmed.body.data.map((r: { id: string }) => r.id)).toEqual([first]);
      expect(open.body.meta.total).toBe(2);
      expect(dayTwo.body.data.map((r: { at: string }) => r.at)).toEqual(['2026-12-03T10:00']);
      expect(byGuest.body.meta.total).toBe(2);
      expect(byService.body.meta.total).toBe(2);
      expect(none.body.meta.total).toBe(0);
      expect(desc.body.data.map((r: { at: string }) => r.at)).toEqual(['2026-12-03T10:00', '2026-12-02T10:00']);
    });

    it('test_transition_movesTheBookingTheGuestSeesAndRefusesInvalidMoves', async () => {
      const id = (await book('2026-12-02')).body.data.bookingId;

      const confirmed = await move(id, { action: 'CONFIRM' });
      const noReason = await move(id, { action: 'CANCEL' });
      const cancelled = await move(id, { action: 'CANCEL', reason: 'Weather' });
      const afterCancel = await move(id, { action: 'CONFIRM' });

      expect(confirmed.status).toBe(200);
      expect(confirmed.body.data).toMatchObject({ id, status: 'CONFIRMED' });
      expect(noReason.status).toBe(422);
      expect(cancelled.body.data).toMatchObject({ status: 'CANCELLED', open: false, cancellationReason: 'Weather' });
      expect(afterCancel.status).toBe(422);
      const guest = (await request(t.server()).get(stayPath)).body.data;
      expect(guest.experienceBookings[0].status).toBe('CANCELLED');
    });

    it('test_orderTransition_setsTheGuestOrderStatus', async () => {
      await request(t.server()).put(`${stayPath}/orders/${bar.serviceId}`).send({ items: [{ itemId: bar.itemId, quantity: 1 }] });
      const [order] = (await list('section=DINING')).body.data;

      const started = await move(order.id, { action: 'START' });

      expect(started.body.data.status).toBe('PREPARING');
      const guest = (await request(t.server()).get(stayPath)).body.data;
      expect(guest.larderOrders[0].provisioningStatus).toBe('Preparing');
    });

    it('test_emptiedOrder_leavesTheQueue', async () => {
      const put = (quantity: number) => request(t.server()).put(`${stayPath}/orders/${bar.serviceId}`)
        .send({ items: [{ itemId: bar.itemId, quantity }] });
      await put(1);
      expect((await list('section=DINING')).body.meta.total).toBe(1);

      await put(0);

      expect((await list('section=DINING')).body.meta.total).toBe(0);
      expect(t.fake.store(SERVICE_REQUESTS_COLLECTION).size).toBe(0);
    });

    it('test_inbox_listsEverySectionWithTypeNotesAndQueueOrder', async () => {
      const booked = await request(t.server()).post(`${stayPath}/bookings`).send({
        serviceId: cenoteId, scheduledDate: '2026-12-02', scheduledTimeSlot: '10:00', partySize: 2,
        metadata: { notes: 'Vegetarian lunch' },
      });
      await move(booked.body.data.bookingId, { action: 'CONFIRM' });
      await request(t.server()).put(`${stayPath}/orders/${bar.serviceId}`).send({ items: [{ itemId: bar.itemId, quantity: 2 }] });

      const inbox = await list('sort=queue:asc');
      const orders = await list('usageType=ORDER');

      expect(inbox.status).toBe(200);
      expect(inbox.body.data.map((r: { usageType: string; status: string }) => `${r.usageType}:${r.status}`))
        .toEqual(['ORDER:RECEIVED', 'BOOKING:CONFIRMED']);
      expect(inbox.body.data[1]).toMatchObject({ section: 'EXPERIENCES', notes: 'Vegetarian lunch', rank: 1 });
      expect(inbox.body.data[0]).toMatchObject({ section: 'DINING', rank: 0, notes: '' });
      expect(orders.body.meta.total).toBe(1);
      expect((await list('usageType=SPA')).status).toBe(400);
    });

    describe('linked tasks', () => {
      const tasks = (path: string) => request(t.server()).get(`${ADMIN}/tasks${path}`).set(admin);
      const ensureTask = (id: string) => request(t.server()).post(`${ADMIN}/requests/${id}/task`).set(admin).send({});
      const moveTask = (id: string, body: Record<string, unknown>) =>
        request(t.server()).post(`${ADMIN}/tasks/${id}/transition`).set(admin).send(body);

      it('test_createTask_isPrefilledFromTheRequest_andIdempotent', async () => {
        const id = (await book('2026-12-02')).body.data.bookingId;

        const first = await ensureTask(id);
        const again = await ensureTask(id);

        expect(first.status).toBe(201);
        expect(first.body.data).toMatchObject({
          id: `task_booking_${id.replace(/[^A-Za-z0-9_-]/g, '_')}`,
          source: { type: 'BOOKING', refId: id }, villaName: 'Villa Sol', guestName: 'Ana Ruiz',
          category: 'EXPERIENCES', status: 'PENDING', dueAt: '2026-12-02T15:00:00.000Z',
        });
        expect(again.body.data.id).toBe(first.body.data.id);
        expect((await list('section=EXPERIENCES')).body.data[0].taskId).toBe(first.body.data.id);
      });

      it('test_completingTheTask_marksTheRequestDone_evenFromReceived', async () => {
        const id = (await book('2026-12-02')).body.data.bookingId;
        const taskId = (await ensureTask(id)).body.data.id;

        await moveTask(taskId, { to: 'ASSIGNED', ownerStaffId: 'staff-1', ownerName: 'Lucia' });
        const done = await moveTask(taskId, { to: 'COMPLETED', note: 'Guide booked' });

        expect(done.status).toBe(200);
        const [entry] = (await list('section=EXPERIENCES')).body.data;
        expect(entry.status).toBe('DONE');
        const guest = (await request(t.server()).get(stayPath)).body.data;
        expect(guest.experienceBookings[0].status).toBe('COMPLETED');
      });

      it('test_cancellingTheRequest_cancelsItsOpenTask_once', async () => {
        const id = (await book('2026-12-02')).body.data.bookingId;
        const taskId = (await ensureTask(id)).body.data.id;

        await move(id, { action: 'CANCEL', reason: 'Weather' });

        const task = (await tasks(`/${taskId}`)).body.data;
        expect(task).toMatchObject({ status: 'CANCELLED', cancellationReason: 'Weather' });
      });

      it('test_tasksOriginFilter_guestRequestOrInternal', async () => {
        const id = (await book('2026-12-02')).body.data.bookingId;
        await ensureTask(id);
        await request(t.server()).post(`${ADMIN}/tasks`).set(admin).send({ title: 'Fix lamp', category: 'MAINTENANCE' });

        const guest = await tasks('?origin=GUEST');
        const internal = await tasks('?origin=INTERNAL');

        expect(guest.body.data.map((x: { title: string }) => x.title)).toEqual(['Confirm: Cenote swim']);
        expect(internal.body.data.map((x: { title: string }) => x.title)).toEqual(['Fix lamp']);
        expect((await tasks('?origin=OTHER')).status).toBe(400);
      });
    });

    it('test_badInput_isRejected', async () => {
      expect((await list('section=SPA')).status).toBe(400);
      expect((await list('status=LATE')).status).toBe(400);
      expect((await list('from=2026-12-05&to=2026-12-01')).status).toBe(422);
      expect((await move('missing', { action: 'CONFIRM' })).status).toBe(404);
      expect((await move('missing', { action: 'JUMP' })).status).toBe(400);
      expect((await request(t.server()).get(`${ADMIN}/requests`)).status).toBe(401);
    });
  });

  describe('staff roster', () => {
    const create = (body: Record<string, unknown>, headers = admin) =>
      request(t.server()).post(`${ADMIN}/staff`).set(headers).send({
        fullName: 'Lucia Perez', rbacRole: 'CONCIERGE_STAFF', department: 'CONCIERGE', email: 'Lucia@Resort.test', ...body,
      });

    it('test_roster_startsEmptyAndCreatesActiveStaffWithLowerCaseEmail', async () => {
      expect((await request(t.server()).get(`${ADMIN}/staff`).set(admin)).body.meta.total).toBe(0);

      const res = await create({ phone: ' +52 998 000 ' });

      expect(res.status).toBe(201);
      expect(res.body.data).toMatchObject({
        fullName: 'Lucia Perez', shortName: 'Lucia', email: 'lucia@resort.test', phone: '+52 998 000',
        rbacRole: 'CONCIERGE_STAFF', department: 'CONCIERGE', isActive: true,
      });
      expect(res.body.data.id).toBe(res.body.data.staffId);
    });

    it('test_duplicateEmail_isAConflict_andBadRole_isRejected', async () => {
      await create({});

      expect((await create({ fullName: 'Other', email: 'lucia@resort.test' })).status).toBe(409);
      expect((await create({ rbacRole: 'OWNER', email: 'x@resort.test' })).status).toBe(400);
      expect((await create({ email: 'not-an-email' })).status).toBe(400);
    });

    it('test_edit_andDeactivate_keepTheMemberButHideItFromActivePickers', async () => {
      const id = (await create({})).body.data.id;
      await create({ fullName: 'Marco Diaz', email: 'marco@resort.test', department: 'CULINARY' });

      const edited = await request(t.server()).patch(`${ADMIN}/staff/${id}`).set(admin)
        .send({ fullName: 'Lucia Perez Gomez', department: 'WELLNESS' });
      await request(t.server()).patch(`${ADMIN}/staff/${id}`).set(admin).send({ isActive: false });

      expect(edited.body.data).toMatchObject({ fullName: 'Lucia Perez Gomez', department: 'WELLNESS' });
      const all = await request(t.server()).get(`${ADMIN}/staff`).set(admin);
      const active = await request(t.server()).get(`${ADMIN}/staff?isActive=true`).set(admin);
      const search = await request(t.server()).get(`${ADMIN}/staff?q=marco`).set(admin);
      expect(all.body.data.map((s: { fullName: string }) => s.fullName)).toEqual(['Lucia Perez Gomez', 'Marco Diaz']);
      expect(active.body.data.map((s: { fullName: string }) => s.fullName)).toEqual(['Marco Diaz']);
      expect(search.body.meta.total).toBe(1);
    });

    it('test_onlyHostAdminWritesTheRoster_andUnknownStaffIsNotFound', async () => {
      const concierge = await t.staffHeaders('CONCIERGE_STAFF');

      expect((await create({}, concierge)).status).toBe(403);
      expect((await request(t.server()).get(`${ADMIN}/staff`).set(concierge)).status).toBe(200);
      expect((await request(t.server()).patch(`${ADMIN}/staff/nobody`).set(admin).send({ phone: '1' })).status).toBe(404);
    });

    it('test_photo_savesAStaffUpload_andTheAssignedHostShowsItToTheGuest', async () => {
      const withPhoto = await create({ email: 'marco@resort.test', photoPath: 'catalog/staff/marco.jpg' });
      expect(withPhoto.body.data.photoUrl).toContain('catalog/staff/marco.jpg');
      const id = (await create({})).body.data.id;
      const patchStaff = (body: object) => request(t.server()).patch(`${ADMIN}/staff/${id}`).set(admin).send(body);

      const saved = await patchStaff({ photoPath: 'catalog/staff/lucia.jpg' });
      const outside = await patchStaff({ photoPath: 'private/stays/x.jpg' });

      expect(saved.body.data.photoPath).toBe('catalog/staff/lucia.jpg');
      expect(saved.body.data.photoUrl).toContain('catalog/staff/lucia.jpg');
      expect(outside.status).toBe(400);
      const created = await createVillaAndStay(t, { villaName: 'Villa Sol', guestName: 'Ana Ruiz' });
      await request(t.server()).patch(`${ADMIN}/stays/${created.stayId}`).set(admin)
        .send({ resortHostName: 'Lucia', resortHostStaffId: id });
      const guest = await request(t.server()).get(`/api/v1/stays/${created.guestTokenUuid}`);
      expect(guest.body.data.hostInfo.avatarUrl).toContain('catalog/staff/lucia.jpg');

      const cleared = await patchStaff({ photoPath: '' });
      expect(cleared.body.data).toMatchObject({ photoPath: '', photoUrl: null });
    });

    describe('delete', () => {
      const remove = (id: string, headers = admin) =>
        request(t.server()).delete(`${ADMIN}/staff/${id}`).set(headers);

      it('test_delete_removesTheMemberFromTheRoster', async () => {
        const id = (await create({})).body.data.id;

        const res = await remove(id);

        expect(res.status).toBe(200);
        expect(res.body.data).toEqual({ deleted: true, id });
        expect((await request(t.server()).get(`${ADMIN}/staff/${id}`).set(admin)).status).toBe(404);
        expect((await request(t.server()).get(`${ADMIN}/staff`).set(admin)).body.meta.total).toBe(0);
      });

      it('test_delete_onlyHostAdmin_unknownIsNotFound_andSelfIsAConflict', async () => {
        const id = (await create({})).body.data.id;
        const hostAdmin = await t.staffHeaders('HOST_ADMIN');

        expect((await remove(id, await t.staffHeaders('CONCIERGE_STAFF'))).status).toBe(403);
        expect((await remove('nobody')).status).toBe(404);
        expect((await remove('staff-host_admin', hostAdmin)).status).toBe(409);
      });

      it('test_delete_ofAnOwnerOfOpenTasks_isAConflict_untilTheTaskIsClosed', async () => {
        const id = (await create({})).body.data.id;
        const task = await request(t.server()).post(`${ADMIN}/tasks`).set(admin)
          .send({ title: 'Fix lamp', category: 'MAINTENANCE', ownerStaffId: id, ownerName: 'Lucia' });

        const blocked = await remove(id);
        await request(t.server()).post(`${ADMIN}/tasks/${task.body.data.id}/transition`).set(admin)
          .send({ to: 'CANCELLED' });

        expect(blocked.status).toBe(409);
        expect(JSON.stringify(blocked.body)).toContain('1 open task');
        expect((await remove(id)).status).toBe(200);
      });

      it('test_delete_ofAServiceResponsibleOrResortHost_isAConflict', async () => {
        const id = (await create({})).body.data.id;
        const created = await createVillaAndStay(t, { villaName: 'Villa Sol', guestName: 'Ana Ruiz' });
        await request(t.server()).patch(`${ADMIN}/stays/${created.stayId}`).set(admin)
          .send({ resortHostName: 'Lucia', resortHostStaffId: id });
        await request(t.server()).post(`${ADMIN}/services`).set(admin).send({
          kind: 'EXPERIENCE', section: 'EXPERIENCES', usageType: 'BOOKING', name: { en: 'Cenote', es: 'Cenote' },
          shortDescription: { en: 'Short', es: 'Corta' }, cover: { storagePath: 'catalog/services/cover.jpg' },
          pricing: { mode: 'PER_PERSON', amount: 50, chargeToFolio: true },
          operation: { responsibleStaffId: id },
        });

        const blocked = await remove(id);

        expect(blocked.status).toBe(409);
        const text = JSON.stringify(blocked.body);
        expect(text).toContain('1 service');
        expect(text).toContain('1 open stay');
      });
    });
  });
});
