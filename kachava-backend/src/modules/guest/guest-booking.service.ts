import { Inject, Injectable } from '@nestjs/common';
import * as crypto from 'crypto';
import {
  assertOnePerGuest,
  buildServiceSnapshot,
  assertMixersFit,
  resolveOrderLines,
  ResolvedLine,
} from '../../domain/catalog/catalog-rules';
import { CatalogItem, CatalogService, ServiceSnapshot } from '../../domain/catalog/catalog.models';
import { OrderConsent, OrderConsentAnswers, resolveOrderConsent } from '../../domain/catalog/order-consent';
import { BusinessRuleError, EntityNotFoundError } from '../../domain/domain-errors';
import { answerProblems, answerSummary, AnswerMap, itemTimeProblem } from '../../domain/catalog/service-questions';
import { orderRefId } from '../../domain/stays/open-requests';
import { StayHours, stayHoursProblem } from '../../domain/stays/stay-hours';
import {
  ExperienceBooking,
  FolioSummary,
  LarderOrderItem,
  StayAggregate,
} from '../../domain/models/domain.models';
import {
  SERVICE_ITEM_REPOSITORY_PORT,
  SERVICE_REPOSITORY_PORT,
  ServiceItemRepositoryPort,
  ServiceRepositoryPort,
  SETTINGS_REPOSITORY_PORT,
  SettingsRepositoryPort,
  SlotGuard,
  STAY_REPOSITORY_PORT,
  StayRepositoryPort,
} from '../../domain/ports/repository.ports';
import { CreateBookingDto, LarderCartLineDto } from './dto/guest.dto';

type OrderLineRequest = Pick<LarderCartLineDto, 'itemId' | 'quantity' | 'ozPerPortion'>;
import { TaskAutomation } from '../tasks/task-automation.service';
import { GuestAlertFolioHelper } from './guest-alert-folio.helper';
import { BookingSlotCapacity } from './booking-slot-capacity.service';

const NOT_ASKED: OrderConsent = { substitutionsAllowed: null, termsAcceptedAt: null };

/** Audit actor of guest-originated writes. */
/** 422 for a slot before check-in on the arrival day or from check-out on the departure day. */
function assertWithinStayHours(stay: StayAggregate, when: BookingWhen, hours: StayHours): void {
  const problem = stayHoursProblem(when.date, when.slot, stay, hours);
  if (problem) throw new BusinessRuleError(problem);
}

function guestActor(stay: StayAggregate): string {
  return `guest:${stay.stayId}`;
}

interface OrderableService {
  service: CatalogService;
  items: CatalogItem[];
}

/**
 * Guest orders and bookings. Every name and price comes from the admin-managed catalog and is
 * copied into the stay as a snapshot; unknown services are 404, unavailable ones 422.
 */
@Injectable()
export class GuestBookingService {
  constructor(
    @Inject(STAY_REPOSITORY_PORT)
    private readonly stayRepo: StayRepositoryPort,
    @Inject(SERVICE_REPOSITORY_PORT)
    private readonly services: ServiceRepositoryPort,
    @Inject(SERVICE_ITEM_REPOSITORY_PORT)
    private readonly items: ServiceItemRepositoryPort,
    private readonly alerts: GuestAlertFolioHelper,
    private readonly taskAutomation: TaskAutomation,
    private readonly slots: BookingSlotCapacity,
    @Inject(SETTINGS_REPOSITORY_PORT)
    private readonly settings: SettingsRepositoryPort,
  ) {}

  /** The resort's check-in and check-out times (Settings). */
  private async stayHours(): Promise<StayHours> {
    const { checkInTime, checkOutTime } = await this.settings.get();
    return { checkInTime, checkOutTime };
  }

