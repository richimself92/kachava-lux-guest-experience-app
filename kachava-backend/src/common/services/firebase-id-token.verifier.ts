import { Injectable } from '@nestjs/common';
import * as admin from 'firebase-admin';
import { isFirestoreFlagEnabled } from '../config/runtime-flags';

export interface VerifiedFirebaseIdentity {
  uid: string;
  email?: string;
  /** `microsoft.com` for a Kachava Microsoft 365 sign-in; null when Firebase does not say. */
  signInProvider?: string | null;
}

export const MICROSOFT_PROVIDER = 'microsoft.com';
const DEFAULT_STAFF_EMAIL_DOMAINS = 'kachavalux.com';

/** Email domains of Kachava staff accounts (`STAFF_EMAIL_DOMAINS`, comma separated). */
export function staffEmailDomains(env: Readonly<Record<string, string | undefined>> = process.env): string[] {
  return (env.STAFF_EMAIL_DOMAINS ?? DEFAULT_STAFF_EMAIL_DOMAINS)
    .split(',')
    .map((domain) => domain.trim().toLowerCase())
    .filter(Boolean);
}

interface DecodedIdToken {
  uid: string;
  email?: string;
  email_verified?: boolean;
  firebase?: { sign_in_provider?: string };
}

/**
 * The email the admin guard may match staff by: a Firebase-verified email, or the email of a
 * Microsoft sign-in in a staff domain (the single-tenant Entra app only admits Kachava accounts,
 * and Microsoft often leaves `email_verified` unset).
 */
function trustedEmail(decoded: DecodedIdToken, provider: string | null): string | undefined {
  const email = decoded.email?.trim().toLowerCase();
  if (!email) return undefined;
  if (decoded.email_verified === true) return email;
  const domain = email.split('@')[1] ?? '';
  return provider === MICROSOFT_PROVIDER && staffEmailDomains().includes(domain) ? email : undefined;
}

function isFirebaseAuthRejection(error: unknown): boolean {
  const code = (error as { code?: unknown } | null)?.code;
  return typeof code === 'string' && code.startsWith('auth/');
}

/**
 * Verifies Firebase Authentication ID tokens for staff sign-in. The email is returned only when
 * Firebase marks it verified, because the admin guard may match staff members by email.
 * A token Firebase rejects (expired, revoked, malformed) yields `null`;
 * infrastructure failures (e.g. fetching Google public keys) propagate as errors.
 */
@Injectable()
export class FirebaseIdTokenVerifier {
  async verify(token: string): Promise<VerifiedFirebaseIdentity | null> {
    if (!this.isEnabled()) return null;
    try {
      const decoded = (await admin.auth().verifyIdToken(token)) as DecodedIdToken;
      const signInProvider = decoded.firebase?.sign_in_provider ?? null;
      const email = trustedEmail(decoded, signInProvider);
      return email ? { uid: decoded.uid, email, signInProvider } : { uid: decoded.uid, signInProvider };
    } catch (error) {
      if (isFirebaseAuthRejection(error)) return null;
      throw error;
    }
  }

  private isEnabled(): boolean {
    return isFirestoreFlagEnabled() && admin.apps.length > 0;
  }
}
