import { Inject, Injectable } from '@nestjs/common';
import { magicLinkBase } from '../../common/config/guest-portal';
import { ListQuery, PaginatedResult, toListQuery } from '../../common/listing/list-query';
import { definedFields } from '../../common/validation/patch';
import { BusinessRuleError, EntityNotFoundError } from '../../domain/domain-errors';
import { toWelcomeEmailView } from '../../domain/email/welcome-email';
import { StayAggregate } from '../../domain/models/domain.models';
import { CLOCK_PORT, ClockPort } from '../../domain/ports/clock.port';
import {
  STAY_REPOSITORY_PORT,
  StayDateField,
  StayRepositoryPort,
  STORAGE_SIGNER_PORT,
  StorageSignerPort,
  TRIP_REPOSITORY_PORT,
  TripRepositoryPort,
  VILLA_REPOSITORY_PORT,
  VillaRepositoryPort,
} from '../../domain/ports/repository.ports';
import {
  buildStayFolio,
  GuestProfileView,
  GuestRow,
  ReservationRow,
  StayDetail,
  StayFolio,
  toGuestProfileView,
  toGuestRow,
  toReservationRow,
  toStayDetail,
} from '../../domain/stays/stay-admin-views';
import { applyStayAdminPatch, StayAdminPatch, transitionStay } from '../../domain/stays/stay-transitions';
import { isFinalTripStatus } from '../../domain/trips/trip.models';
import { assertOccupancy } from '../../domain/villas/villa-policy';
import { StayPackageService } from '../admin/stay-package.service';
import { StayListQueryDto } from '../admin/dto/admin.dto';
import { UpdateReservationDto } from './reservation.dto';
import {
  ratePlanOfSource, sourceFromRatePlan, staffSource, stayReservationSource, StaySourceInput,
} from '../../domain/stays/reservation-source';
import { RatePlan } from '../../domain/catalog/catalog.models';

type SourceChange = Partial<StaySourceInput> & { ratePlan?: RatePlan };

/** `checkIn` / `checkOut` order (and range) the list; `checkInDate` is kept as an alias. */
export const RESERVATION_LIST_SPEC = {
  sortable: ['checkIn', 'checkOut', 'checkInDate'],
  defaultSort: { field: 'checkIn', direction: 'asc' as const },
};
const DATE_FIELDS: Record<string, StayDateField> = {
  checkIn: 'checkInDate',
  checkInDate: 'checkInDate',
  checkOut: 'checkOutDate',
};

/**
 * Reservations and Guests (plan v2): Firestore-paged stays (filters, guest-name keyword search,
 * date order and `count()`), detail, staff edits/status moves, folio and the guest profile.
 */
@Injectable()
export class ReservationsService {
  constructor(
    @Inject(STAY_REPOSITORY_PORT) private readonly stays: StayRepositoryPort,
    @Inject(TRIP_REPOSITORY_PORT) private readonly trips: TripRepositoryPort,
    @Inject(CLOCK_PORT) private readonly clock: ClockPort,
    @Inject(VILLA_REPOSITORY_PORT) private readonly villas: VillaRepositoryPort,
    private readonly packages: StayPackageService,
    @Inject(STORAGE_SIGNER_PORT) private readonly signer: StorageSignerPort,
  ) {}

  async list(dto: StayListQueryDto): Promise<PaginatedResult<ReservationRow>> {
    const page = await this.page(dto, toListQuery(dto, RESERVATION_LIST_SPEC));
    const base = magicLinkBase();
    return new PaginatedResult(page.data.map((stay) => toReservationRow(stay, base)), page.meta);
  }

  async get(stayId: string): Promise<StayDetail> {
    return this.detail(await this.require(stayId));
  }

  /**
   * Signed read URL of a registered guest's passport photo (HOST_ADMIN route): [guestIndex] 0 is
   * the lead guest. 404 when that guest uploaded none.
   */
  async idDocumentUrl(stayId: string, guestIndex = 0): Promise<{ url: string; expiresAt: string | null }> {
    const checkIn = (await this.require(stayId)).digitalCheckIn;
    const party = checkIn?.partyGuests;
    // Stays checked in before party registration only kept the lead guest's ID photo.
    const path = party ? party[guestIndex]?.passportPhotoPath : guestIndex === 0 ? checkIn?.idDocumentStoragePath : null;
    if (!path) throw new EntityNotFoundError('ID document', stayId);
    const signed = await this.signer.generateSignedGetUrl(path);
    return { url: signed.downloadUrl ?? '', expiresAt: signed.expiresAt ?? null };
  }

  /** The detail plus the villa's housekeeping status (CLEAN, DIRTY, IN_PROGRESS). */
  /** Adds the villa housekeeping and the name of each included service (staff read "Yacht · 0 of 1"). */
  private async detail(stay: StayAggregate): Promise<StayDetail> {
    const villa = await this.villas.findById(stay.villaId);
    const detail = toStayDetail(stay, magicLinkBase());
    const names = detail.packageEntitlements.length > 0 ? await this.packages.serviceNames() : new Map();
    const packageEntitlements = detail.packageEntitlements.map((e) => ({ ...e, serviceName: names.get(e.serviceId) ?? null }));
    return {
      ...detail, packageEntitlements, villaHousekeepingStatus: villa?.housekeepingStatus ?? null,
      welcomeEmail: toWelcomeEmailView(stay, this.clock.now()),
    };
  }