  /** Replaces the guest's order for ONE ORDER service; other services' orders are kept. */
  async updateServiceOrder(
    stay: StayAggregate,
    serviceId: string,
    requestedLines: OrderLineRequest[],
    answers: OrderConsentAnswers = {},
  ): Promise<{ orders: LarderOrderItem[]; folioSummary: FolioSummary }> {
    const { service, items } = await this.loadService(serviceId);
    if (service.usageType !== 'ORDER') {
      throw new BusinessRuleError(`Service ${service.serviceId} does not take orders`);
    }
    const requested = requestedLines.filter((line) => line.quantity > 0);
    const lines = resolveOrderLines(service, items, requested);
    assertMixersFit(service, lines);
    const now = new Date().toISOString();
    const consent = requested.length > 0 ? resolveOrderConsent(service, answers, now) : NOT_ASKED;
    const questionAnswers = requested.length > 0 ? orderAnswers(service, answers.answers) : {};
    const snapshot = buildServiceSnapshot(service, lines, 1, now);
    const orders = this.toLarderLines(stay, service, lines, snapshot)
      .map((order) => ({ ...order, ...consent, ...questionAnswers }));
    const charge = { title: service.name.en, chargeToFolio: service.pricing.chargeToFolio };
    const result = await this.stayRepo.replaceServiceOrder(stay.stayId, service.serviceId, orders, charge, () => ({
      ...this.alerts.buildAlert(stay, {
        category: 'LARDER',
        severity: 'NORMAL',
        title: `${stay.villaName}: ${service.name.en}`,
        summary: `${orders.length} items requested.`,
        sourceDocumentPath: `stays/${stay.stayId}`,
        assignedDepartment: service.operation.responsibleDepartment,
      }),
      event: 'GUEST_REQUEST',
      targetRef: { type: 'ORDER', id: orderRefId(stay.stayId, service.serviceId) },
    }));
    await this.taskAutomation.forOrder(stay, service, orders.length, guestActor(stay));
    return result;
  }

  async createBooking(stay: StayAggregate, dto: CreateBookingDto): Promise<ExperienceBooking> {
    const { service, items } = await this.loadService(dto.serviceId);
    if (service.usageType === 'ORDER') {
      throw new BusinessRuleError(`Service ${service.serviceId} takes orders, not bookings`);
    }
    // Without a chosen party size (the form hides it) the whole reservation is served: no guest limit.
    const partySize = dto.partySize ?? Math.max(stay.guestsCount, 1);
    this.assertBookable(service, stay, dto.scheduledDate, dto.partySize ?? null);
    assertWithinStayHours(stay, { date: dto.scheduledDate, slot: dto.scheduledTimeSlot }, await this.stayHours());
    await this.slots.assertOpen(service, dto.scheduledDate, dto.scheduledTimeSlot, stay.stayId);
    const guard = this.slots.guardFor(service, dto.scheduledDate, dto.scheduledTimeSlot, stay.stayId);
    const lines = this.bookingLines(service, items, dto, stay.guestsCount);
    const timeProblem = lines[0].item && dto.scheduledTimeSlot ? itemTimeProblem(lines[0].item, dto.scheduledTimeSlot) : null;
    if (timeProblem) throw new BusinessRuleError(timeProblem);
    const metadata = withAnswerSummary(service, partySize, dto.metadata ?? {});
    const now = new Date().toISOString();
    const snapshot = buildServiceSnapshot(service, lines, partySize, now);
    const booking = this.toBooking(stay, service, { ...dto, metadata }, partySize, snapshot, now);
    const created = await this.stayRepo.createBooking(stay.stayId, booking, () => ({
      ...this.alerts.buildAlert(stay, {
        category: 'BOOKING',
        severity: 'NORMAL',
        title: `${stay.villaName}: ${booking.title}`,
        summary: `${booking.scheduledDate} ${booking.scheduledTimeSlot} · ${partySize} guests`.trim(),
        sourceDocumentPath: `stays/${stay.stayId}`,
        assignedDepartment: booking.assignedDepartment,
      }),
      event: 'GUEST_REQUEST',
      targetRef: { type: 'BOOKING', id: booking.bookingId },
    }), guard);
    const saved = await this.confirmIfAutomatic(stay, service, created);
    await this.taskAutomation.forBooking(stay, saved, service, guestActor(stay));
    return saved;
  }

