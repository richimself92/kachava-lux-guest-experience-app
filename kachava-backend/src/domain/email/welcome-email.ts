import { isEmail } from 'class-validator';
import { BusinessRuleError, EntityConflictError } from '../domain-errors';
import type { StayAggregate, StayRecord } from '../models/domain.models';
import { stayReservationSource } from '../stays/reservation-source';

export const WELCOME_LANGUAGES = ['en', 'es'] as const;
export type WelcomeLanguage = (typeof WELCOME_LANGUAGES)[number];
export const GUEST_TITLES = ['MR', 'MRS', 'MS'] as const;
export type GuestTitle = (typeof GUEST_TITLES)[number];

/**
 * OTA guests are written to through Cloudbeds (their email is a relay): staff copy the message, until
 * the guest answers and staff type the real address.
 */
export type WelcomeChannel = 'EMAIL' | 'OTA_MESSAGE';
export type WelcomeEmailBlocker = 'OTA_STAY' | 'STAY_CLOSED' | 'NO_EMAIL';
export type WelcomeEmailStatus = 'SENDING' | 'SENT' | 'FAILED' | 'UNCONFIRMED';

/** `StayRecord.welcomeEmail`: the last attempt. Staff-only, never in the guest view (ADR-007). */
export interface WelcomeEmailRecord {
  attemptId: string;
  status: WelcomeEmailStatus;
  to: string;
  language: WelcomeLanguage;
  by: string;
  at: string;
  /** The guest token the email carried; a regenerated link makes the email outdated. */
  guestTokenUuid: string;
  /** The earlier delivery while a resend is under way: restored when the resend fails. */
  previous?: WelcomeEmailRecord | null;
}

export interface WelcomeEmailView extends Pick<WelcomeEmailRecord, 'status' | 'to' | 'language' | 'by' | 'at'> {
  linkOutdated: boolean;
}

export interface WelcomeEmailClaim {
  attemptId: string;
  /** The address staff saw in the preview. */
  to: string;
  language: WelcomeLanguage;
  by: string;
  at: string;
  resend: boolean;
}

