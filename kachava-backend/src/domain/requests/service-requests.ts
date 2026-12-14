import { LocalizedText, PricingUnit, ServiceSection, ServiceSnapshot } from '../catalog/catalog.models';
import { ExperienceBooking, LarderOrderItem, StayAggregate } from '../models/domain.models';
import { orderRefId } from '../stays/open-requests';
import { resortWallTime } from '../time/zoned-time';

/**
 * Section request queues (Experiences, Dining, Wellness): one entry per guest booking and one per
 * order (the lines of one service). Entries are a read projection of the stay, rewritten in the
 * same transaction as the stay, so the queue is paged by indexed Firestore queries.
 * The status vocabulary is the one the guest sees: Received, Confirmed, Preparing, Done, Cancelled.
 */
export const REQUEST_STATUSES = ['RECEIVED', 'CONFIRMED', 'PREPARING', 'DONE', 'CANCELLED'] as const;
export type RequestStatus = (typeof REQUEST_STATUSES)[number];
/** Status filter values: one status, or every request still to be handled. */
export const REQUEST_STATUS_FILTERS = [...REQUEST_STATUSES, 'OPEN'] as const;
export type RequestStatusFilter = (typeof REQUEST_STATUS_FILTERS)[number];
export type RequestKind = 'BOOKING' | 'ORDER';
/** What the guest asked for: an order, a booking or a preference choice. */
export const REQUEST_USAGE_TYPES = ['ORDER', 'BOOKING', 'PREFERENCE'] as const;
export type RequestUsageType = (typeof REQUEST_USAGE_TYPES)[number];
/** Inbox order: 0 = new (needs action), 1 = in progress, 2 = closed. */
export type RequestRank = 0 | 1 | 2;

export function requestRank(status: RequestStatus): RequestRank {
  if (status === 'RECEIVED') return 0;
  return isOpenRequestStatus(status) ? 1 : 2;
}

/** The guest's notes, then the summary of their answers to the service questions. */
function noteOf(metadata: Record<string, unknown> | undefined): string {
  const text = (value: unknown) => (typeof value === 'string' ? value.trim() : '');
  return [text(metadata?.notes), text(metadata?.answerSummary)].filter(Boolean).join('\n');
}

export interface ServiceRequestLine {
  name: LocalizedText;
  quantity: number;
  /** OZ lines: `quantity` portions of `ozPerPortion` ounces, `unitPriceUSD` per ounce. */
  pricingUnit: PricingUnit;
  ozPerPortion: number | null;
  unitPriceUSD: number | null;
  lineTotalUSD: number | null;
}

function snapshotRequestLine(line: ServiceSnapshot['lines'][number]): ServiceRequestLine {
  return {
    name: structuredClone(line.name),
    quantity: line.quantity,
    pricingUnit: line.pricingUnit ?? 'ITEM',
    ozPerPortion: line.ozPerPortion ?? null,
    unitPriceUSD: line.unitPriceUSD,
    lineTotalUSD: line.lineTotalUSD,
  };
}

function orderRequestLine(line: LarderOrderItem): ServiceRequestLine {
  return {
    name: structuredClone(line.itemName ?? { en: line.name, es: line.name }),
    quantity: line.quantity,
    pricingUnit: line.pricingUnit ?? 'ITEM',
    ozPerPortion: line.ozPerPortion ?? null,
    unitPriceUSD: line.unitPriceUSD,
    lineTotalUSD: line.lineTotalUSD,
  };
}

export interface ServiceRequestEntry {
  /** The booking id, or `orderRefId(stayId, serviceId)` for an order. */
  requestId: string;
  kind: RequestKind;
  usageType: RequestUsageType;
  stayId: string;
  villaId: string;
  villaName: string;
  guestName: string;
  serviceId: string;
  serviceName: LocalizedText;
  /** Null for older order lines stored without their section. */
  section: ServiceSection | null;
  /** Resort wall time (YYYY-MM-DDTHH:mm): the booked slot, or when the order was placed. */
  at: string;
  /** Party size of a booking; total units of an order. */
  quantity: number;
  status: RequestStatus;
  open: boolean;
  /** See [RequestRank]; the inbox sorts by rank, then by when it was asked. */
  rank: RequestRank;
  /** The guest's own words (booking notes); empty when none. */
  notes: string;
  lines: ServiceRequestLine[];
  totalUSD: number | null;
  /** Orders only: the guest's substitution answer and when the terms were accepted (null = not asked). */
  substitutionsAllowed: boolean | null;
  termsAcceptedAt: string | null;
  cancellationReason: string | null;
  createdAt: string;
  updatedAt: string;
}

const CLOSED: readonly RequestStatus[] = ['DONE', 'CANCELLED'];

export function isOpenRequestStatus(status: RequestStatus): boolean {
  return !CLOSED.includes(status);
}

export function bookingRequestStatus(status: ExperienceBooking['status']): RequestStatus {
  switch (status) {
    case 'CONFIRMED':
      return 'CONFIRMED';
    case 'IN_PREPARATION':
      return 'PREPARING';
    case 'COMPLETED':
      return 'DONE';
    case 'CANCELLED':
      return 'CANCELLED';
    default:
      return 'RECEIVED';
  }
}

