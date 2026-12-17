import request from 'supertest';
import { EmailMessage, EmailPort } from '../../src/domain/ports/email.port';
import { EmailRejectedError, EmailUnconfirmedError } from '../../src/domain/email/email-errors';
import { createTestApp, createVillaAndStay, CreatedStay, TestApp } from '../support/test-app';

class RecordingEmail implements EmailPort {
  configured = true;
  error: Error | null = null;
  sent: EmailMessage[] = [];
  isConfigured = () => this.configured;
  async send(message: EmailMessage) {
    this.sent.push(message);
    if (this.error) throw this.error;
  }
}

describe('Welcome email', () => {
  let t: TestApp;
  let mail: RecordingEmail;
  let stay: CreatedStay;

  const path = (tail = '') => `/api/v1/admin/stays/${stay.stayId}${tail}`;
  const post = async (tail: string, body: object, headers?: Record<string, string>) =>
    request(t.server()).post(path(`/welcome-email/${tail}`)).set(headers ?? (await t.adminHeaders())).send(body);
  const detail = async () => (await request(t.server()).get(path()).set(await t.adminHeaders())).body.data;
  const setEmail = (email: string) => {
    const doc = t.fake.store('stays').get(stay.stayId) as { guestProfile: { email: string } };
    t.fake.store('stays').set(stay.stayId, { ...doc, guestProfile: { ...doc.guestProfile, email } });
  };
  const body = { language: 'en', title: 'MR', to: 'john@test.local' };

  beforeEach(async () => {
    mail = new RecordingEmail();
    t = await createTestApp(undefined, { email: mail });
    stay = await createVillaAndStay(t, { villaName: 'Villa 101', guestName: 'John Houston' });
    setEmail('john@test.local');
  });
  afterEach(async () => t.close());

  it('test_preview_showsTheRealEmail_andSendsNothing', async () => {
    const res = await post('preview', { language: 'es', title: 'MR' });

    expect(res.status).toBe(200);
    expect(res.body.data).toMatchObject({ channel: 'EMAIL', to: 'john@test.local', subject: 'Una bienvenida personal a Kachava Lux', configured: true });
    expect(res.body.data.html).toContain('Estimado Sr. Houston');
    expect(res.body.data.html).toContain(stay.guestTokenUuid);
    expect(res.body.data.html).not.toContain('{{');
    expect(mail.sent).toHaveLength(0);
  });

  it('test_send_recordsIt_andASecondSendNeedsResend', async () => {
    const res = await post('send', body);

    expect(res.status).toBe(200);
    expect(mail.sent[0]).toMatchObject({ to: 'john@test.local', subject: 'A personal welcome to Kachava Lux' });
    expect(res.body.data.welcomeEmail).toMatchObject({ status: 'SENT', to: 'john@test.local', language: 'en', linkOutdated: false });
    expect((await detail()).welcomeEmail.status).toBe('SENT');
    expect((await post('send', body)).status).toBe(409);
    expect((await post('send', { ...body, resend: true })).status).toBe(200);
    expect(mail.sent).toHaveLength(2);
  });

  it('test_twoClicksAtOnce_sendOneEmail', async () => {
    const statuses = (await Promise.all([post('send', body), post('send', body)])).map((r) => r.status).sort();
    expect(statuses).toEqual([200, 409]);
    expect(mail.sent).toHaveLength(1);
  });

  it('test_aRejection_answers502_andCanBeRetried', async () => {
    mail.error = new EmailRejectedError('Microsoft 365 rejected the email (403)');
    expect((await post('send', body)).status).toBe(502);
    expect((await detail()).welcomeEmail.status).toBe('FAILED');
    mail.error = null;
    expect((await post('send', body)).status).toBe(200);
  });

  it('test_noAnswer_staysUnconfirmed_notSent', async () => {
    mail.error = new EmailUnconfirmedError();
    expect((await post('send', body)).status).toBe(504);
    expect((await detail()).welcomeEmail.status).toBe('UNCONFIRMED');
    expect((await post('send', body)).status).toBe(409);
  });

  it('test_notConfigured_answers503_andRecordsNothing', async () => {
    mail.configured = false;
    expect((await post('preview', { language: 'en' })).body.data.configured).toBe(false);
    expect((await post('send', body)).status).toBe(503);
    expect((await detail()).welcomeEmail).toBeNull();
  });

  it('test_noAddress_orAChangedOne_isRefused', async () => {
    expect((await post('send', { ...body, to: 'old@test.local' })).status).toBe(409);
    setEmail('');
    const res = await post('send', body);
    expect([res.status, res.body.code ?? res.body.error?.code]).toEqual([422, 'NO_EMAIL']);
    expect(mail.sent).toHaveLength(0);
  });

  it('test_anOtaStay_getsTheMessageToCopy_neverAnEmail', async () => {
    await request(t.server()).patch(path()).set(await t.adminHeaders()).send({ source: 'OTA', otaChannel: 'EXPEDIA' });
    const letter = (await post('preview', { language: 'en', title: null, otaLetter: '03' })).body.data;
    expect(letter).toMatchObject({ channel: 'OTA_MESSAGE', html: null });
    expect(letter.text).toContain('Dear John Houston,');
    expect(letter.text).toContain(stay.guestTokenUuid);
    expect((await post('preview', { language: 'es', otaLetter: '04' })).body.data.text).not.toContain(stay.guestTokenUuid);
    expect((await post('send', body)).status).toBe(422);
  });

  it('test_badInput_andOtherRoles_areRefused', async () => {
    expect((await post('preview', { language: 'fr' })).status).toBe(400);
    expect((await post('send', body, await t.staffHeaders('DEPARTMENT_COORDINATOR'))).status).toBe(403);
    expect((await request(t.server()).post(path('/welcome-email/send')).send(body)).status).toBe(401);
  });
});
