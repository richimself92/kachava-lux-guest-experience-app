/** No Cloudbeds API key is configured (HTTP 503). */
export class PmsNotConfiguredError extends Error {
  constructor() {
    super('Cloudbeds is not configured');
    this.name = 'PmsNotConfiguredError';
  }
}

/** Cloudbeds could not be reached or answered with an error (HTTP 502, message is client-safe). */
export class PmsUnavailableError extends Error {
  constructor(message: string) {
    super(message);
    this.name = 'PmsUnavailableError';
  }
}
