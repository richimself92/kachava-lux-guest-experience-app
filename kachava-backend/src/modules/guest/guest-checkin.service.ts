import { Inject, Injectable } from '@nestjs/common';
import { BusinessRuleError } from '../../domain/domain-errors';
import { AlertCategory, OperationalAlert, StayAggregate } from '../../domain/models/domain.models';
import { ResortSettings } from '../../domain/models/resort-config.models';
import { CLOCK_PORT, ClockPort } from '../../domain/ports/clock.port';
import {
  SETTINGS_REPOSITORY_PORT,
  SettingsRepositoryPort,
  SignedPhotoUpload,
  STAY_REPOSITORY_PORT,
  STORAGE_SIGNER_PORT,
  StayRepositoryPort,
  StorageSignerPort,
  VILLA_REPOSITORY_PORT,
  VillaRepositoryPort,
} from '../../domain/ports/repository.ports';
import {
  applyDigitalCheckIn,
  assertCheckInWindow,
  checkInOutcome,
  IDENTITY_UPLOAD_FOLDER,
  isIdentityDocumentPath,
  requestExpressCheckOut,
  signReleaseWaiver,
} from '../../domain/stays/digital-checkin';
import { resortDate } from '../../domain/time/zoned-time';
import { DigitalCheckInDto, GenerateUploadUrlDto, ReleaseWaiverDto } from './dto/guest.dto';
import { GuestAlertFolioHelper } from './guest-alert-folio.helper';

/** Upper bound of open stays read to find another guest still in the villa. */
const OPEN_STAY_LIMIT = 200;

const CHECK_IN_SUMMARY: Record<string, string> = {
  CHECKED_IN: 'Checked in: the villa was clean and available.',
  VILLA_PREPARING: 'Pre-Check-In Complete · Villa Preparing: finalize at the villa welcome.',
  AWAITING_ARRIVAL: 'Pre-Check-In Complete: arriving on the check-in day.',
};

/**
 * Digital villa check-in, release waiver and express check-out. Each guest move commits with its
 * Command Center alert in one stay transaction (the realtime interceptor then signals the change).
 */
@Injectable()
export class GuestCheckInService {
  constructor(
    @Inject(STAY_REPOSITORY_PORT) private readonly stays: StayRepositoryPort,
    @Inject(VILLA_REPOSITORY_PORT) private readonly villas: VillaRepositoryPort,
    @Inject(SETTINGS_REPOSITORY_PORT) private readonly settings: SettingsRepositoryPort,
    @Inject(STORAGE_SIGNER_PORT) private readonly signer: StorageSignerPort,
    @Inject(CLOCK_PORT) private readonly clock: ClockPort,
    private readonly alerts: GuestAlertFolioHelper,
  ) {}

  /** Signed PUT for the passport / ID photo (422 when ID upload is off). */
  async identityUploadUrl(stay: StayAggregate, dto: GenerateUploadUrlDto): Promise<SignedPhotoUpload> {
    const settings = await this.settings.get();
    if (!settings.allowGuestIdUpload) throw new BusinessRuleError('ID upload is not enabled');
    return this.signer.generateSignedPutUrl({
      stayId: stay.stayId,
      requestId: IDENTITY_UPLOAD_FOLDER,
      fileName: dto.fileName,
      contentType: dto.contentType,
      fileSizeBytes: dto.fileSizeBytes,
    });
  }

  async checkIn(stay: StayAggregate, dto: DigitalCheckInDto): Promise<StayAggregate> {
    const settings = await this.settings.get();
    const today = resortDate(this.clock.now(), settings.timeZone);
    assertCheckInWindow(stay, today, settings);
    if (!dto.guestConfirmedDetails) throw new BusinessRuleError('Confirm your stay details to check in');
    const idDocumentStoragePath = this.identityPath(stay, dto.idDocumentStoragePath, settings);
    const outcome = checkInOutcome({
      today,
      checkInDate: stay.checkInDate ?? today,
      requiresCleanVilla: settings.autoCheckInRequiresCleanVilla,
      villa: await this.villas.findById(stay.villaId),
      villaHasOtherGuest: await this.villaHasOtherGuest(stay),
    });
    const at = this.clock.now().toISOString();
    return this.stays.updateStay(stay.stayId, (current) => {
      assertCheckInWindow(current, today, settings);
      return applyDigitalCheckIn(current, { at, outcome, guestConfirmedDetails: true, idDocumentStoragePath });
    }, (next) => this.alert(next, 'CHECKIN', 'digital check-in', CHECK_IN_SUMMARY[outcome]));
  }

  async signWaiver(stay: StayAggregate, dto: ReleaseWaiverDto): Promise<StayAggregate> {
    const settings = await this.settings.get();
    const at = this.clock.now().toISOString();
    return this.stays.updateStay(
      stay.stayId,
      (current) => signReleaseWaiver(current, dto.fullName, at, settings),
      (next) => this.alert(next, 'CHECKIN', 'release waiver signed', `Signed by ${next.releaseWaiver?.signedByName}`),
    );
  }

  async expressCheckOut(stay: StayAggregate): Promise<StayAggregate> {
    const settings = await this.settings.get();
    const today = resortDate(this.clock.now(), settings.timeZone);
    const at = this.clock.now().toISOString();
    return this.stays.updateStay(
      stay.stayId,
      (current) => requestExpressCheckOut(current, today, at, settings),
      (next) => this.alert(next, 'CHECKOUT', 'express check-out requested', 'Review the folio and check the villa out.'),
    );
  }

  private identityPath(stay: StayAggregate, path: string | undefined, settings: ResortSettings): string | null {
    if (!path) return null;
    if (!settings.allowGuestIdUpload) throw new BusinessRuleError('ID upload is not enabled');
    if (!isIdentityDocumentPath(stay.stayId, path)) {
      throw new BusinessRuleError("idDocumentStoragePath must come from this stay's ID upload-url");
    }
    return path.startsWith('/') ? path : `/${path}`;
  }

  /** Another stay of the same villa still in house (e.g. a late departure). */
  private async villaHasOtherGuest(stay: StayAggregate): Promise<boolean> {
    const open = await this.stays.listOpenStays(OPEN_STAY_LIMIT);
    return open.some((s) => s.villaId === stay.villaId && s.stayId !== stay.stayId && s.status === 'ACTIVE_STAY');
  }

  private alert(stay: StayAggregate, category: AlertCategory, what: string, summary: string): OperationalAlert {
    return {
      ...this.alerts.buildAlert(stay, {
        category,
        severity: 'NORMAL',
        title: `${stay.villaName}: ${what}`,
        summary,
        sourceDocumentPath: `stays/${stay.stayId}`,
        assignedDepartment: 'CONCIERGE',
      }),
      event: 'GUEST_REQUEST',
      targetRef: { type: 'STAY', id: stay.stayId },
    };
  }
}
