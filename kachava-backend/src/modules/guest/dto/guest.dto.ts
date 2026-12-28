import { Type } from 'class-transformer';
import {
  ArrayMaxSize,
  IsArray,
  IsInt,
  IsNotEmpty,
  IsNumber,
  IsObject,
  IsBoolean,
  IsIn,
  IsOptional,
  IsString,
  Matches,
  Max,
  MaxLength,
  Min,
  ValidateIf,
  ValidateNested,
} from 'class-validator';
import {
  ISO_DATE_PATTERN,
  LARDER_LINES_MAX,
  LONG_TEXT_MAX,
  MaxJsonBytes,
  METADATA_MAX_BYTES,
  SHORT_TEXT_MAX,
  STRING_LIST_MAX,
  TIME_OF_DAY_PATTERN,
  URL_MAX,
} from '../../../common/validation/field-limits';
import { PORTION_OZ_MAX, PORTION_OZ_MIN } from '../../../domain/catalog/item-rules';
import {
  CELEBRATION_TYPES,
  CelebrationType,
  GUEST_PET_SPECIES,
  PetSpecies,
} from '../../../domain/stays/guest-extras';

export class CelebrationDto {
  @IsIn(CELEBRATION_TYPES)
  type!: CelebrationType;

  @IsOptional()
  @ValidateIf((_, value) => value !== null && value !== '')
  @Matches(ISO_DATE_PATTERN, { message: 'celebration.date must be an ISO date (YYYY-MM-DD)' })
  date?: string | null;

  @IsOptional() @IsString() @MaxLength(SHORT_TEXT_MAX)
  honoree?: string;

  @IsOptional() @IsString() @MaxLength(LONG_TEXT_MAX)
  note?: string;
}

export class PetDto {
  @IsIn(GUEST_PET_SPECIES, { message: 'species must be DOG: the resort accepts dogs only' })
  species!: PetSpecies;

  @IsString() @MaxLength(SHORT_TEXT_MAX)
  name!: string;

  @IsNumber() @Min(0) @Max(300)
  weightLbs!: number;
}

export class PetsDto {
  @IsBoolean()
  travelling!: boolean;

  @IsOptional() @IsArray() @ArrayMaxSize(10) @ValidateNested({ each: true }) @Type(() => PetDto)
  pets?: PetDto[];

  @IsOptional() @IsString() @MaxLength(LONG_TEXT_MAX)
  note?: string;
}

export class UpdatePersonalizationDto {
  @IsOptional() @ValidateNested() @Type(() => CelebrationDto)
  celebration?: CelebrationDto;

  @IsOptional() @ValidateNested() @Type(() => PetsDto)
  pets?: PetsDto;

  @IsOptional()
  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  tripPurpose?: string;

  @IsOptional()
  @IsString()
  @MaxLength(LONG_TEXT_MAX)
  occasionDetails?: string;

  @IsOptional()
  @IsArray()
  @IsString({ each: true })
  @ArrayMaxSize(STRING_LIST_MAX)
  @MaxLength(SHORT_TEXT_MAX, { each: true })
  selectedInterests?: string[];

  @IsOptional()
  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  dietary?: string;

  @IsOptional()
  @IsArray()
  @IsString({ each: true })
  @ArrayMaxSize(STRING_LIST_MAX)
  @MaxLength(SHORT_TEXT_MAX, { each: true })
  dietaryAllergies?: string[];

  @IsOptional()
  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  allergies?: string;

  @IsOptional()
  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  villaScent?: string;

  @IsOptional()
  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  scentProfile?: string;

  @IsOptional()
  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  pillowType?: string;

  @IsOptional()
  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  pillowSelection?: string;

  @IsOptional()
  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  temperatureCurve?: string;

  @IsOptional()
  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  lightingRhythm?: string;

  @IsOptional()
  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  housekeepingCadence?: string;

  @IsOptional()
  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  commChannel?: string;
}

export class LarderCartLineDto {
  @IsString()
  @IsNotEmpty()
  @MaxLength(SHORT_TEXT_MAX)
  itemId!: string;

