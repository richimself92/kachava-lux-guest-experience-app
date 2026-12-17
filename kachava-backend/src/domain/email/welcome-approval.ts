import { BusinessRuleError } from '../domain-errors';
import type { StayAggregate, StayRecord } from '../models/domain.models';
import { StaySource, stayReservationSource } from '../stays/reservation-source';
import { toWelcomeEmailView, welcomeChannelOf, welcomeEmailBlocker } from './welcome-email';

/** CONTACT_REQUESTED: staff copied the OTA text. HANDLED: welcomed some other way. REOPEN clears the mark. */
export const WELCOME_MARK_COMMANDS = ['CONTACT_REQUESTED', 'HANDLED', 'REOPEN'] as const;
export type WelcomeMarkCommand = (typeof WELCOME_MARK_COMMANDS)[number];

/** `StayRecord.welcomeMark`: staff-only, never in the guest view (ADR-007). */
export interface WelcomeMark {
  mark: Exclude<WelcomeMarkCommand, 'REOPEN'>;
  by: string;
  at: string;
}

/** What a stay still needs before its guest is welcomed. */
export type WelcomeQueueState =
  | 'TO_APPROVE'
  | 'UNCONFIRMED'
  | 'LINK_CHANGED'
  | 'ASK_CONTACT'
  | 'WAITING_GUEST'
  | 'NO_EMAIL';

export interface WelcomeQueueRow {
  stayId: string;
  guestName: string;
  villaName: string;
  checkIn: string | null;
  checkOut: string | null;
  source: StaySource;
  state: WelcomeQueueState;
  /** Not confirmed in Cloudbeds yet: a warning, never a block. */
  notConfirmed: boolean;
  /** When the stay got into this state (its creation when nothing was done yet). */
  since: string;
}

export function applyWelcomeMark(stay: StayAggregate, command: WelcomeMarkCommand, by: string, at: string): StayAggregate {
  if (command === 'REOPEN') return { ...stay, welcomeMark: null };
  if (command === 'CONTACT_REQUESTED' && welcomeChannelOf(stay) !== 'OTA_MESSAGE') {
    throw new BusinessRuleError('Only OTA guests without a confirmed email are asked for their contact details');
  }
  return { ...stay, welcomeMark: { mark: command, by, at } };
}

/** `null` when the stay needs nothing (or has already started). */
export function toWelcomeQueueRow(stay: StayRecord, now: Date): WelcomeQueueRow | null {
  const pending = pendingWelcome(stay, now);
  if (!pending) return null;
  return {
    stayId: stay.stayId,
    guestName: stay.guestProfile.name,
    villaName: stay.villaName,
    checkIn: stay.checkInDate ?? null,
    checkOut: stay.checkOutDate ?? null,
    source: { ...stayReservationSource(stay) },
    notConfirmed: stay.pms?.notConfirmed === true,
    ...pending,
  };
}

function pendingWelcome(stay: StayRecord, now: Date): Pick<WelcomeQueueRow, 'state' | 'since'> | null {
  if (stay.status !== 'PRE_ARRIVAL' || stay.welcomeMark?.mark === 'HANDLED') return null;
  const last = toWelcomeEmailView(stay, now);
  if (last?.status === 'SENDING' || (last?.status === 'SENT' && !last.linkOutdated)) return null;
  const blocker = welcomeEmailBlocker(stay);
  if (blocker === 'OTA_STAY') {
    return stay.welcomeMark
      ? { state: 'WAITING_GUEST', since: stay.welcomeMark.at }
      : { state: 'ASK_CONTACT', since: stay.createdAt };
  }
  if (last?.status === 'UNCONFIRMED') return { state: 'UNCONFIRMED', since: last.at };
  if (last?.status === 'SENT') return { state: 'LINK_CHANGED', since: last.at };
  if (blocker === 'NO_EMAIL') return { state: 'NO_EMAIL', since: stay.createdAt };
  return { state: 'TO_APPROVE', since: last?.at ?? stay.createdAt };
}
