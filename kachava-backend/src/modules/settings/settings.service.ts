import { Inject, Injectable } from '@nestjs/common';
import { BusinessRuleError } from '../../domain/domain-errors';
import { ResortSettings } from '../../domain/models/resort-config.models';
import { PmsSettingsView } from '../../domain/pms/pms.models';
import { PMS_RESERVATIONS_PORT, PmsReservationsPort } from '../../domain/ports/pms.ports';
import {
  SETTINGS_REPOSITORY_PORT,
  SettingsRepositoryPort,
} from '../../domain/ports/repository.ports';
import { definedFields } from '../../common/validation/patch';
import { UpdateSettingsDto } from './settings.dto';

/** Wire shape: `pms` also says whether the Cloudbeds API key is present. */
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

  /** Shallow merge; `pms` merges only `autoSync` / `intervalMinutes` into the stored block. */
  async update(dto: UpdateSettingsDto, actor: string): Promise<ResortSettingsView> {
    if (dto.airports) assertUniqueAirports(dto.airports.map((a) => a.code));
    const { pms: pmsPatch, ...rest } = dto;
    const patch = definedFields(rest) as Partial<ResortSettings>;
    if (dto.airports) {
      patch.airports = dto.airports.map((a) => ({ ...a, isActive: a.isActive ?? true }));
    }
    const updated = await this.settings.update((current) => ({
      ...current,
      ...patch,
      pms: { ...current.pms, ...definedFields({ ...pmsPatch }) },
      updatedAt: new Date().toISOString(),
      updatedBy: actor,
    }));
    return this.toView(updated);
  }

  private toView(settings: ResortSettings): ResortSettingsView {
    return { ...settings, pms: { ...settings.pms, configured: this.pms.isConfigured() } };
  }
}

function assertUniqueAirports(codes: string[]): void {
  const duplicates = codes.filter((code, index) => codes.indexOf(code) !== index);
  if (duplicates.length > 0) {
    throw new BusinessRuleError('Airport codes must be unique', duplicates.map((c) => `${c} is repeated`));
  }
}
