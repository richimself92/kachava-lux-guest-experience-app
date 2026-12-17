import { createTransport } from 'nodemailer';
import { resolveOptionalSecret } from '../../common/config/runtime-secrets';
import { EmailNotConfiguredError, EmailRejectedError, EmailUnconfirmedError } from '../../domain/email/email-errors';
import { EmailMessage, EmailPort } from '../../domain/ports/email.port';

const TIMEOUT_MS = 15_000;

export interface TestMailOptions {
  /** Gmail account that sends; it signs in with an app password. */
  user: string;
  password: string | null;
  /** The only addresses that may receive an email. */
  recipients: readonly string[];
}

export interface MailTransport {
  sendMail(mail: { from: { name: string; address: string }; to: string; subject: string; html: string }): Promise<unknown>;
}

/**
 * Temporary sender for live tests while the reservations mailbox is not connected (ADR-016). It only
 * writes to the listed test addresses, so no guest ever gets an email from a personal account.
 */
export class TestMailClient implements EmailPort {
  private readonly allowed: ReadonlySet<string>;

  constructor(private readonly options: TestMailOptions, private readonly transport: MailTransport = gmailTransport(options)) {
    this.allowed = new Set(options.recipients.map(addressKey).filter(Boolean));
  }

  isConfigured(): boolean {
    return !!(this.options.user && this.options.password && this.allowed.size > 0);
  }

  async send(message: EmailMessage): Promise<void> {
    if (!this.isConfigured()) throw new EmailNotConfiguredError();
    if (!this.allowed.has(addressKey(message.to))) {
      throw new EmailRejectedError('Test mode: only the test addresses can receive this email; nothing was sent');
    }
    try {
      await this.transport.sendMail({
        from: { name: 'Kachava Lux (test)', address: this.options.user },
        to: message.to, subject: `[TEST] ${message.subject}`, html: message.html,
      });
    } catch (error) {
      throw toEmailError(error);
    }
  }
}

const addressKey = (address: string): string => address.trim().toLowerCase();

/** Refused by the server, or failed before the content was handed over: nothing was sent. */
function toEmailError(error: unknown): Error {
  const { responseCode, command } = (error ?? {}) as { responseCode?: number; command?: string };
  const beforeContent = !!command && command !== 'DATA';
  if (responseCode || beforeContent) return new EmailRejectedError(`Gmail rejected the email (${responseCode ?? command})`);
  return new EmailUnconfirmedError();
}

function gmailTransport({ user, password }: TestMailOptions): MailTransport {
  return createTransport({
    host: 'smtp.gmail.com', port: 465, secure: true,
    // Google shows app passwords in groups of four letters separated by spaces.
    auth: { user, pass: (password ?? '').replace(/\s/g, '') },
    connectionTimeout: TIMEOUT_MS, greetingTimeout: TIMEOUT_MS, socketTimeout: TIMEOUT_MS,
  });
}

/** `null` unless the test sender is named in the environment. */
export function createTestMailClient(env: NodeJS.ProcessEnv = process.env): TestMailClient | null {
  const user = env.TEST_MAIL_USER?.trim();
  if (!user) return null;
  const recipients = (env.TEST_MAIL_RECIPIENTS ?? '').split(',');
  return new TestMailClient({ user, password: resolveOptionalSecret('TEST_MAIL_PASSWORD', env), recipients });
}
