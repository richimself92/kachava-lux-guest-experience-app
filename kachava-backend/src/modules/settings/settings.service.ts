import { BadRequestException, Inject, Injectable } from '@nestjs/common';
import { pmsSchedulerEveryMinutes } from '../../common/config/pms-scheduler';
import { BusinessRuleError } from '../../domain/domain-errors';
import { ResortSettings } from '../../domain/models/resort-config.models';
import { normalizeAgencyRule, normalizeVpoRule, PmsSettingsView } from '../../domain/pms/pms.models';
import { PMS_RESERVATIONS_PORT, PmsReservationsPort } from '../../domain/ports/pms.ports';
import {
  SETTINGS_REPOSITORY_PORT,
  SettingsRepositoryPort,
} from '../../domain/ports/repository.ports';
import { definedFields } from '../../common/validation/patch';
import { normalizePortalContent } from '../../domain/portal/portal-content';
import { OfficeHours } from '../../domain/time/office-hours';
import { UpdateSettingsDto } from './settings.dto';

/** Wire shape: `pms` also says whether the Cloudbeds API key is present and how often the Scheduler checks. */
export type ResortSettingsView = Omit<ResortSettings, 'pms'> & { pms: PmsSettingsView };

@Injectable()
export class SettingsService {
  constructor(
    @Inject(SETTINGS_REPOSITORY_PORT) private readonly settings: SettingsRepositoryPort,
    @Inject(PMS_RESERVATIONS_PORT) private readonly pms: PmsReservationsPort,
  ) {}

  async get(): Promise<ResortSettingsView> {
    return this.toView(await this.settings.get());
  }

  /**
   * Shallow merge; `pms` merges only `autoSync` / `intervalMinutes` / `vpoRule` / `agencyRule` into the stored block
   * (400 when the interval is shorter than the Scheduler check).
   */
  async update(dto: UpdateSettingsDto, actor: string): Promise<ResortSettingsView> {
    if (dto.airports) assertUniqueAirports(dto.airports.map((a) => a.code));
    assertIntervalNotBelowCheck(dto.pms?.intervalMinutes);
    assertOfficeHoursInOrder(dto.officeHours);
    const { pms: pmsPatch, ...rest } = dto;
    const patch = definedFields(rest) as Partial<ResortSettings>;
    if (dto.airports) {
      patch.airports = dto.airports.map((a) => ({ ...a, isActive: a.isActive ?? true }));
    }
    if (dto.portalContent) patch.portalContent = normalizePortalContent(dto.portalContent);
    if (dto.releaseWaiverText) {
      patch.releaseWaiverText = { en: dto.releaseWaiverText.en?.trim() ?? '', es: dto.releaseWaiverText.es?.trim() ?? '' };
    }
    const updated = await this.settings.update((current) => ({
      ...current,
      ...patch,
      pms: { ...current.pms, ...definedFields({
        ...pmsPatch,
        vpoRule: pmsPatch?.vpoRule && normalizeVpoRule(pmsPatch.vpoRule),
        agencyRule: pmsPatch?.agencyRule && normalizeAgencyRule(pmsPatch.agencyRule),
      }) },
      updatedAt: new Date().toISOString(),
      updatedBy: actor,
    }));
    return this.toView(updated);
  }

  private toView(settings: ResortSettings): ResortSettingsView {
    const checkEveryMinutes = pmsSchedulerEveryMinutes();
    const { vpoRateIds: _internal, vpoRule, agencyRule, ...pms } = settings.pms;
    return {
      ...settings,
      pms: {
        ...pms, vpoRule: normalizeVpoRule(vpoRule), agencyRule: normalizeAgencyRule(agencyRule),
        configured: this.pms.isConfigured(), checkEveryMinutes,
      },
    };
  }
}

/** Syncing more often than the Scheduler calls is impossible, so it is not accepted. */
function assertIntervalNotBelowCheck(intervalMinutes: number | undefined): void {
  const checkEveryMinutes = pmsSchedulerEveryMinutes();
  if (intervalMinutes === undefined || intervalMinutes >= checkEveryMinutes) return;
  throw new BadRequestException(
    `pms.intervalMinutes must be at least ${checkEveryMinutes} (the scheduler checks every ${checkEveryMinutes} minutes)`,
  );
}

function assertOfficeHoursInOrder(hours: OfficeHours | undefined): void {
  if (hours && hours.start >= hours.end) throw new BusinessRuleError('Office hours must start before they end');
}

function assertUniqueAirports(codes: string[]): void {
  const duplicates = codes.filter((code, index) => codes.indexOf(code) !== index);
  if (duplicates.length > 0) {
    throw new BusinessRuleError('Airport codes must be unique', duplicates.map((c) => `${c} is repeated`));
  }
}