  /** A service that confirms automatically (`availability.autoConfirm`) confirms the booking at once. */
  private async confirmIfAutomatic(
    stay: StayAggregate,
    service: CatalogService,
    booking: ExperienceBooking,
  ): Promise<ExperienceBooking> {
    if (!service.availability.autoConfirm) return booking;
    const at = new Date().toISOString();
    await this.stayRepo.transitionServiceRequest(stay.stayId, { kind: 'BOOKING', id: booking.bookingId }, { action: 'CONFIRM', at });
    return { ...booking, status: 'CONFIRMED', updatedAt: at };
  }

  /** One option, several (one dish per guest) or none (the service itself). */
  private bookingLines(service: CatalogService, items: CatalogItem[], dto: CreateBookingDto, guests: number): ResolvedLine[] {
    if (dto.items?.length) {
      assertOnePerGuest(dto.items, guests);
      return resolveOrderLines(service, items, dto.items);
    }
    if (dto.itemId) return resolveOrderLines(service, items, [{ itemId: dto.itemId, quantity: 1 }]);
    resolveOrderLines(service, items, []);
    return [{ item: null, quantity: 1 }];
  }

  /**
   * A changed booking must still fit: the service exists (404); party size, blocked dates, the
   * stay's dates and a free time slot are checked (422). Returns the slot guard for the write.
   */
  async assertBookingFits(stay: StayAggregate, serviceId: string, when: BookingWhen, partySize: number): Promise<SlotGuard | undefined> {
    const { service } = await this.loadService(serviceId);
    if (service.status !== 'ACTIVE') throw new BusinessRuleError(`Service ${serviceId} is not available`);
    this.assertBookable(service, stay, when.date, partySize);
    assertWithinStayHours(stay, when, await this.stayHours());
    await this.slots.assertOpen(service, when.date, when.slot, stay.stayId);
    return this.slots.guardFor(service, when.date, when.slot, stay.stayId);
  }

  private async loadService(serviceId: string): Promise<OrderableService> {
    const service = await this.services.findById(serviceId);
    if (!service) throw new EntityNotFoundError('Service', serviceId);
    const items = await this.items.list({ serviceId });
    return { service, items };
  }

  /** A null party size was not chosen by the guest, so the service's guest limits do not apply. */
  private assertBookable(service: CatalogService, stay: StayAggregate, date: string, partySize: number | null): void {
    assertWithinStay(stay, date);
    const { minGuests, maxGuests, blockedDates } = service.availability;
    if (partySize !== null && minGuests !== null && partySize < minGuests) {
      throw new BusinessRuleError(`At least ${minGuests} guests are required`);
    }
    if (partySize !== null && maxGuests !== null && partySize > maxGuests) {
      throw new BusinessRuleError(`At most ${maxGuests} guests are allowed`);
    }
    if (blockedDates.includes(date)) throw new BusinessRuleError(`${date} is not available`);
  }

  private toLarderLines(
    stay: StayAggregate,
    service: CatalogService,
    lines: ResolvedLine[],
    snapshot: ServiceSnapshot,
  ): LarderOrderItem[] {
    const now = snapshot.capturedAt;
    return lines.map(({ item }, index) => {
      const line = snapshot.lines[index];
      return {
        orderItemId: `larder_${stay.stayId}_${line.itemId}`,
        stayId: stay.stayId,
        villaId: stay.villaId,
        villaName: stay.villaName,
        guestNames: stay.guestProfile.name,
        serviceId: service.serviceId,
        section: service.section,
        serviceName: structuredClone(service.name),
        catalogItemId: line.itemId ?? '',
        name: line.name.en,
        itemName: line.name,
        category: item?.category ?? '',
        unitPriceUSD: line.unitPriceUSD ?? 0,
        quantity: line.quantity,
        lineTotalUSD: line.lineTotalUSD ?? 0,
        pricingUnit: line.pricingUnit ?? 'ITEM',
        ozPerPortion: line.ozPerPortion ?? null,
        storageType: item?.storage ?? '',
        provisioningStatus: 'Pending',
        assignedStaffId: service.operation.responsibleStaffId,
        assignedStaffName: null,
        assignedDepartment: service.operation.responsibleDepartment,
        assignedAt: null,
        updatedAt: now,
      };
    });
  }

