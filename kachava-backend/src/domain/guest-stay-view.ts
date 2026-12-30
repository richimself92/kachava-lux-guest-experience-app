import { GuestCheckInSettings, Villa } from './models/resort-config.models';
import { ImageUrlResolver, withImageUrl } from './catalog/catalog-rules';
import { heroImageOf } from './villas/villa-policy';
import { toGuestEntitlementViews } from './stays/package-entitlements';
import { experienceModeOf, stayReservationSource } from './stays/reservation-source';
import {
  ConciergeMessage,
  ConciergeRequest,
  ExperienceBooking,
  FlightTransfer,
  FolioItem,
  FolioSummary,
  GuestProfile,
  HostInfo,
  LarderOrderItem,
  MidStayFeedback,
  Personalization,
  StayAggregate,
  VillaAccess,
} from './models/domain.models';
import { messagePhotoPath } from './conversations/conversation-rules';

/** Label a new stay shows until staff assign a Resort Host. */
export const UNASSIGNED_HOST_LABEL = 'HOST ADMIN';

/**
 * A staff name as the guest may read it: the placeholder host and staff logins (emails) read
 * empty, and the guest app shows "Resort Host" instead.
 */
export function guestFacingName(name: string | null | undefined): string {
  const value = (name ?? '').trim();
  if (!value || value === UNASSIGNED_HOST_LABEL || value.includes('@')) return '';
  return value;
}

function toGuestHostView(host: HostInfo) {
  const view = pick(host, HOST_KEYS);
  return {
    ...view,
    name: guestFacingName(view.name),
    shortName: guestFacingName(view.shortName),
    role: guestFacingName(view.role),
  };
}

/**
 * ADR-007 guest-safe projection. Every list below is an explicit ALLOW-list: a field added to the
 * stay model stays hidden from guests until it is added here on purpose (with a test).
 * Never listed: guest token / magic link, `lastNameNormalized`, internal notes (`notes`,
 * `adminNotes`, `adminDispatchNotes`), staff ids/phones/emails, `approvedByStaffId`,
 * `photoStoragePath`, audit timestamps of the stay, and any operational/staff-only data.
 */
const STAY_KEYS = [
  'status', 'villaName', 'suiteName', 'stayDatesLabel', 'checkInDate', 'checkOutDate', 'nights', 'guestsCount',
  'selectedSignaturePrivilege', 'adultsCount', 'childrenUnder3Count', 'reservationCode',
] as const satisfies ReadonlyArray<keyof StayAggregate>;
const GUEST_PROFILE_KEYS = ['name', 'partner', 'celebration', 'folioCard'] as const satisfies ReadonlyArray<keyof GuestProfile>;
/** Resident host: display name, role label and photo only. */
const HOST_KEYS = ['name', 'shortName', 'role', 'avatarUrl'] as const satisfies ReadonlyArray<keyof HostInfo>;
const VILLA_ACCESS_KEYS = ['digitalKeyStatus', 'wifiSsid', 'wifiPasscode'] as const satisfies ReadonlyArray<keyof VillaAccess>;
const TRANSFER_KEYS = [
  'arrivalDate', 'arrivalAirport', 'airline', 'flightNumber', 'arrivalTime', 'terminal',
  'estimatedLanding', 'partySize', 'luggageCount', 'luggageChecked', 'luggageCarryOn', 'status',
  'assignedDriver', 'vehicleModel', 'meetingPoint',
] as const satisfies ReadonlyArray<keyof FlightTransfer>;
const PERSONALIZATION_KEYS = [
  'currentStep', 'tripPurpose', 'occasionDetails', 'selectedInterests', 'dietary',
  'dietaryAllergies', 'allergies', 'villaScent', 'scentProfile', 'pillowType', 'pillowSelection',
  'temperatureCurve', 'lightingRhythm', 'housekeepingCadence', 'commChannel', 'celebration', 'pets',
] as const satisfies ReadonlyArray<keyof Personalization>;
const LARDER_KEYS = [
  'orderItemId', 'serviceId', 'catalogItemId', 'name', 'itemName', 'category', 'unitPriceUSD', 'quantity', 'lineTotalUSD',
  'pricingUnit', 'ozPerPortion', 'substitutionsAllowed', 'termsAcceptedAt', 'provisioningStatus', 'createdAt', 'updatedAt',
] as const satisfies ReadonlyArray<keyof LarderOrderItem>;
const BOOKING_KEYS = [
  'bookingId', 'serviceId', 'itemId', 'section', 'usageType', 'category', 'snapshot', 'title', 'scheduledDate',
  'scheduledTimeSlot', 'partySize', 'isIncludedWithStay', 'isComplimentary', 'originalValuationUSD',
  'priceChargedUSD', 'status', 'cancellationReason', 'createdAt', 'updatedAt',
] as const satisfies ReadonlyArray<keyof ExperienceBooking>;
const CONCIERGE_KEYS = [
  'requestId', 'type', 'category', 'title', 'timeLabel', 'location', 'status', 'currentStep',
  'details', 'isCompleted', 'createdAt', 'updatedAt',
] as const satisfies ReadonlyArray<keyof ConciergeRequest>;
const MESSAGE_KEYS = ['sender', 'senderName', 'text', 'sentAt'] as const satisfies ReadonlyArray<keyof ConciergeMessage>;
const FOLIO_ITEM_KEYS = [
  'folioItemId', 'displayOrder', 'title', 'subtitle', 'category', 'badgeLabel', 'isComplimentary',
  'originalValuationUSD', 'chargedAmountUSD', 'status',
] as const satisfies ReadonlyArray<keyof FolioItem>;
const FOLIO_SUMMARY_KEYS = [
  'complimentarySavingsUSD', 'incidentalsSubtotalUSD', 'ecologicalLevyUSD', 'finalSettledTotalUSD',
  'paymentStatus', 'isCheckedOut', 'checkedOutAt',
] as const satisfies ReadonlyArray<keyof FolioSummary>;
const FEEDBACK_KEYS = [
  'feedbackId', 'dayOfStay', 'rating', 'selectedSentiment', 'selectedAspects',
  'housekeepingPreferences', 'note', 'createdAt',
] as const satisfies ReadonlyArray<keyof MidStayFeedback>;

