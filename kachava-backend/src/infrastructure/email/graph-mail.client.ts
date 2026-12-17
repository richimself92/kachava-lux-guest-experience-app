import { resolveOptionalSecret } from '../../common/config/runtime-secrets';
import { EmailNotConfiguredError, EmailRejectedError, EmailUnconfirmedError } from '../../domain/email/email-errors';
import { EmailMessage, EmailPort } from '../../domain/ports/email.port';

const LOGIN_BASE_URL = 'https://login.microsoftonline.com';
const GRAPH_BASE_URL = 'https://graph.microsoft.com';
const DEFAULT_TIMEOUT_MS = 15_000;

export interface GraphMailOptions {
  tenantId: string;
  clientId: string;
  clientSecret: string | null;
  /** The only mailbox the app may send from. */
  sender: string;
  senderName: string;
  loginBaseUrl?: string;
  graphBaseUrl?: string;
  timeoutMs?: number;
  fetchFn?: (input: string, init?: RequestInit) => Promise<Response>;
}

/**
 * Microsoft Graph `sendMail` as the reservations mailbox (application permission, ADR-016).
 * Sending is never retried: a lost answer is reported as unconfirmed instead of risking a second
 * email. Errors carry the HTTP status only, never the guest's address or link.
 */
export class GraphMailClient implements EmailPort {
  constructor(private readonly options: GraphMailOptions) {}

  isConfigured(): boolean {
    const { tenantId, clientId, clientSecret, sender } = this.options;
    return !!(tenantId && clientId && clientSecret && sender);
  }

  async send(message: EmailMessage): Promise<void> {
    if (!this.isConfigured()) throw new EmailNotConfiguredError();
    const token = await this.accessToken();
    const response = await this.post(this.sendUrl(), {
      headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
      body: JSON.stringify(this.payload(message)),
    }).catch(() => {
      throw new EmailUnconfirmedError();
    });
    if (response.status >= 500) throw new EmailUnconfirmedError();
    if (!response.ok) throw new EmailRejectedError(`Microsoft 365 rejected the email (${response.status})`);
  }

  private sendUrl(): string {
    const base = this.options.graphBaseUrl || GRAPH_BASE_URL;
    return `${base}/v1.0/users/${encodeURIComponent(this.options.sender)}/sendMail`;
  }

  private payload(message: EmailMessage) {
    return {
      message: {
        subject: message.subject,
        body: { contentType: 'HTML', content: message.html },
        from: { emailAddress: { address: this.options.sender, name: this.options.senderName } },
        toRecipients: [{ emailAddress: { address: message.to } }],
      },
      saveToSentItems: true,
    };
  }

  /** Nothing has been sent yet, so every failure here is a plain rejection. */
  private async accessToken(): Promise<string> {
    const { tenantId, clientId, clientSecret, loginBaseUrl } = this.options;
    const response = await this.post(`${loginBaseUrl || LOGIN_BASE_URL}/${encodeURIComponent(tenantId)}/oauth2/v2.0/token`, {
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({
        grant_type: 'client_credentials', client_id: clientId, client_secret: clientSecret ?? '',
        scope: 'https://graph.microsoft.com/.default',
      }).toString(),
    }).catch(() => {
      throw new EmailRejectedError('Microsoft 365 could not be reached; nothing was sent');
    });
    const body = (await response.json().catch(() => ({}))) as { access_token?: string };
    if (!response.ok || !body.access_token) {
      throw new EmailRejectedError(`Microsoft 365 refused the mail app sign-in (${response.status})`);
    }
    return body.access_token;
  }

  private post(url: string, init: RequestInit): Promise<Response> {
    const signal = AbortSignal.timeout(this.options.timeoutMs ?? DEFAULT_TIMEOUT_MS);
    return (this.options.fetchFn ?? fetch)(url, { method: 'POST', ...init, signal });
  }
}

/** Runtime client; without its settings the service starts and only the email is unavailable. */
export function createGraphMailClient(env: Readonly<Record<string, string | undefined>> = process.env): GraphMailClient {
  return new GraphMailClient({
    tenantId: env.GRAPH_MAIL_TENANT_ID?.trim() ?? '',
    clientId: env.GRAPH_MAIL_CLIENT_ID?.trim() ?? '',
    clientSecret: resolveOptionalSecret('GRAPH_MAIL_CLIENT_SECRET', env),
    sender: env.GRAPH_MAIL_SENDER?.trim() ?? '',
    senderName: env.GRAPH_MAIL_SENDER_NAME?.trim() || 'Carla Reina · Kachava Lux',
    loginBaseUrl: env.GRAPH_MAIL_LOGIN_BASE_URL?.trim(),
    graphBaseUrl: env.GRAPH_MAIL_GRAPH_BASE_URL?.trim(),
  });
}
