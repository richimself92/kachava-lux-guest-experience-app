import { EmailNotConfiguredError, EmailRejectedError, EmailUnconfirmedError } from '../../src/domain/email/email-errors';
import { createGraphMailClient, GraphMailClient } from '../../src/infrastructure/email/graph-mail.client';

const MESSAGE = { to: 'guest@test.local', subject: 'Hello', html: '<p>Hi</p>' };
const json = (status: number, body: object) => new Response(JSON.stringify(body), { status });

function client(...answers: Array<Response | Error>) {
  const calls: Array<{ url: string; init: RequestInit }> = [];
  const fetchFn = async (url: string, init?: RequestInit) => {
    calls.push({ url, init: init ?? {} });
    const answer = answers.shift();
    if (!answer || answer instanceof Error) throw answer ?? new Error('no answer');
    return answer;
  };
  const mail = new GraphMailClient({
    tenantId: 'tenant', clientId: 'client', clientSecret: 'top-secret', sender: 'reservations@test.local',
    senderName: 'Carla', fetchFn,
  });
  return { mail, calls };
}
const token = () => json(200, { access_token: 'tok', expires_in: 3600 });

describe('GraphMailClient', () => {
  it('test_sendsFromTheReservationsMailbox', async () => {
    const { mail, calls } = client(token(), new Response(null, { status: 202 }));

    await mail.send(MESSAGE);

    expect(calls[0].url).toBe('https://login.microsoftonline.com/tenant/oauth2/v2.0/token');
    expect(calls[1].url).toBe('https://graph.microsoft.com/v1.0/users/reservations%40test.local/sendMail');
    expect(JSON.parse(String(calls[1].init.body))).toEqual({
      message: {
        subject: 'Hello', body: { contentType: 'HTML', content: '<p>Hi</p>' },
        from: { emailAddress: { address: 'reservations@test.local', name: 'Carla' } },
        toRecipients: [{ emailAddress: { address: 'guest@test.local' } }],
      },
      saveToSentItems: true,
    });
  });

  it.each([[400], [403], [429]])('test_%s_isARejection_withoutLeakingDetails', async (status) => {
    const { mail } = client(token(), json(status, { error: { code: 'Denied', message: 'guest@test.local' } }));
    const error = await mail.send(MESSAGE).catch((e: Error) => e) as Error;
    expect(error).toBeInstanceOf(EmailRejectedError);
    expect(error.message).not.toContain('guest@test.local');
  });

  it('test_aTokenFailure_isARejection_nothingWasSent', async () => {
    const { mail, calls } = client(json(401, { error: 'invalid_client' }));
    await expect(mail.send(MESSAGE)).rejects.toBeInstanceOf(EmailRejectedError);
    expect(calls).toHaveLength(1);
  });

  it.each([['server error', json(503, {})], ['lost connection', new Error('socket hang up')]])(
    'test_%s_whileSending_isUnconfirmed_andNeverRetried', async (_name, answer) => {
      const { mail, calls } = client(token(), answer);
      await expect(mail.send(MESSAGE)).rejects.toBeInstanceOf(EmailUnconfirmedError);
      expect(calls).toHaveLength(2);
    });

  it('test_byDefault_sendsUnderTheMailboxName', async () => {
    const fetchSpy = jest.spyOn(global, 'fetch')
      .mockResolvedValueOnce(token())
      .mockResolvedValueOnce(new Response(null, { status: 202 }));
    const mail = createGraphMailClient({
      GRAPH_MAIL_TENANT_ID: 'tenant', GRAPH_MAIL_CLIENT_ID: 'client',
      GRAPH_MAIL_CLIENT_SECRET: 'top-secret', GRAPH_MAIL_SENDER: 'reservations@test.local',
    });

    await mail.send(MESSAGE);

    const body = JSON.parse(String(fetchSpy.mock.calls[1][1]?.body));
    expect(body.message.from.emailAddress.name).toBe('Reservas Kachava Lux');
    fetchSpy.mockRestore();
  });

  it('test_withoutSettings_itIsNotConfigured', async () => {
    const mail = createGraphMailClient({});
    expect(mail.isConfigured()).toBe(false);
    await expect(mail.send(MESSAGE)).rejects.toBeInstanceOf(EmailNotConfiguredError);
  });
});
