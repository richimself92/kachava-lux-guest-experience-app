import { Transform, Type } from 'class-transformer';
import {
  ArrayMaxSize, IsArray, IsEmail, IsIn, IsInt, IsObject, IsOptional, IsString, Matches, Max, MaxLength, Min, ValidateIf, ValidateNested,
} from 'class-validator';
import { EMAIL_MAX, LANGUAGE_PATTERN, LONG_TEXT_MAX, SHORT_TEXT_MAX } from '../../common/validation/field-limits';
import { RATE_PLANS, RatePlan } from '../../domain/catalog/catalog.models';
import { STAY_ENTITLEMENTS_MAX, StayEntitlementDto, StaySourceFieldsDto } from './stay-source.dto';
import { STAY_ACTIONS, StayAction } from '../../domain/stays/stay-transitions';
import { StayListQueryDto } from '../admin/dto/admin.dto';

const ID_MAX = 100;

/** `GET /admin/stays`: `status`, `villaId`, `from`/`to` (on the sort date), `q` guest name, `sort=checkIn|checkOut:asc|desc`. */
export class ReservationListQueryDto extends StayListQueryDto {}

/** `GET /admin/guests`: one row per stay; `q` searches the guest name. */
export class GuestListQueryDto extends StayListQueryDto {}

export class StayWifiDto {
  @IsOptional() @IsString() @MaxLength(SHORT_TEXT_MAX)
  ssid?: string;

  @IsOptional() @IsString() @MaxLength(SHORT_TEXT_MAX)
  password?: string;
}

/** Staff edits of a reservation; `action` moves the status (CANCEL needs `reason`). */
export class UpdateReservationDto extends StaySourceFieldsDto {
  @IsOptional() @IsString() @MaxLength(SHORT_TEXT_MAX)
  resortHostName?: string;

  @IsOptional() @IsString() @MaxLength(ID_MAX)
  resortHostStaffId?: string;

  @IsOptional() @IsString() @MaxLength(LONG_TEXT_MAX)
  internalNotes?: string;

  /** `null` clears it. */
  @IsOptional() @ValidateIf((_, value) => value !== null)
  @Matches(LANGUAGE_PATTERN, { message: 'language must be a language code such as en or es' })
  language?: string | null;

  /** The guest's real address; from then on the Cloudbeds sync keeps it. It can be replaced, not cleared. */
  @ValidateIf((_, value) => value !== undefined)
  @Transform(({ value }) => (typeof value === 'string' ? value.trim() : value))
  @IsEmail() @MaxLength(EMAIL_MAX)
  email?: string;

  /** Legacy: VPO = DIRECT_VPO, STANDARD = DIRECT_STANDARD; use `source`. Rebuilds the entitlements. */
  @IsOptional()
  @IsIn(RATE_PLANS)
  ratePlan?: RatePlan;

  /** Staff override of what this stay includes (replaces the list; usage of the same service is kept). */
  @IsOptional() @IsArray() @ArrayMaxSize(STAY_ENTITLEMENTS_MAX)
  @ValidateNested({ each: true }) @Type(() => StayEntitlementDto)
  packageEntitlements?: StayEntitlementDto[];

  /** Checked against the villa policy together with the stored (or given) children under 3. */
  @IsOptional()
  @IsInt()
  @Min(1)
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

  /** Overrides the villa Wi-Fi for this stay only. */
  @IsOptional() @IsObject() @ValidateNested() @Type(() => StayWifiDto)
  wifi?: StayWifiDto;

  @IsOptional() @IsIn(STAY_ACTIONS)
  action?: StayAction;

  @IsOptional() @IsString() @MaxLength(LONG_TEXT_MAX)
  reason?: string;
}