/** A send still "SENDING" after this was interrupted: nobody knows whether it went out. */
const SENDING_TIMEOUT_MS = 2 * 60_000;
const BLOCKER_MESSAGES: Record<WelcomeEmailBlocker, string> = {
  OTA_STAY: 'OTA guests are contacted through Cloudbeds, not by email',
  STAY_CLOSED: 'The stay is closed; no welcome email can be sent',
  NO_EMAIL: 'The guest has no valid email address',
};
const TITLE_LABELS: Record<WelcomeLanguage, Record<GuestTitle, string>> = {
  en: { MR: 'Dear Mr.', MRS: 'Dear Mrs.', MS: 'Dear Ms.' },
  es: { MR: 'Estimado Sr.', MRS: 'Estimada Sra.', MS: 'Estimada Sra.' },
};
const HTML_ESCAPES: Record<string, string> = { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' };

export function welcomeChannelOf(stay: StayRecord): WelcomeChannel {
  const isOta = stayReservationSource(stay).source === 'OTA';
  return isOta && !stay.guestProfile.emailSetByStaff ? 'OTA_MESSAGE' : 'EMAIL';
}

export function welcomeEmailBlocker(stay: StayRecord): WelcomeEmailBlocker | null {
  if (!isOpenStay(stay)) return 'STAY_CLOSED';
  if (welcomeChannelOf(stay) === 'OTA_MESSAGE') return 'OTA_STAY';
  return isEmail(stay.guestProfile.email?.trim() ?? '') ? null : 'NO_EMAIL';
}

function isOpenStay(stay: StayRecord): boolean {
  return stay.status === 'PRE_ARRIVAL' || stay.status === 'ACTIVE_STAY';
}

/** With a title the last name is used (the last word unless staff typed it); without one, the full name. */
export function greetingOf(input: {
  language: WelcomeLanguage;
  title?: GuestTitle | null;
  guestName: string;
  addressName?: string;
}): string {
  const typed = input.addressName?.trim();
  const fullName = input.guestName.trim();
  if (!input.title) return `${input.language === 'es' ? 'Estimado(a)' : 'Dear'} ${typed || fullName}`;
  return `${TITLE_LABELS[input.language][input.title]} ${typed || fullName.split(/\s+/).pop()}`;
}

export function dayParts(isoDate: string, language: WelcomeLanguage): { day: string; year: string } {
  const date = new Date(`${isoDate}T00:00:00Z`);
  const locale = language === 'es' ? 'es-MX' : 'en-US';
  const day = new Intl.DateTimeFormat(locale, { day: 'numeric', month: 'long', timeZone: 'UTC' }).format(date);
  return { day, year: isoDate.slice(0, 4) };
}

export function nightsText(nights: number, language: WelcomeLanguage): string {
  if (language === 'es') return `${nights} ${nights === 1 ? 'noche' : 'noches'} en su residencia privada`;
  return `${nights} ${nights === 1 ? 'night' : 'nights'} in your private residence`;
}

/** One pass over the template, so a value containing `{{...}}` is never expanded again. */
export function fillTemplate(template: string, values: Record<string, string>, html: boolean): string {
  return template.replace(/\{\{([A-Z_]+)\}\}/g, (_match, key: string) => {
    const value = values[key];
    if (value === undefined) throw new Error(`Unknown template placeholder ${key}`);
    return html ? value.replace(/[&<>"']/g, (char) => HTML_ESCAPES[char]) : value;
  });
}

/** Reserves the send inside the stay transaction, so two clicks never send two emails. */
export function claimWelcomeEmail(stay: StayAggregate, claim: WelcomeEmailClaim): StayAggregate {
  const blocker = welcomeEmailBlocker(stay);
  if (blocker) throw new BusinessRuleError(BLOCKER_MESSAGES[blocker], [], blocker);
  if (stay.guestProfile.email.trim() !== claim.to.trim()) {
    throw new EntityConflictError('The guest email changed; preview the welcome email again');
  }
  const last = currentRecord(stay.welcomeEmail, new Date(claim.at));
  if (last?.status === 'SENDING') throw new EntityConflictError('The welcome email is already being sent');
  const delivered = last?.status === 'SENT' || last?.status === 'UNCONFIRMED' ? last : null;
  if (delivered && !claim.resend) throw new EntityConflictError('The welcome email was already sent; confirm to resend it');
  const { resend: _resend, ...record } = claim;
  return {
    ...stay,
    welcomeEmail: {
      ...record, to: claim.to.trim(), status: 'SENDING', guestTokenUuid: stay.guestTokenUuid,
      previous: delivered ? { ...delivered, previous: null } : null,
    },
  };
}

/** Records the outcome of its own attempt only; a failed resend keeps the earlier delivery. */
export function settleWelcomeEmail(
  stay: StayAggregate,
  attemptId: string,
  status: Exclude<WelcomeEmailStatus, 'SENDING'>,
  at: string,
): StayAggregate {
  const record = stay.welcomeEmail;
  if (record?.attemptId !== attemptId) return stay;
  if (status === 'FAILED' && record.previous) return { ...stay, welcomeEmail: record.previous };
  return { ...stay, welcomeEmail: { ...record, status, at, previous: null } };
}

function currentRecord(record: WelcomeEmailRecord | null | undefined, now: Date): WelcomeEmailRecord | null {
  if (!record) return null;
  const interrupted = record.status === 'SENDING' && now.getTime() - Date.parse(record.at) > SENDING_TIMEOUT_MS;
  return interrupted ? { ...record, status: 'UNCONFIRMED' } : record;
}

/** What staff read: the guest token is compared, never returned. */
export function toWelcomeEmailView(stay: StayRecord, now: Date): WelcomeEmailView | null {
  const record = currentRecord(stay.welcomeEmail, now);
  if (!record) return null;
  const { status, to, language, by, at } = record;
  return { status, to, language, by, at, linkOutdated: record.guestTokenUuid !== stay.guestTokenUuid };
}