  @IsInt()
  @Min(0)
  @Max(20)
  quantity!: number;

  /** Ounces per portion; required for OZ items, absent for ITEM items (checked against the item). */
  @IsOptional()
  @IsInt()
  @Min(PORTION_OZ_MIN)
  @Max(PORTION_OZ_MAX)
  ozPerPortion?: number;
}

/** `PUT /stays/:guestUuid/orders/:serviceId`: the guest's whole order for that ORDER service. */
export class UpdateServiceOrderDto {
  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => LarderCartLineDto)
  @ArrayMaxSize(LARDER_LINES_MAX)
  items!: LarderCartLineDto[];

  /** Required (true/false) when the service asks about substitutions; ignored otherwise. */
  @IsOptional()
  @IsBoolean()
  substitutionsAllowed?: boolean;

  /** Must be true when the service has terms & conditions; ignored otherwise. */
  @IsOptional()
  @IsBoolean()
  termsAccepted?: boolean;

  /** Answers to the service questions (substitution preference, special requests...). */
  @IsOptional()
  @IsObject()
  @MaxJsonBytes(METADATA_MAX_BYTES)
  answers?: Record<string, unknown>;
}

/** Journey task ids such as `1:core:flight` or `2:section:DINING`. */
export const JOURNEY_TASK_ID_PATTERN = /^[A-Za-z0-9:_.-]{1,100}$/;
export const JOURNEY_MARKS_MAX = 60;

/** Replaces the lists that are sent (an absent list is kept). */
export class UpdateJourneyDto {
  @IsOptional()
  @IsArray()
  @ArrayMaxSize(JOURNEY_MARKS_MAX)
  @Matches(JOURNEY_TASK_ID_PATTERN, { each: true, message: 'skippedTaskIds must be journey task ids' })
  skippedTaskIds?: string[];

  @IsOptional()
  @IsArray()
  @ArrayMaxSize(JOURNEY_MARKS_MAX)
  @Matches(JOURNEY_TASK_ID_PATTERN, { each: true, message: 'completedTaskIds must be journey task ids' })
  completedTaskIds?: string[];
}

/** Guest change of a REQUESTED booking; at least one field is required. */
export class ChangeBookingDto {
  @IsOptional()
  @Matches(ISO_DATE_PATTERN, { message: 'scheduledDate must be an ISO date (YYYY-MM-DD)' })
  scheduledDate?: string;

  @IsOptional()
  @Matches(TIME_OF_DAY_PATTERN, { message: 'scheduledTimeSlot must be HH:mm' })
  scheduledTimeSlot?: string;

  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(50)
  partySize?: number;
}

/** Books a catalog service (optionally one of its items); price comes from the catalog only. */
export class CreateBookingDto {
  @IsString()
  @IsNotEmpty()
  @MaxLength(SHORT_TEXT_MAX)
  serviceId!: string;

  @IsOptional()
  @IsString()
  @IsNotEmpty()
  @MaxLength(SHORT_TEXT_MAX)
  itemId?: string;

  @Matches(ISO_DATE_PATTERN, { message: 'scheduledDate must be an ISO date (YYYY-MM-DD)' })
  scheduledDate!: string;

  @IsOptional()
  @Matches(TIME_OF_DAY_PATTERN, { message: 'scheduledTimeSlot must be HH:mm' })
  scheduledTimeSlot?: string;

  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(50)
  partySize?: number;

  @IsOptional()
  @IsObject()
  @MaxJsonBytes(METADATA_MAX_BYTES)
  metadata?: Record<string, unknown>;

  /** Several options in one booking (e.g. one breakfast dish per guest); replaces `itemId`. */
  @IsOptional()
  @IsArray()
  @ArrayMaxSize(20)
  @ValidateNested({ each: true })
  @Type(() => BookingItemDto)
  items?: BookingItemDto[];
}

export class BookingItemDto {
  @IsString()
  @IsNotEmpty()
  @MaxLength(SHORT_TEXT_MAX)
  itemId!: string;

  @IsInt()
  @Min(1)
  @Max(20)
  quantity!: number;
}

