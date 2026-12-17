/** The Microsoft 365 mail settings are missing (HTTP 503). */
export class EmailNotConfiguredError extends Error {
  constructor() {
    super('Email sending is not configured');
    this.name = 'EmailNotConfiguredError';
  }
}

/** The provider refused the email: nothing was sent (HTTP 502, message is client-safe). */
export class EmailRejectedError extends Error {
  constructor(message: string) {
    super(message);
    this.name = 'EmailRejectedError';
  }
}

/** The provider never confirmed: the email may or may not have been sent (HTTP 504). */
export class EmailUnconfirmedError extends Error {
  constructor() {
    super('Microsoft 365 did not confirm the email; check the Sent folder before resending');
    this.name = 'EmailUnconfirmedError';
  }
}
