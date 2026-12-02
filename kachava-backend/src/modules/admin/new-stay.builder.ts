import {
  FlightTransfer,
  FolioSummary,
  GuestProfile,
  HostInfo,
  Personalization,
  StayAggregate,
  VillaAccess,
} from '../../domain/models/domain.models';
import { Villa } from '../../domain/models/resort-config.models';
import { newStayRealtimeChannelId } from '../../domain/realtime/realtime-signal';
import { UNASSIGNED_HOST_LABEL } from '../../domain/stays/stay-admin-views';
import { normalizedLastName, stayDateFields } from '../../domain/stays/stay-dates';
import { CreateReservationDto } from './dto/admin.dto';

export interface NewStayIdentity {
  stayId: string;
  guestTokenUuid: string;
  magicLinkUrl: string;
  now: string;
}

/** Unified operations role label shown to guests until a specific host is assigned. */
const UNIFIED_HOST_ROLE = UNASSIGNED_HOST_LABEL;

export { nightsBetween } from '../../domain/stays/stay-dates';

/**
 * Builds a brand-new, empty stay aggregate from the reservation request and its villa.
 * Nothing is copied from templates: unknown values stay empty, zero or "not requested".
 * Dates are ISO calendar dates (validated by the DTO; checkOut after checkIn by the service).
 */
export function buildNewStay(dto: CreateReservationDto, villa: Villa, identity: NewStayIdentity): StayAggregate {
  const celebration = dto.occasion || dto.celebration || '';
  const party = partyOf(dto);
  const guestsCount = party ? party.adultsCount + party.childrenUnder3Count : dto.guestsCount ?? 0;
  return {
    stayId: identity.stayId, guestTokenUuid: identity.guestTokenUuid,
    magicLinkUrl: identity.magicLinkUrl, status: 'PRE_ARRIVAL', realtimeChannelId: newStayRealtimeChannelId(),
    villaId: villa.villaId, villaName: villa.name, suiteName: villa.category, sqft: '',
    ...stayDateFields(dto.checkIn, dto.checkOut), guestsCount, selectedSignaturePrivilege: 'massage',
    guestProfile: buildGuestProfile(dto, celebration), hostInfo: emptyHostInfo(),
    villaAccess: buildVillaAccess(dto, villa), flightTransfer: emptyTransfer(guestsCount),
    personalization: emptyPersonalization(celebration, identity.now),
    folioSummary: emptyFolioSummary(),
    folioItems: [], larderOrders: [], experienceBookings: [], conciergeRequests: [], midstayFeedback: [],
    internalNotes: '', statusHistory: [], cancellationReason: null,
    ratePlan: dto.ratePlan ?? 'STANDARD', ...(party ?? {}), reservationCode: dto.reservationCode?.trim() || null,
    packageEntitlements: [],
    createdAt: identity.now, updatedAt: identity.now,
  };
}

/** The adult / infant split when staff gave it (adults required, infants default to 0). */
export function partyOf(dto: Pick<CreateReservationDto, 'adultsCount' | 'childrenUnder3Count'>) {
  if (dto.adultsCount === undefined) return null;
  return { adultsCount: dto.adultsCount, childrenUnder3Count: dto.childrenUnder3Count ?? 0 };
}

function buildGuestProfile(dto: CreateReservationDto, celebration: string): GuestProfile {
  return {
    name: dto.guestName, lastNameNormalized: normalizedLastName(dto.guestName), partner: dto.partnerName || '',
    celebration, folioCard: '', dietaryProfile: '', allergies: '', inVillaBar: '',
    communicationPref: '', phone: dto.phone || '', email: dto.email || '', avatarUrl: '',
    language: dto.language || null,
  };
}

function emptyHostInfo(): HostInfo {
  return {
    staffId: '', name: UNIFIED_HOST_ROLE, shortName: UNIFIED_HOST_ROLE, role: UNIFIED_HOST_ROLE,
    avatarUrl: '', whatsappPhone: '', isOnline: false,
  };
}

function buildVillaAccess(dto: CreateReservationDto, villa: Villa): VillaAccess {
  return {
    digitalKeyStatus: 'INACTIVE', wifiSsid: dto.wifiSsid?.trim() || villa.wifi.ssid,
    wifiPasscode: dto.wifiPasscode?.trim() || villa.wifi.password, climateTempF: 0, plungePoolTempF: 0,
    humidityPercent: 0, emergencyContact: '',
  };
}

function emptyTransfer(partySize: number): FlightTransfer {
  return {
    arrivalDate: '', arrivalAirport: '', airline: '', flightNumber: '', arrivalTime: '',
    terminal: '', estimatedLanding: '', partySize, luggageCount: 0, luggageChecked: 0,
    luggageCarryOn: 0, notes: '', status: 'Not Requested', assignedStaffId: '',
    assignedStaffName: '', assignedDriver: '', assignedDepartment: 'TRANSPORT', notifiedAt: null,
    driverRole: '', driverPhone: '', driverAvatarUrl: '', vehicleModel: '', fleetNumber: '',
    meetingPoint: '', departureFlightNumber: '', departureRoute: '', departureTimeLabel: '',
    lateCheckoutRequested: false, adminDispatchNotes: '',
  };
}

function emptyPersonalization(tripPurpose: string, now: string): Personalization {
  return {
    currentStep: 1, tripPurpose, occasionDetails: '', selectedInterests: [], dietary: '',
    dietaryAllergies: [], allergies: '', villaScent: '', scentProfile: '', pillowType: '',
    pillowSelection: '', temperatureCurve: '', lightingRhythm: '', housekeepingCadence: '',
    commChannel: '', updatedAt: now,
  };
}

function emptyFolioSummary(): FolioSummary {
  return {
    complimentarySavingsUSD: 0, incidentalsSubtotalUSD: 0, ecologicalLevyUSD: 0,
    finalSettledTotalUSD: 0, paymentStatus: 'PRE_AUTHORIZED', isCheckedOut: false,
    checkedOutAt: null, approvedByStaffId: null,
  };
}
