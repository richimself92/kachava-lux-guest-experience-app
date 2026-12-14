import { StaySourceFieldsDto } from '../../reservations/stay-source.dto';
import { RESERVATION_SOURCES, ReservationSource } from '../../../domain/stays/reservation-source';
import { BOOKING_CHANNELS, BookingChannel } from '../../../domain/pms/booking-origin';
import {
  IsEmail,
  IsIn,
  IsInt,
  IsNotEmpty,
  IsOptional,
  IsString,
  Matches,
  Max,
  MaxLength,
  Min,
} from 'class-validator';
import { ListQueryDto } from '../../../common/listing/list-query';
import { RATE_PLANS, RatePlan } from '../../../domain/catalog/catalog.models';
import {
  EMAIL_MAX,
  ISO_DATE_PATTERN,
  LANGUAGE_PATTERN,
  SHORT_TEXT_MAX,
  VILLA_ID_PATTERN,
} from '../../../common/validation/field-limits';
import { StayLifecycleStatus } from '../../../domain/models/domain.models';

const STAY_STATUSES: StayLifecycleStatus[] = ['PRE_ARRIVAL', 'ACTIVE_STAY', 'CHECKED_OUT', 'EXPIRED', 'CANCELLED'];

/** `POST /admin/auth/microsoft`: the Firebase ID token of a Microsoft (Entra ID) sign-in. */
export class MicrosoftSignInDto {
  @IsString()
  @IsNotEmpty()
  @MaxLength(8192)
  idToken!: string;
}

export class AdminLoginDto {
  @IsEmail()
  @MaxLength(EMAIL_MAX)
  email!: string;

  @IsOptional()
  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  passcode?: string;

  @IsOptional()
  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  password?: string;
}

/** A reservation references an existing villa and uses ISO calendar dates. */
export class CreateReservationDto extends StaySourceFieldsDto {
  @IsString()
  @IsNotEmpty()
  @MaxLength(SHORT_TEXT_MAX)
  guestName!: string;

  @IsOptional()
  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  partnerName?: string;

  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  @Matches(VILLA_ID_PATTERN)
  villaId!: string;

  @Matches(ISO_DATE_PATTERN, { message: 'checkIn must be an ISO date (YYYY-MM-DD)' })
  checkIn!: string;

  @Matches(ISO_DATE_PATTERN, { message: 'checkOut must be an ISO date (YYYY-MM-DD)' })
  checkOut!: string;

  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(50)
  guestsCount?: number;

  /** Legacy: VPO = DIRECT_VPO, STANDARD = DIRECT_STANDARD; use `source` (DIRECT_STANDARD when both are absent). */
  @IsOptional()
  @IsIn(RATE_PLANS)
  ratePlan?: RatePlan;

  /** With `childrenUnder3Count`, replaces `guestsCount` (= their sum) and is checked against the villa policy. */
  @IsOptional()
  @IsInt()
  @Min(0)
  @Max(50)
  adultsCount?: number;

  @IsOptional()
  @IsInt()
  @Min(0)
  @Max(10)
  childrenUnder3Count?: number;

  @IsOptional()
  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  reservationCode?: string;

  @IsOptional()
  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  celebration?: string;

  @IsOptional()
  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  occasion?: string;

  @IsOptional()
  @IsString()
  @MaxLength(EMAIL_MAX)
  email?: string;

  @IsOptional()
  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  phone?: string;

  @IsOptional()
  @Matches(LANGUAGE_PATTERN, { message: 'language must be a language code such as en or es' })
  language?: string;

  @IsOptional()
  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  wifiSsid?: string;

  @IsOptional()
  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  wifiPasscode?: string;
}

export class StayListQueryDto extends ListQueryDto {
  @IsOptional()
  @IsIn(STAY_STATUSES)
  status?: StayLifecycleStatus;

  @IsOptional()
  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  villaId?: string;

  /** Booking origin: OTA, WEBSITE (kachavalux.com), VPO landing, DIRECT Cloudbeds source or MANUAL. */
  @IsOptional()
  @IsIn(BOOKING_CHANNELS)
  origin?: BookingChannel;

  /** Reservation source (ADR-015): what the stay includes. */
  @IsOptional()
  @IsIn(RESERVATION_SOURCES)
  source?: ReservationSource;

  @IsOptional()
  @Matches(ISO_DATE_PATTERN, { message: 'from must be an ISO date (YYYY-MM-DD)' })
  from?: string;

  @IsOptional()
  @Matches(ISO_DATE_PATTERN, { message: 'to must be an ISO date (YYYY-MM-DD)' })
  to?: string;
}
