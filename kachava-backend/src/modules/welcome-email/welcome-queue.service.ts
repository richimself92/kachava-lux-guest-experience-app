import { Inject, Injectable } from '@nestjs/common';
import { applyWelcomeMark, toWelcomeQueueRow, WelcomeMark, WelcomeMarkCommand, WelcomeQueueRow } from '../../domain/email/welcome-approval';
import { CLOCK_PORT, ClockPort } from '../../domain/ports/clock.port';
import {
  SETTINGS_REPOSITORY_PORT, SettingsRepositoryPort, STAY_REPOSITORY_PORT, StayRepositoryPort,
} from '../../domain/ports/repository.ports';
import { OfficeHoursView, officeHoursView } from '../../domain/time/office-hours';

/** Open stays one queue read covers (earliest arrivals first). */
const OPEN_STAY_LIMIT = 200;

export interface WelcomeQueue {
  officeHours: OfficeHoursView | null;
  rows: WelcomeQueueRow[];
}

/** "Welcome emails": upcoming stays whose guest still has to be welcomed, and the marks staff leave on them. */
@Injectable()
export class WelcomeQueueService {
  constructor(
    @Inject(STAY_REPOSITORY_PORT) private readonly stays: StayRepositoryPort,
    @Inject(SETTINGS_REPOSITORY_PORT) private readonly settings: SettingsRepositoryPort,
    @Inject(CLOCK_PORT) private readonly clock: ClockPort,
  ) {}

  /** By check-in, as `listOpenStays` returns them. */
  async list(): Promise<WelcomeQueue> {
    const [open, settings] = await Promise.all([this.stays.listOpenStays(OPEN_STAY_LIMIT), this.settings.get()]);
    const now = this.clock.now();
    const rows = open.map((stay) => toWelcomeQueueRow(stay, now)).filter((row): row is WelcomeQueueRow => row !== null);
    return { officeHours: officeHoursView(settings, now), rows };
  }

  async mark(stayId: string, command: WelcomeMarkCommand, actor: string): Promise<{ welcomeMark: WelcomeMark | null }> {
    const at = this.clock.now().toISOString();
    const stay = await this.stays.updateStay(stayId, (current) => applyWelcomeMark(current, command, actor, at));
    return { welcomeMark: stay.welcomeMark ?? null };
  }
}
