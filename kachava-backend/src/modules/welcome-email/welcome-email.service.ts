import { Inject, Injectable } from '@nestjs/common';
import * as crypto from 'crypto';
import { magicLinkBase } from '../../common/config/guest-portal';
import { EntityNotFoundError } from '../../domain/domain-errors';
import { EmailNotConfiguredError, EmailUnconfirmedError } from '../../domain/email/email-errors';
import { suggestedLanguageOf, welcomeLanguageOf } from '../../domain/email/guest-language';
import {
  claimWelcomeEmail, dayParts, fillTemplate, greetingOf, nightsText, settleWelcomeEmail, toWelcomeEmailView, WelcomeChannel,
  welcomeChannelOf, WelcomeEmailBlocker, welcomeEmailBlocker, WelcomeEmailView, WelcomeLanguage,
} from '../../domain/email/welcome-email';
import { StayAggregate } from '../../domain/models/domain.models';
import { CLOCK_PORT, ClockPort } from '../../domain/ports/clock.port';
import { EMAIL_PORT, EmailPort } from '../../domain/ports/email.port';
import {
  SETTINGS_REPOSITORY_PORT, SettingsRepositoryPort, STAY_REPOSITORY_PORT, StayRepositoryPort,
} from '../../domain/ports/repository.ports';
import { OfficeHoursView, officeHoursView } from '../../domain/time/office-hours';
import { PreviewWelcomeEmailDto, SendWelcomeEmailDto, WelcomeGreetingDto } from './welcome-email.dto';
import { loadWelcomeTemplate, WELCOME_SUBJECTS } from './welcome-email.templates';

type Greeting = WelcomeGreetingDto & { language: WelcomeLanguage };

export interface WelcomeEmailPreview {
  channel: WelcomeChannel;
  /** The language this preview is written in. */
  language: WelcomeLanguage;
  /** From the guest's Cloudbeds country; null without a hint. */
  suggestedLanguage: WelcomeLanguage | null;
  /** Null while no time zone is configured. Outside them staff are warned, never blocked. */
  officeHours: OfficeHoursView | null;
  /** Not confirmed in Cloudbeds yet: staff are warned, never blocked. */
  notConfirmed: boolean;
  to: string;
  /** Email only. */
  subject: string | null;
  html: string | null;
  /** OTA only: the message staff paste in Cloudbeds. */
  text: string | null;
  configured: boolean;
  blocker: WelcomeEmailBlocker | null;
}

/** The guest's welcome: staff preview it and send it; nothing is ever sent on its own (ADR-016). */
@Injectable()
export class WelcomeEmailService {
  constructor(
    @Inject(STAY_REPOSITORY_PORT) private readonly stays: StayRepositoryPort,
    @Inject(CLOCK_PORT) private readonly clock: ClockPort,
    @Inject(EMAIL_PORT) private readonly email: EmailPort,
    @Inject(SETTINGS_REPOSITORY_PORT) private readonly settings: SettingsRepositoryPort,
  ) {}

  async preview(stayId: string, dto: PreviewWelcomeEmailDto): Promise<WelcomeEmailPreview> {
    const [stay, settings] = await Promise.all([this.stays.findByStayId(stayId), this.settings.get()]);
    if (!stay) throw new EntityNotFoundError('Stay', stayId);
    const channel = welcomeChannelOf(stay);
    const isEmail = channel === 'EMAIL';
    const greeting = { ...dto, language: dto.language ?? welcomeLanguageOf(stay) };
    return {
      channel,
      language: greeting.language,
      suggestedLanguage: suggestedLanguageOf(stay.pms?.guestCountry),
      officeHours: officeHoursView(settings, this.clock.now()),
      notConfirmed: stay.pms?.notConfirmed === true,
      to: stay.guestProfile.email?.trim() ?? '',
      subject: isEmail ? WELCOME_SUBJECTS[greeting.language] : null,
      html: isEmail ? this.emailHtml(stay, greeting) : null,
      text: isEmail ? null : this.otaText(stay, greeting, dto.otaLetter),
      configured: this.email.isConfigured(),
      blocker: welcomeEmailBlocker(stay),
    };
  }

  /** The stay is claimed first (one send at a time); only an accepted email is recorded as SENT. */
  async send(stayId: string, dto: SendWelcomeEmailDto, actor: string): Promise<{ welcomeEmail: WelcomeEmailView | null }> {
    if (!this.email.isConfigured()) throw new EmailNotConfiguredError();
    const attemptId = crypto.randomUUID();
    const claimed = await this.stays.updateStay(stayId, (stay) => claimWelcomeEmail(stay, {
      attemptId, to: dto.to, language: dto.language, by: actor, at: this.now(), resend: dto.resend === true,
    }));
    try {
      await this.email.send({
        to: claimed.guestProfile.email.trim(), subject: WELCOME_SUBJECTS[dto.language], html: this.emailHtml(claimed, dto),
      });
    } catch (error) {
      await this.settle(stayId, attemptId, error instanceof EmailUnconfirmedError ? 'UNCONFIRMED' : 'FAILED');
      throw error;
    }
    const sent = await this.settle(stayId, attemptId, 'SENT');
    return { welcomeEmail: toWelcomeEmailView(sent, this.clock.now()) };
  }

  private settle(stayId: string, attemptId: string, status: 'SENT' | 'FAILED' | 'UNCONFIRMED'): Promise<StayAggregate> {
    return this.stays.updateStay(stayId, (stay) => settleWelcomeEmail(stay, attemptId, status, this.now()));
  }

  private emailHtml(stay: StayAggregate, dto: Greeting): string {
    const checkIn = dayParts(stay.checkInDate ?? stay.checkInTimestamp.slice(0, 10), dto.language);
    const checkOut = dayParts(stay.checkOutDate ?? stay.checkOutTimestamp.slice(0, 10), dto.language);
    return fillTemplate(loadWelcomeTemplate('EMAIL', dto.language), {
      ...this.commonValues(stay, dto),
      CHECK_IN_DAY: checkIn.day, CHECK_IN_YEAR: checkIn.year,
      CHECK_OUT_DAY: checkOut.day, CHECK_OUT_YEAR: checkOut.year,
      NIGHTS_TEXT: nightsText(stay.nights, dto.language),
    }, true);
  }

  private otaText(stay: StayAggregate, dto: Greeting, letter: PreviewWelcomeEmailDto['otaLetter']): string {
    const template = loadWelcomeTemplate(letter === '03' ? 'OTA_03' : 'OTA_04', dto.language);
    return fillTemplate(template, this.commonValues(stay, dto), false);
  }

  private commonValues(stay: StayAggregate, dto: Greeting): Record<string, string> {
    return {
      GREETING: greetingOf({ ...dto, guestName: stay.guestProfile.name }),
      GUEST_APP_URL: `${magicLinkBase()}${stay.guestTokenUuid}`,
    };
  }

  private now(): string {
    return this.clock.now().toISOString();
  }
}
