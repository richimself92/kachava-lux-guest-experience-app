import type { StayRecord } from '../models/domain.models';
import type { WelcomeLanguage } from './welcome-email';

const SPANISH_SPEAKING_COUNTRIES: ReadonlySet<string> = new Set([
  'AR', 'BO', 'CL', 'CO', 'CR', 'CU', 'DO', 'EC', 'ES', 'GQ', 'GT', 'HN', 'MX', 'NI', 'PA', 'PE', 'PR', 'PY', 'SV', 'UY', 'VE',
]);

/** A hint from the Cloudbeds country (two-letter code), because Cloudbeds sends no guest language. */
export function suggestedLanguageOf(country: string | null | undefined): WelcomeLanguage | null {
  if (!country) return null;
  return SPANISH_SPEAKING_COUNTRIES.has(country) ? 'es' : 'en';
}

/** The language staff set on the stay wins (English when the email has no such version), then the hint. */
export function welcomeLanguageOf(stay: StayRecord): WelcomeLanguage {
  const setByStaff = stay.guestProfile.language;
  if (setByStaff) return setByStaff.toLowerCase().startsWith('es') ? 'es' : 'en';
  return suggestedLanguageOf(stay.pms?.guestCountry) ?? 'en';
}