  private toBooking(
    stay: StayAggregate,
    service: CatalogService,
    dto: CreateBookingDto,
    partySize: number,
    snapshot: ServiceSnapshot,
    now: string,
  ): ExperienceBooking {
    const total = snapshot.totalUSD ?? 0;
    return {
      bookingId: `bk_${crypto.randomUUID()}`,
      stayId: stay.stayId,
      villaId: stay.villaId,
      villaName: stay.villaName,
      guestNames: stay.guestProfile.name,
      serviceId: service.serviceId,
      itemId: snapshot.lines[0]?.itemId ?? null,
      section: service.section,
      usageType: service.usageType,
      category: service.category,
      snapshot,
      title: snapshot.lines[0]?.itemId ? `${service.name.en} · ${snapshot.lines[0].name.en}` : service.name.en,
      scheduledDate: dto.scheduledDate,
      scheduledTimeSlot: dto.scheduledTimeSlot ?? '',
      partySize,
      isIncludedWithStay: service.pricing.mode === 'INCLUDED',
      isComplimentary: false,
      originalValuationUSD: total,
      priceChargedUSD: total,
      metadata: dto.metadata ?? {},
      status: 'REQUESTED',
      cancellationReason: '',
      assignedStaffId: service.operation.responsibleStaffId,
      assignedStaffName: null,
      assignedDepartment: service.operation.responsibleDepartment,
      assignedAt: null,
      notifiedAt: null,
      adminNotes: '',
      createdAt: now,
      updatedAt: now,
    };
  }
}

const asAnswerMap = (value: unknown): AnswerMap =>
  value && typeof value === 'object' && !Array.isArray(value) ? (value as AnswerMap) : {};

/**
 * Checks the guest's answers to the service questions (422 with every problem) and stores a
 * staff-readable `answerSummary` next to them. Services without questions keep metadata as sent.
 */
function withAnswerSummary(service: CatalogService, partySize: number, metadata: Record<string, unknown>) {
  const questions = service.questions ?? [];
  if (questions.length === 0) return metadata;
  const answers = asAnswerMap(metadata.answers);
  const guestAnswers = Array.isArray(metadata.guestAnswers) ? metadata.guestAnswers.map(asAnswerMap) : [];
  const problems = answerProblems(questions, partySize, answers, guestAnswers);
  if (problems.length > 0) throw new BusinessRuleError('Invalid answers', problems);
  return { ...metadata, answers, guestAnswers, answerSummary: answerSummary(questions, answers, guestAnswers) };
}

/**
 * An order's answers to the service questions (booking-level only), validated like a booking's
 * (422 with every problem) and copied on every line with their staff summary.
 */
function orderAnswers(service: CatalogService, raw: Record<string, unknown> | undefined) {
  if ((service.questions ?? []).length === 0) return {};
  const questions = (service.questions ?? []).filter((question) => !question.perGuest);
  const answers = asAnswerMap(raw);
  const problems = answerProblems(questions, 1, answers, []);
  if (problems.length > 0) throw new BusinessRuleError('Invalid answers', problems);
  return { answers, answerSummary: answerSummary(questions, answers, []) };
}

/** The date and time slot a booking asks for. */
export interface BookingWhen {
  date: string;
  slot: string | undefined;
}

/** Guests book only from their arrival day through their departure day (422 otherwise). */
function assertWithinStay(stay: StayAggregate, date: string): void {
  const { checkInDate, checkOutDate } = stay;
  if ((checkInDate && date < checkInDate) || (checkOutDate && date > checkOutDate)) {
    throw new BusinessRuleError(`${date} is not during your stay (${checkInDate ?? '…'} to ${checkOutDate ?? '…'})`);
  }
}
