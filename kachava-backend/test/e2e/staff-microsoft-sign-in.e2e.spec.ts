import request from 'supertest';
import { FirebaseIdTokenVerifier, VerifiedFirebaseIdentity } from '../../src/common/services/firebase-id-token.verifier';
import { StaffMember } from '../../src/domain/models/domain.models';
import { STAFF_COLLECTION } from '../../src/infrastructure/repositories/firestore-staff.repository';
import { createTestApp, TEST_ADMIN_EMAIL, TestApp } from '../support/test-app';

const API = '/api/v1/admin';

const member = (over: Partial<StaffMember> = {}): StaffMember => ({
  staffId: 'stf_ana', firebaseUid: '', fullName: 'Ana Ruiz', shortName: 'Ana', role: 'Resort Host',
  department: 'CONCIERGE', rbacRole: 'CONCIERGE_STAFF', email: 'ana.ruiz@kachavalux.com', phone: '', avatarUrl: '',
  isActive: true, ...over,
});

/** Sign-in with Kachava Microsoft 365 accounts through Firebase Auth (ADR-014). */
describe('Staff sign-in with Microsoft', () => {
  let t: TestApp;
  let identity: VerifiedFirebaseIdentity | null;

  beforeEach(async () => {
    t = await createTestApp();
    identity = { uid: 'ms_uid_1', email: 'ana.ruiz@kachavalux.com', signInProvider: 'microsoft.com' };
    jest.spyOn(t.app.get(FirebaseIdTokenVerifier), 'verify').mockImplementation(async () => identity);
  });

  afterEach(async () => {
    delete process.env.ADMIN_SILENT_LOGIN;
    await t.close();
  });

  const signIn = () => request(t.server()).post(`${API}/auth/microsoft`).send({ idToken: 'firebase-id-token' });
  const roster = () => t.fake.store(STAFF_COLLECTION);

  it('test_rosteredStaff_getsASessionWithTheirRole_andTheirUidIsLinked', async () => {
    roster().set('stf_ana', { ...member() });

    const res = await signIn();

    expect(res.status).toBe(201);
    expect(res.body.data.staff).toMatchObject({ staffId: 'stf_ana', rbacRole: 'CONCIERGE_STAFF' });
    expect(res.body.data.realtime).toEqual({ adminChannel: expect.any(String) });
    expect(roster().get('stf_ana')).toMatchObject({ firebaseUid: 'ms_uid_1' });
    const staffList = await request(t.server()).get(`${API}/staff`).set('Authorization', `Bearer ${res.body.data.token}`);
    expect(staffList.status).toBe(200);
  });

  it('test_aLinkedAccount_isFoundByUid_evenAfterAnEmailChange', async () => {
    roster().set('stf_ana', { ...member({ firebaseUid: 'ms_uid_1', email: 'ana@kachavalux.com' }) });

    const res = await signIn();

    expect(res.status).toBe(201);
    expect(res.body.data.staff.staffId).toBe('stf_ana');
  });

  it('test_aKachavaAccountNotInTheRoster_is403', async () => {
    const res = await signIn();

    expect(res.status).toBe(403);
    expect(JSON.stringify(res.body)).toContain('Settings › Staff');
  });

  it('test_anInactiveStaffMember_is403', async () => {
    roster().set('stf_ana', { ...member({ isActive: false }) });

    expect((await signIn()).status).toBe(403);
  });

  it.each([
    ['a rejected token', null],
    ['another provider', { uid: 'g1', email: 'ana.ruiz@kachavalux.com', signInProvider: 'google.com' }],
    ['an email outside the staff domains', { uid: 'm2', signInProvider: 'microsoft.com' }],
  ])('test_%s_is401', async (_case, value) => {
    roster().set('stf_ana', { ...member() });
    identity = value as VerifiedFirebaseIdentity | null;

    expect((await signIn()).status).toBe(401);
  });

  it('test_missingIdToken_is400', async () => {
    expect((await request(t.server()).post(`${API}/auth/microsoft`).send({})).status).toBe(400);
  });

  describe('silent login switched off (ADMIN_SILENT_LOGIN=false)', () => {
    it('test_silentLogin_andItsTokens_are401', async () => {
      const before = await request(t.server()).post(`${API}/auth/login`).send({ email: TEST_ADMIN_EMAIL });
      expect(before.status).toBe(201);

      process.env.ADMIN_SILENT_LOGIN = 'false';

      expect((await request(t.server()).post(`${API}/auth/login`).send({ email: TEST_ADMIN_EMAIL })).status).toBe(401);
      const settings = await request(t.server()).get(`${API}/settings`).set('Authorization', `Bearer ${before.body.data.token}`);
      expect(settings.status).toBe(401);
    });

    it('test_microsoftSignIn_stillWorks', async () => {
      process.env.ADMIN_SILENT_LOGIN = 'false';
      roster().set('stf_ana', { ...member({ rbacRole: 'HOST_ADMIN' }) });

      const res = await signIn();
      const settings = await request(t.server()).get(`${API}/settings`).set('Authorization', `Bearer ${res.body.data.token}`);

      expect(settings.status).toBe(200);
    });
  });
});