/** Order statuses are free text on older lines; the same words the guest portal reads. */
export function orderRequestStatus(provisioningStatus: string): RequestStatus {
  const s = (provisioningStatus ?? '').toLowerCase();
  if (s.includes('cancel')) return 'CANCELLED';
  if (['deliver', 'complete', 'stocked', 'done'].some((w) => s.includes(w))) return 'DONE';
  if (['progress', 'prepar', 'provision'].some((w) => s.includes(w))) return 'PREPARING';
  if (s.includes('confirm') || s.includes('assign')) return 'CONFIRMED';
  return 'RECEIVED';
}

/** The wall time of an instant, or its UTC minutes when the resort zone is not configured. */
function wallTimeOf(instantIso: string, timeZone: string | null): string {
  return timeZone ? resortWallTime(new Date(instantIso), timeZone) : instantIso.slice(0, 16);
}

function bookingEntry(stay: StayAggregate, b: ExperienceBooking): ServiceRequestEntry {
  const status = bookingRequestStatus(b.status);
  return {
    requestId: b.bookingId,
    kind: 'BOOKING',
    usageType: b.usageType === 'PREFERENCE' ? 'PREFERENCE' : 'BOOKING',
    stayId: stay.stayId,
    villaId: stay.villaId,
    villaName: stay.villaName,
    guestName: stay.guestProfile?.name ?? b.guestNames,
    serviceId: b.serviceId,
    serviceName: structuredClone(b.snapshot?.serviceName ?? { en: b.title, es: b.title }),
    section: b.section ?? b.snapshot?.section ?? null,
    at: `${b.scheduledDate}T${b.scheduledTimeSlot || '00:00'}`,
    quantity: b.partySize,
    status,
    open: isOpenRequestStatus(status),
    rank: requestRank(status),
    notes: noteOf(b.metadata),
    lines: (b.snapshot?.lines ?? []).map(snapshotRequestLine),
    totalUSD: b.snapshot?.totalUSD ?? b.priceChargedUSD,
    substitutionsAllowed: null,
    termsAcceptedAt: null,
    cancellationReason: status === 'CANCELLED' ? b.cancellationReason || null : null,
    createdAt: b.createdAt,
    updatedAt: b.updatedAt ?? b.createdAt,
  };
}

/** One order = the lines of one service; its status is the first open line's (else the first). */
function orderEntry(stay: StayAggregate, lines: LarderOrderItem[], timeZone: string | null): ServiceRequestEntry {
  const [first] = lines;
  const statuses = lines.map((l) => orderRequestStatus(l.provisioningStatus));
  const status = statuses.find(isOpenRequestStatus) ?? statuses[0];
  const placedAt = lines.map((l) => l.createdAt ?? l.updatedAt).sort()[0];
  const updatedAt = lines.map((l) => l.updatedAt).sort().reverse()[0];
  return {
    requestId: orderRefId(stay.stayId, first.serviceId),
    kind: 'ORDER',
    usageType: 'ORDER',
    stayId: stay.stayId,
    villaId: stay.villaId,
    villaName: stay.villaName,
    guestName: stay.guestProfile?.name ?? first.guestNames,
    serviceId: first.serviceId,
    serviceName: structuredClone(first.serviceName ?? { en: first.name, es: first.name }),
    section: first.section ?? null,
    at: wallTimeOf(placedAt, timeZone),
    quantity: lines.reduce((sum, l) => sum + l.quantity, 0),
    status,
    open: isOpenRequestStatus(status),
    rank: requestRank(status),
    notes: first.answerSummary ?? '',
    lines: lines.map(orderRequestLine),
    totalUSD: Math.round(lines.reduce((sum, l) => sum + l.lineTotalUSD, 0) * 100) / 100,
    substitutionsAllowed: first.substitutionsAllowed ?? null,
    termsAcceptedAt: first.termsAcceptedAt ?? null,
    cancellationReason: status === 'CANCELLED' ? first.cancellationReason || null : null,
    createdAt: placedAt,
    updatedAt,
  };
}

type StoredRequestLine = Pick<ServiceRequestLine, 'name' | 'quantity'> & Partial<ServiceRequestLine>;

/** Index entries written before weight pricing and order consent read with neutral defaults. */
export function withRequestEntryDefaults(stored: ServiceRequestEntry): ServiceRequestEntry {
  return {
    ...stored,
    lines: (stored.lines ?? []).map((line: StoredRequestLine) => ({
      ...line,
      pricingUnit: line.pricingUnit ?? 'ITEM',
      ozPerPortion: line.ozPerPortion ?? null,
      unitPriceUSD: line.unitPriceUSD ?? null,
      lineTotalUSD: line.lineTotalUSD ?? null,
    })),
    substitutionsAllowed: stored.substitutionsAllowed ?? null,
    termsAcceptedAt: stored.termsAcceptedAt ?? null,
  };
}

/** Every booking and order of the stay as queue entries (orders need the zone for their time). */
export function projectServiceRequests(stay: StayAggregate, timeZone: string | null): ServiceRequestEntry[] {
  const byService = new Map<string, LarderOrderItem[]>();
  for (const line of stay.larderOrders ?? []) {
    byService.set(line.serviceId, [...(byService.get(line.serviceId) ?? []), line]);
  }
  return [
    ...(stay.experienceBookings ?? []).map((b) => bookingEntry(stay, b)),
    ...Array.from(byService.values()).map((lines) => orderEntry(stay, lines, timeZone)),
  ];
}
