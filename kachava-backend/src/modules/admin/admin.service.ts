import { newStaySource, ratePlanOfSource } from '../../domain/stays/reservation-source';
import { resolveRealtimeAdminChannel } from '../../common/config/realtime-channels';
import { Inject, Injectable, NotFoundException, UnauthorizedException } from '@nestjs/common';
import * as crypto from 'crypto';
import {
  buildAdminServiceStaff,
  isSilentLoginEnabled,
  resolveAdminServiceEmail,
} from '../../common/config/admin-identity';
import { guestPortalBaseUrl } from '../../common/config/guest-portal';
import { auditActorOf } from '../../common/decorators/auth.decorators';
import { SecurityTokenService } from '../../common/services/security-token.service';
import { BusinessRuleError, EntityNotFoundError } from '../../domain/domain-errors';
import { OperationalAlert, StaffMember, StayAggregate, StayRecord } from '../../domain/models/domain.models';
import {
  STAY_REPOSITORY_PORT,
  StayRepositoryPort,
  VILLA_REPOSITORY_PORT,
  VillaRepositoryPort,
} from '../../domain/ports/repository.ports';
import { StayPmsLink } from '../../domain/pms/pms.models';
import { Villa } from '../../domain/models/resort-config.models';
import { assertOccupancy } from '../../domain/villas/villa-policy';
import { VillaAvailabilityService } from '../villas/villa-availability.service';
import { buildNewStay, partyOf } from './new-stay.builder';
import { StayPackageService } from './stay-package.service';
import { AdminLoginDto, CreateReservationDto } from './dto/admin.dto';

export interface ReservationOrigin {
  /** Set when the stay comes from a Cloudbeds reservation (the check-in may already be past). */
  pms?: StayPmsLink;
}

@Injectable()
export class AdminService {
  constructor(
    @Inject(STAY_REPOSITORY_PORT) private readonly stayRepo: StayRepositoryPort,
    @Inject(VILLA_REPOSITORY_PORT) private readonly villaRepo: VillaRepositoryPort,
    private readonly securityTokenService: SecurityTokenService,
    private readonly availability: VillaAvailabilityService,
    private readonly packages: StayPackageService,
  ) {}

  /**
   * Silent admin login (plan rule 5): only the technical identity configured in
   * `ADMIN_SERVICE_EMAIL` receives a HOST_ADMIN session. No staff document is required and
   * any other email (or a missing configuration) is rejected.
   */
  loginStaff(dto: AdminLoginDto): { token: string; staff: StaffMember; realtime: { adminChannel: string } } {
    const configured = resolveAdminServiceEmail();
    if (!isSilentLoginEnabled() || !configured || dto.email.trim().toLowerCase() !== configured) {
      throw new UnauthorizedException('Invalid staff credentials.');
    }
    const staff = buildAdminServiceStaff(configured);
    const realtime = { adminChannel: resolveRealtimeAdminChannel() };
    return { token: this.securityTokenService.issueStaffToken(staff), staff, realtime };
  }

  /**
   * The new stay and its NEW_RESERVATION notification commit together. A Cloudbeds assign passes
   * `pms` (stored on the stay) and may start in the past; capacity and overlap rules still apply.
   */
  async createReservation(
    dto: CreateReservationDto,
    staff: StaffMember,
    origin: ReservationOrigin = {},
  ): Promise<{ stay: StayAggregate; magicLinkUrl: string }> {
    const villa = await this.villaRepo.findById(dto.villaId);
    if (!villa) throw new EntityNotFoundError('Villa', dto.villaId);
    if (!villa.isActive) throw new BusinessRuleError(`Villa ${villa.name} is inactive`);
    assertPartyFits(villa, dto);
    await this.availability.assertVillaFree(villa, dto, { allowPastCheckIn: !!origin.pms });
    const newUuid = crypto.randomUUID();
    const magicLinkUrl = `${guestPortalBaseUrl()}/?guestId=${newUuid}`;
    const newStay = buildNewStay(dto, villa, {
      stayId: `stay_${crypto.randomUUID()}`,
      guestTokenUuid: newUuid,
      magicLinkUrl,
      now: new Date().toISOString(),
    });
    if (origin.pms) newStay.pms = { ...origin.pms };
    // A Cloudbeds assign carries the PMS address (a relay for OTA guests), which staff did not type.
    else if (newStay.guestProfile.email.trim()) newStay.guestProfile.emailSetByStaff = true;
    newStay.source = newStaySource(dto, origin.pms ? { linked: true, origin: origin.pms.origin ?? null } : undefined);
    newStay.ratePlan = ratePlanOfSource(newStay.source.source);
    newStay.packageEntitlements = await this.packages.entitlementsFor(newStay.source.source, newStay.nights);
    const created = await this.stayRepo.createStay(newStay, newReservationAlert(newStay, staff));
    return { stay: created, magicLinkUrl };
  }

  async regenerateStayToken(
    stayId: string,
  ): Promise<{ stayId: string; guestTokenUuid: string; magicLinkUrl: string }> {
    await this.requireStay(stayId);
    const newUuid = crypto.randomUUID();
    const updated: StayRecord = await this.stayRepo.updateStayToken(stayId, newUuid);
    return {
      stayId: updated.stayId,
      guestTokenUuid: updated.guestTokenUuid,
      magicLinkUrl: `${guestPortalBaseUrl()}/?guestId=${newUuid}`,
    };
  }

  private async requireStay(stayId: string): Promise<StayAggregate> {
    const existing = await this.stayRepo.findByStayId(stayId);
    if (!existing) throw new NotFoundException(`Stay ${stayId} not found.`);
    return existing;
  }
}

function newReservationAlert(stay: StayAggregate, staff: StaffMember): OperationalAlert {
  return {
    alertId: `alt_${crypto.randomUUID()}`,
    stayId: stay.stayId,
    villaId: stay.villaId,
    villaName: stay.villaName,
    guestNames: stay.guestProfile.name,
    category: 'RESERVATION',
    severity: 'NORMAL',
    title: `${stay.villaName}: new reservation`,
    summary: `${stay.guestProfile.name} · ${stay.checkInDate} – ${stay.checkOutDate} · by ${auditActorOf(staff)}`,
    sourceDocumentPath: `stays/${stay.stayId}`,
    assignedDepartment: null,
    isAcknowledged: false,
    acknowledgedByStaffId: null,
    acknowledgedAt: null,
    createdAt: stay.createdAt,
    targetRef: { type: 'STAY', id: stay.stayId },
    event: 'NEW_RESERVATION',
  };
}

/** The adult/infant split is checked against the villa policy; a bare guest count against capacity. */
function assertPartyFits(villa: Villa, dto: CreateReservationDto): void {
  const party = partyOf(dto);
  if (party) {
    assertOccupancy(villa, { adults: party.adultsCount, childrenUnder3: party.childrenUnder3Count });
  } else if (dto.guestsCount && dto.guestsCount > villa.capacity) {
    throw new BusinessRuleError(`${villa.name} hosts at most ${villa.capacity} guests`);
  }
}
