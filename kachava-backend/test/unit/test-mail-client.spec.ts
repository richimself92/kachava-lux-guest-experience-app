import { EmailRejectedError, EmailUnconfirmedError } from '../../src/domain/email/email-errors';
import { createTestMailClient, TestMailClient } from '../../src/infrastructure/email/test-mail.client';

const OPTIONS = { user: 'tester@test.local', password: 'app-pass', recipients: ['Tester@test.local', ' '] };
const MESSAGE = { to: 'tester@test.local', subject: 'Welcome', html: '<p>Hi</p>' };

describe('TestMailClient', () => {
  it('test_sendsFromTheTester_markedAsATest', async () => {
    const sendMail = jest.fn().mockResolvedValue({});
    await new TestMailClient(OPTIONS, { sendMail }).send(MESSAGE);
    expect(sendMail).toHaveBeenCalledWith({
      from: { name: 'Kachava Lux (test)', address: 'tester@test.local' }, to: 'tester@test.local', subject: '[TEST] Welcome', html: '<p>Hi</p>',
    });
  });

  it.each(['guest@example.com', 'tester@test.local, guest@example.com', 'tester@test.local.example.com'])(
    'test_neverWritesTo_%s', async (to) => {
      const sendMail = jest.fn();
      await expect(new TestMailClient(OPTIONS, { sendMail }).send({ ...MESSAGE, to })).rejects.toBeInstanceOf(EmailRejectedError);
      expect(sendMail).not.toHaveBeenCalled();
    },
  );

  it.each([
    [{ code: 'EAUTH', command: 'AUTH PLAIN', responseCode: 535 }, EmailRejectedError],
    [{ code: 'ETIMEDOUT', command: 'CONN' }, EmailRejectedError],
    [{ code: 'EMESSAGE', command: 'DATA', responseCode: 550 }, EmailRejectedError],
    [{ code: 'ETIMEDOUT', command: 'DATA' }, EmailUnconfirmedError],
    [{ code: 'ESOCKET' }, EmailUnconfirmedError],
  ])('test_failure_%j', async (failure, expected) => {
    const sendMail = jest.fn().mockRejectedValue(Object.assign(new Error('smtp'), failure));
    await expect(new TestMailClient(OPTIONS, { sendMail }).send(MESSAGE)).rejects.toBeInstanceOf(expected);
  });

  it('test_isOff_withoutUser_andNotConfigured_withoutPasswordOrRecipients', () => {
    const env = { TEST_MAIL_USER: 'tester@test.local', TEST_MAIL_RECIPIENTS: 'tester@test.local', TEST_MAIL_PASSWORD: 'x' };
    expect(createTestMailClient({})).toBeNull();
    expect(createTestMailClient(env)?.isConfigured()).toBe(true);
    expect(createTestMailClient({ ...env, TEST_MAIL_PASSWORD: '' })?.isConfigured()).toBe(false);
    expect(createTestMailClient({ ...env, TEST_MAIL_RECIPIENTS: '' })?.isConfigured()).toBe(false);
  });
});