export class CreateConciergeRequestDto {
  @IsOptional()
  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  type?: 'issue' | 'request' | 'ask' | 'reservation';

  @IsOptional()
  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  category?: string;

  @IsString()
  @IsNotEmpty()
  @MaxLength(SHORT_TEXT_MAX)
  title!: string;

  @IsOptional()
  @IsString()
  @MaxLength(LONG_TEXT_MAX)
  details?: string;

  @IsOptional()
  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  location?: string;

  @IsOptional()
  @IsString()
  @MaxLength(URL_MAX)
  photoStoragePath?: string;
}

/** A message needs text, a photo (from the upload-url `storagePath`) or both (checked by the service). */
export class CreateConciergeMessageDto {
  @IsOptional()
  @IsString()
  @MaxLength(LONG_TEXT_MAX)
  text?: string;

  @IsOptional()
  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  senderName?: string;

  @IsOptional()
  @IsString()
  @IsNotEmpty()
  @MaxLength(URL_MAX)
  photoStoragePath?: string;
}

/** Upload folders become storage path segments: letters, digits, `_` and `-` only. */
const UPLOAD_REQUEST_ID_PATTERN = /^[A-Za-z0-9_-]{1,100}$/;

export class GenerateUploadUrlDto {
  @IsOptional()
  @Matches(UPLOAD_REQUEST_ID_PATTERN, { message: 'requestId may only contain letters, digits, _ and -' })
  requestId?: string;

  @IsString()
  @IsNotEmpty()
  @MaxLength(SHORT_TEXT_MAX)
  fileName!: string;

  @IsString()
  @IsNotEmpty()
  @MaxLength(SHORT_TEXT_MAX)
  contentType!: string;

  @IsNumber()
  fileSizeBytes!: number;
}

export class CreateMidStayCheckInDto {
  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(5)
  rating?: number;

  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(30)
  dayOfStay?: number;

  @IsOptional()
  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  selectedSentiment?: 'transcendent' | 'serene' | 'tuned' | 'direct';

  @IsOptional()
  @IsArray()
  @IsString({ each: true })
  @ArrayMaxSize(STRING_LIST_MAX)
  @MaxLength(SHORT_TEXT_MAX, { each: true })
  selectedAspects?: string[];

  @IsOptional()
  @IsArray()
  @IsString({ each: true })
  @ArrayMaxSize(STRING_LIST_MAX)
  @MaxLength(SHORT_TEXT_MAX, { each: true })
  housekeepingPreferences?: string[];

  @IsOptional()
  @IsString()
  @MaxLength(LONG_TEXT_MAX)
  note?: string;
}

/** `POST /stays/:guestUuid/digital-checkin`: the guest confirms the stay details (+ optional ID photo). */
/** Upper bound of people in one check-in (the domain caps it at the reservation's guests). */
const PARTY_GUESTS_MAX = 20;

/** One person of the reservation; the domain decides what is required (lead guest only). */
export class PartyGuestDto {
  @IsOptional()
  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  fullName?: string;

  @IsOptional()
  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  nationality?: string;

  /** YYYY-MM-DD ('' = not given). */
  @IsOptional()
  @IsString()
  @MaxLength(10)
  dateOfBirth?: string;

  @IsOptional()
  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  passportNumber?: string;

  /** `storagePath` returned by `POST digital-checkin/upload-url`. */
  @IsOptional()
  @IsString()
  @MaxLength(SHORT_TEXT_MAX * 2)
  passportPhotoPath?: string;
}

export class DigitalCheckInDto {
  @IsBoolean()
  guestConfirmedDetails!: boolean;

  /** Everyone on the reservation, lead guest first. */
  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => PartyGuestDto)
  @ArrayMaxSize(PARTY_GUESTS_MAX)
  partyGuests!: PartyGuestDto[];
}

/** `POST /stays/:guestUuid/release-waiver`: the full name typed as signature. */
export class ReleaseWaiverDto {
  @IsString()
  @IsNotEmpty()
  @MaxLength(SHORT_TEXT_MAX)
  fullName!: string;
}
