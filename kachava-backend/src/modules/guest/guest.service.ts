import { Inject, Injectable } from '@nestjs/common';
import {
  OperationalAlert,
  Personalization,
  StayAggregate,
} from '../../domain/models/domain.models';
import {
  SETTINGS_REPOSITORY_PORT,
  SettingsRepositoryPort,
  STAY_REPOSITORY_PORT,
  StayRepositoryPort,
} from '../../domain/ports/repository.ports';
import { assertPetsFitPolicy, normalizeCelebration, normalizePets } from '../../domain/stays/guest-extras';
import {
  CreateBookingDto,
  CreateConciergeMessageDto,
  CreateConciergeRequestDto,
  CreateMidStayCheckInDto,
  GenerateUploadUrlDto,
  UpdateJourneyDto,
  UpdateServiceOrderDto,
  UpdatePersonalizationDto,
} from './dto/guest.dto';
import { GuestAlertFolioHelper } from './guest-alert-folio.helper';
import { GuestBookingService } from './guest-booking.service';
import { GuestConciergeService } from './guest-concierge.service';

@Injectable()
export class GuestService {
  constructor(
    @Inject(STAY_REPOSITORY_PORT)
    private readonly stayRepo: StayRepositoryPort,
    @Inject(SETTINGS_REPOSITORY_PORT)
    private readonly settings: SettingsRepositoryPort,
    private readonly alertFolioHelper: GuestAlertFolioHelper,
    private readonly bookingService: GuestBookingService,
    private readonly conciergeService: GuestConciergeService,
  ) {}

  /** Celebration and pets as normalized; pets must fit the Settings pet policy (when set). */
  private async guestExtras(dto: UpdatePersonalizationDto) {
    const celebration = dto.celebration ? normalizeCelebration(dto.celebration) : undefined;
    const pets = dto.pets ? normalizePets(dto.pets) : undefined;
    if (pets) {
      const policy = (await this.settings.get()).stayPolicies;
      if (policy) assertPetsFitPolicy(pets, policy);
    }
    return { ...(celebration ? { celebration } : {}), ...(pets ? { pets } : {}) };
  }

  /** One 1.2 Preferences step: only the fields it sends change; earlier steps are kept. */
  async updatePersonalization(
    stay: StayAggregate,
    dto: UpdatePersonalizationDto,
  ): Promise<Personalization> {
    const allergies = allergiesPatch(dto);
    const extras = await this.guestExtras(dto);
    const current = stay.personalization;
    return this.stayRepo.updatePersonalization(
      stay.stayId,
      {
        ...definedOnly(withoutExtras(dto)),
        ...allergies,
        ...extras,
        pillowType: dto.pillowType || dto.pillowSelection || current.pillowType,
        pillowSelection: dto.pillowSelection || dto.pillowType || current.pillowSelection,
        villaScent: dto.villaScent || dto.scentProfile || current.villaScent,
        scentProfile: dto.scentProfile || dto.villaScent || current.scentProfile,
        housekeepingCadence: dto.housekeepingCadence ?? current.housekeepingCadence ?? '',
      },
      allergies.allergies || undefined,
      (updated) => this.personalizationAlert(stay, updated, (updated.allergies ?? '').trim()),
    );
  }

  private personalizationAlert(
    stay: StayAggregate,
    updated: Personalization,
    allergiesLabel: string,
  ): OperationalAlert {
    const hasAllergies =
      allergiesLabel.length > 0 && allergiesLabel.toLowerCase() !== 'none';
    const baseSummary = `Pillow: ${updated.pillowType || '—'} · Scent: ${updated.scentProfile || '—'} · Diet: ${updated.dietary || '—'} · Cleaning: ${updated.housekeepingCadence || '—'}`;
    return this.alertFolioHelper.buildAlert(stay, {
      category: 'DIETARY',
      severity: hasAllergies ? 'URGENT' : 'NORMAL',
      title: hasAllergies
        ? `${stay.villaName} Dietary & Allergy Update: ${allergiesLabel}`
        : `${stay.villaName} Stay Preferences Updated (${updated.pillowType || 'Standard'} · ${updated.scentProfile || 'Default'})`,
      summary: hasAllergies
        ? `${baseSummary} · Allergies: ${allergiesLabel} · Notes: ${updated.occasionDetails || '—'}`
        : `${baseSummary} · Notes: ${updated.occasionDetails || '—'}`,
      sourceDocumentPath: `stays/${stay.stayId}`,
      assignedDepartment: 'CULINARY',
    });
  }

  updateJourney(stay: StayAggregate, dto: UpdateJourneyDto) {
    return this.stayRepo.setJourneyMarks(stay.stayId, {
      ...(dto.skippedTaskIds ? { skippedTaskIds: dto.skippedTaskIds } : {}),
      ...(dto.completedTaskIds ? { completedTaskIds: dto.completedTaskIds } : {}),
    });
  }

  updateServiceOrder(stay: StayAggregate, serviceId: string, dto: UpdateServiceOrderDto) {
    return this.bookingService.updateServiceOrder(stay, serviceId, dto.items, {
      substitutionsAllowed: dto.substitutionsAllowed, termsAccepted: dto.termsAccepted, answers: dto.answers,
    });
  }

  createBooking(stay: StayAggregate, dto: CreateBookingDto) {
    return this.bookingService.createBooking(stay, dto);
  }

  createConciergeRequest(stay: StayAggregate, dto: CreateConciergeRequestDto) {
    return this.conciergeService.createConciergeRequest(stay, dto);
  }

  appendConciergeMessage(
    stay: StayAggregate,
    requestId: string,
    dto: CreateConciergeMessageDto,
  ) {
    return this.conciergeService.appendConciergeMessage(stay, requestId, dto);
  }

  generateUploadUrl(stay: StayAggregate, dto: GenerateUploadUrlDto) {
    return this.conciergeService.generateUploadUrl(stay, dto);
  }

  submitMidStayCheckIn(stay: StayAggregate, dto: CreateMidStayCheckInDto) {
    return this.conciergeService.submitMidStayCheckIn(stay, dto);
  }

}

/** Allergies only when the step sends them (list, or the legacy single text). */
function allergiesPatch(dto: UpdatePersonalizationDto): Pick<Personalization, 'dietaryAllergies' | 'allergies'> | Record<string, never> {
  if (dto.dietaryAllergies !== undefined) {
    return { dietaryAllergies: dto.dietaryAllergies, allergies: dto.dietaryAllergies.join(', ').trim() };
  }
  if (dto.allergies !== undefined) {
    return { dietaryAllergies: dto.allergies ? [dto.allergies] : [], allergies: dto.allergies.trim() };
  }
  return {};
}

/** Drops fields the request did not send, so they never overwrite saved answers. */
function definedOnly<T extends object>(value: T): Partial<T> {
  return Object.fromEntries(Object.entries(value).filter(([, v]) => v !== undefined)) as Partial<T>;
}

/** The plain personalization fields (celebration and pets are stored normalized). */
function withoutExtras(dto: UpdatePersonalizationDto): Omit<UpdatePersonalizationDto, 'celebration' | 'pets'> {
  const { celebration: _celebration, pets: _pets, ...rest } = dto;
  return rest;
}
