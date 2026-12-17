export const EMAIL_PORT = Symbol('EMAIL_PORT');

export interface EmailMessage {
  to: string;
  subject: string;
  html: string;
}

/** Outgoing guest email. Resolves only when the provider accepted it; see `email-errors.ts`. */
export interface EmailPort {
  isConfigured(): boolean;
  send(message: EmailMessage): Promise<void>;
}