  /** Field edits apply first, then the optional status move; both commit in one transaction. */
  async update(stayId: string, dto: UpdateReservationDto, actor: string): Promise<StayDetail> {
    const { action, reason, ...fields } = definedFields(dto);
    const patch = await this.withPackage(stayId, fields as UpdateReservationDto);
    const hasFields = Object.keys(patch).length > 0;
    if (!hasFields && !action) throw new BusinessRuleError('Nothing to update');
    const at = this.clock.now().toISOString();
    const updated = await this.stays.updateStay(stayId, (current) => {
      const edited = hasFields ? applyStayAdminPatch(current, patch, at) : current;
      return action ? transitionStay(edited, { action, reason }, actor, at) : edited;
    });
    return this.detail(updated);
  }

  /**
   * Checks a new party against the villa; a new reservation source (or legacy rate plan) gets that
   * source's entitlements, and a staff override replaces the stay's list (usage is kept either way).
   */
  private async withPackage(stayId: string, fields: UpdateReservationDto): Promise<StayAdminPatch> {
    const { source, otaChannel, agencyName, ratePlan, packageEntitlements: override, ...rest } = fields;
    const patch: StayAdminPatch = rest;
    const touchesParty = rest.adultsCount !== undefined || rest.childrenUnder3Count !== undefined;
    const touchesSource = !!source || !!ratePlan || otaChannel !== undefined || agencyName !== undefined;
    if (!touchesParty && !touchesSource && !override) return patch;
    const stay = await this.require(stayId);
    if (touchesParty) await this.assertPartyFits(stay, rest);
    if (touchesSource) Object.assign(patch, await this.sourcePatch(stay, { source, otaChannel, agencyName, ratePlan }));
    if (override) patch.packageEntitlements = await this.packages.staffEntitlements(override);
    return patch;
  }

  /** Choosing a source (or plan) rebuilds the entitlements; only renaming the agency or OTA keeps overrides. */
  private async sourcePatch(stay: StayAggregate, input: SourceChange): Promise<StayAdminPatch> {
    const current = stayReservationSource(stay);
    const next = input.source || !input.ratePlan
      ? staffSource({ ...input, source: input.source ?? current.source })
      : sourceFromRatePlan(input.ratePlan);
    const patch: StayAdminPatch = { source: next, ratePlan: ratePlanOfSource(next.source) };
    if (!input.source && !input.ratePlan) return patch;
    return { ...patch, packageEntitlements: await this.packages.entitlementsFor(next.source, stay.nights) };
  }

  private async assertPartyFits(stay: StayAggregate, patch: StayAdminPatch): Promise<void> {
    const villa = await this.villas.findById(stay.villaId);
    if (!villa) throw new EntityNotFoundError('Villa', stay.villaId);
    assertOccupancy(villa, {
      adults: patch.adultsCount ?? stay.adultsCount ?? stay.guestsCount,
      childrenUnder3: patch.childrenUnder3Count ?? stay.childrenUnder3Count ?? 0,
    });
  }

  async folio(stayId: string): Promise<StayFolio> {
    const stay = await this.require(stayId);
    return buildStayFolio(stay, await this.trips.listForStay(stayId));
  }

  /** One row per stay; open trips are read for the page's stays only. */
  async listGuests(dto: StayListQueryDto): Promise<PaginatedResult<GuestRow>> {
    const page = await this.page(dto, toListQuery(dto, RESERVATION_LIST_SPEC));
    const trips = await this.trips.listForStays(page.data.map((stay) => stay.stayId));
    const openTrips = new Map<string, number>();
    for (const trip of trips) {
      if (!isFinalTripStatus(trip.status)) openTrips.set(trip.stayId, (openTrips.get(trip.stayId) ?? 0) + 1);
    }
    return new PaginatedResult(page.data.map((stay) => toGuestRow(stay, openTrips.get(stay.stayId) ?? 0)), page.meta);
  }

  async guestProfile(stayId: string): Promise<GuestProfileView> {
    const stay = await this.require(stayId);
    return toGuestProfileView(stay, await this.trips.listForStay(stayId));
  }

  private page(dto: StayListQueryDto, query: ListQuery): Promise<PaginatedResult<StayAggregate>> {
    if (dto.from && dto.to && dto.from > dto.to) throw new BusinessRuleError('from must not be after to');
    return this.stays.pageStays({
      dateField: DATE_FIELDS[query.sort.field],
      status: dto.status,
      villaId: dto.villaId,
      origin: dto.origin,
      source: dto.source,
      from: dto.from,
      to: dto.to,
      q: query.q,
      page: query.page,
      pageSize: query.pageSize,
      direction: query.sort.direction,
    });
  }

  private async require(stayId: string): Promise<StayAggregate> {
    const stay = await this.stays.findByStayId(stayId);
    if (!stay) throw new EntityNotFoundError('Stay', stayId);
    return stay;
  }
}