/** Copies only `keys` (skipping absent ones) as a detached value. */
function pick<T extends object, K extends keyof T>(source: T, keys: readonly K[]): Pick<T, K> {
  const view = {} as Pick<T, K>;
  for (const key of keys) {
    if (source?.[key] !== undefined) view[key] = structuredClone(source[key]);
  }
  return view;
}

export type GuestTransferView = Pick<FlightTransfer, (typeof TRANSFER_KEYS)[number]>;
export type GuestBookingView = Pick<ExperienceBooking, (typeof BOOKING_KEYS)[number]> & {
  answers: Record<string, unknown>;
};
export type GuestLarderOrderView = Pick<LarderOrderItem, (typeof LARDER_KEYS)[number]>;
export type GuestFolioSummaryView = Pick<FolioSummary, (typeof FOLIO_SUMMARY_KEYS)[number]>;
/** Read URL of a private photo (signed by the caller); null when it cannot be shown. */
export type PhotoUrlResolver = (storagePath: string) => string | null;
const NO_PHOTO_URLS: PhotoUrlResolver = () => null;

export type GuestMessageView = Pick<ConciergeMessage, (typeof MESSAGE_KEYS)[number]> & { photoUrl: string | null };
export type GuestConciergeRequestView = Pick<ConciergeRequest, (typeof CONCIERGE_KEYS)[number]> & {
  messages: GuestMessageView[];
};
export interface GuestFolioView {
  folioSummary: GuestFolioSummaryView;
  folioItems: Array<Pick<FolioItem, (typeof FOLIO_ITEM_KEYS)[number]>>;
}

export function toGuestTransferView(transfer: FlightTransfer): GuestTransferView {
  const view = pick(transfer, TRANSFER_KEYS);
  view.assignedDriver = transfer.assignedDriver || transfer.assignedStaffName || '';
  return view;
}

/** The guest's own answers to the service questions (e.g. the bedroom of a pillow); never the staff summary. */
export function toGuestBookingView(booking: ExperienceBooking): GuestBookingView {
  const answers = booking.metadata?.answers;
  const own = answers && typeof answers === 'object' && !Array.isArray(answers) ? structuredClone(answers) : {};
  return { ...pick(booking, BOOKING_KEYS), answers: own as Record<string, unknown> };
}

/** Lines stored before weight pricing read as ITEM without ounces. */
export function toGuestLarderOrderView(order: LarderOrderItem): GuestLarderOrderView {
  return { pricingUnit: 'ITEM', ozPerPortion: null, substitutionsAllowed: null, termsAcceptedAt: null, ...pick(order, LARDER_KEYS) };
}

/** Messages carry `photoUrl` (never the storage path) so the guest sees photos in the thread. */
export function toGuestConciergeRequestView(
  request: ConciergeRequest,
  photoUrlOf: PhotoUrlResolver = NO_PHOTO_URLS,
): GuestConciergeRequestView {
  return {
    ...pick(request, CONCIERGE_KEYS),
    messages: (request.messages ?? []).map((m, index) => {
      const path = messagePhotoPath(request, index);
      const message = pick(m, MESSAGE_KEYS);
      const senderName = m.sender === 'GUEST' ? message.senderName : guestFacingName(message.senderName);
      return { ...message, senderName, photoUrl: path ? photoUrlOf(path) : null };
    }),
  };
}

/** Every private photo path the guest views of `requests` show. */
export function guestPhotoPaths(requests: ConciergeRequest[]): string[] {
  const paths = requests.flatMap((request) =>
    (request.messages ?? []).map((_, index) => messagePhotoPath(request, index)),
  );
  return [...new Set(paths.filter((path): path is string => Boolean(path)))];
}

export function toGuestFolioSummaryView(summary: FolioSummary): GuestFolioSummaryView {
  return pick(summary, FOLIO_SUMMARY_KEYS);
}

export function toGuestFolioView(folio: { folioSummary: FolioSummary; folioItems: FolioItem[] }): GuestFolioView {
  return {
    folioSummary: toGuestFolioSummaryView(folio.folioSummary),
    folioItems: folio.folioItems.map((item) => pick(item, FOLIO_ITEM_KEYS)),
  };
}

export function toGuestFeedbackView(feedback: MidStayFeedback) {
  return pick(feedback, FEEDBACK_KEYS);
}

export function toGuestPersonalizationView(personalization: Personalization) {
  return pick(personalization, PERSONALIZATION_KEYS);
}

/**
 * The villa assigned can change until the guest arrives: before arrival the guest sees neither its
 * number (villaName) nor its Wi-Fi, only the villa category.
 */
const PRE_ARRIVAL_ACCESS_KEYS = ['digitalKeyStatus'] as const satisfies ReadonlyArray<keyof VillaAccess>;
const beforeArrival = (stay: StayAggregate): boolean => stay.status === 'PRE_ARRIVAL';

/** The only shape of a stay that guest routes may return. */
export function toGuestStayView(stay: StayAggregate, photoUrlOf: PhotoUrlResolver = NO_PHOTO_URLS) {
  return {
    ...pick(stay, STAY_KEYS),
    ...(beforeArrival(stay) ? { villaName: '' } : {}),
    digitalCheckIn: toCheckInStatusView(stay),
    releaseWaiver: toWaiverView(stay),
    selfCheckOutRequestedAt: stay.selfCheckOutRequestedAt ?? null,
    ratePlan: stay.ratePlan ?? 'STANDARD',
    /** ADR-015: the source and the experience it opens (no OTA or agency name reaches the guest). */
    reservationSource: stayReservationSource(stay).source,
    experienceMode: experienceModeOf(stayReservationSource(stay).source),
    /** Service ids only (no names): the guest app badges catalog services by id. */
    packageEntitlements: toGuestEntitlementViews(stay.packageEntitlements ?? []),
    skippedTaskIds: [...(stay.skippedTaskIds ?? [])],
    completedTaskIds: [...(stay.completedTaskIds ?? [])],
    guestProfile: pick(stay.guestProfile, GUEST_PROFILE_KEYS),
    hostInfo: toGuestHostView(stay.hostInfo),
    villaAccess: pick(stay.villaAccess, beforeArrival(stay) ? PRE_ARRIVAL_ACCESS_KEYS : VILLA_ACCESS_KEYS),
    flightTransfer: toGuestTransferView(stay.flightTransfer),
    personalization: toGuestPersonalizationView(stay.personalization),
    larderOrders: stay.larderOrders.map(toGuestLarderOrderView),
    experienceBookings: stay.experienceBookings.map(toGuestBookingView),
    conciergeRequests: stay.conciergeRequests.map((request) => toGuestConciergeRequestView(request, photoUrlOf)),
    midstayFeedback: stay.midstayFeedback.map(toGuestFeedbackView),
    ...toGuestFolioView(stay),
  };
}

export type GuestStayView = ReturnType<typeof toGuestStayView>;

/** What the guest sees of the villa: category, hero photo (public URL), highlights and residence facts. */
export function toGuestVillaView(villa: Villa | null, urlOf: ImageUrlResolver) {
  if (!villa) return null;
  return {
    category: villa.category ?? '',
    heroImage: withImageUrl(heroImageOf(villa.heroImage), urlOf),
    highlights: villa.highlights ? structuredClone(villa.highlights) : null,
    bedrooms: villa.bedrooms ?? null,
    bathrooms: villa.bathrooms ?? null,
    areaSqFt: villa.areaSqFt ?? null,
  };
}

export type GuestVillaView = ReturnType<typeof toGuestVillaView>;

/** Digital check-in without the private ID path (guest and admin views): only whether one was uploaded. */
/** Guest-safe check-in status: no storage paths and no passport data, only how many registered. */
export function toCheckInStatusView(stay: StayAggregate) {
  const { idDocumentStoragePath, partyGuests, ...rest } = stay.digitalCheckIn ?? { status: 'NOT_STARTED' as const };
  return {
    ...structuredClone(rest),
    idDocumentUploaded: !!idDocumentStoragePath,
    partyGuestsCount: partyGuests?.length ?? 0,
  };
}

export function toWaiverView(stay: StayAggregate) {
  return structuredClone(stay.releaseWaiver ?? { signed: false });
}

/** What the guest app needs to offer check-in, the waiver and express check-out (no staff options). */
export function toCheckInOptionsView(stay: StayAggregate, settings: GuestCheckInSettings) {
  return {
    allowGuestIdUpload: settings.allowGuestIdUpload,
    requireReleaseWaiver: settings.requireReleaseWaiver,
    releaseWaiverText: structuredClone(settings.releaseWaiverText),
    allowSelfCheckOut: settings.allowSelfCheckOut,
  };
}

export type GuestCheckInOptionsView = ReturnType<typeof toCheckInOptionsView>;
