import { Type } from 'class-transformer';
import {
  ArrayMaxSize,
  IsArray,
  IsBoolean,
  IsIn,
  IsInt,
  IsNotEmpty,
  IsNumber,
  IsObject,
  IsOptional,
  IsString,
  IsTimeZone,
  Matches,
  Max,
  MaxLength,
  Min,
  ValidateIf,
  ValidateNested,
} from 'class-validator';
import { LONG_TEXT_MAX, MaxJsonBytes, METADATA_MAX_BYTES, SHORT_TEXT_MAX, TIME_OF_DAY_PATTERN } from '../../common/validation/field-limits';
import { PMS_SYNC_INTERVALS, PmsSyncInterval } from '../../domain/pms/pms.models';
import { PortalContentDto } from './portal-content.dto';

export const AIRPORTS_MAX = 20;
const IATA_CODE = /^[A-Z]{3}$/;
const notNull = (_: object, value: unknown) => value !== null;

export class AirportSettingDto {
  @Matches(IATA_CODE, { message: 'code must be a 3-letter uppercase IATA code' })
  code!: string;

  @IsString()
  @IsNotEmpty()
  @MaxLength(SHORT_TEXT_MAX)
  name!: string;

  @IsNumber()
  @Min(0)
  @Max(24)
  departureBufferHours!: number;

  @IsOptional()
  @IsBoolean()
  isActive?: boolean;
}

/** Rate plan names and promo codes that make a Cloudbeds booking VPO (replaces both lists). */
export class VpoRuleDto {
  @IsArray()
  @ArrayMaxSize(20)
  @IsString({ each: true })
  @MaxLength(SHORT_TEXT_MAX, { each: true })
  ratePlanNames!: string[];

  @IsArray()
  @ArrayMaxSize(20)
  @IsString({ each: true })
  @MaxLength(SHORT_TEXT_MAX, { each: true })
  promoCodes!: string[];
}

/** Cloudbeds source names that are marketing agencies (replaces the list). */
export class AgencyRuleDto {
  @IsArray()
  @ArrayMaxSize(20)
  @IsString({ each: true })
  @MaxLength(SHORT_TEXT_MAX, { each: true })
  sourceNames!: string[];
}

/** Staff-editable Cloudbeds options; the last-sync fields and `configured` are read-only. */
export class UpdatePmsSettingsDto {
  @IsOptional()
  @IsBoolean()
  autoSync?: boolean;

  @IsOptional()
  @IsIn(PMS_SYNC_INTERVALS, { message: `intervalMinutes must be one of ${PMS_SYNC_INTERVALS.join(', ')}` })
  intervalMinutes?: PmsSyncInterval;

  @IsOptional()
  @ValidateNested()
  @Type(() => VpoRuleDto)
  vpoRule?: VpoRuleDto;

  @IsOptional()
  @ValidateNested()
  @Type(() => AgencyRuleDto)
  agencyRule?: AgencyRuleDto;
}


/** Partial update; `null` clears a value back to "not configured". */
/** Bilingual waiver text (long legal copy). */
export class WaiverTextDto {
  @IsOptional()
  @IsString()
  @MaxLength(LONG_TEXT_MAX * 5)
  en?: string;

  @IsOptional()
  @IsString()
  @MaxLength(LONG_TEXT_MAX * 5)
  es?: string;
}

export const CHECK_IN_DAYS_MAX = 30;

/** House policies, deposit and fees (all required when the block is sent). */
export class StayPoliciesDto {
  @Matches(TIME_OF_DAY_PATTERN, { message: 'quietHoursStart must be HH:mm' })
  quietHoursStart!: string;

  @Matches(TIME_OF_DAY_PATTERN, { message: 'quietHoursEnd must be HH:mm' })
  quietHoursEnd!: string;

  @IsInt() @Min(0) @Max(10)
  maxPets!: number;

  @IsNumber() @Min(0) @Max(500)
  petsMaxCombinedLbs!: number;

  @IsBoolean()
  smokingAllowed!: boolean;

  @IsBoolean()
  eventsOnRequest!: boolean;

  @IsNumber() @Min(0) @Max(100_000)
  securityDepositUsdPerNight!: number;

  @IsInt() @Min(0) @Max(60)
  securityDepositMaxNights!: number;

  @IsNumber() @Min(0) @Max(100)
  serviceFeePercent!: number;

  @IsNumber() @Min(0) @Max(100)
  vatPercent!: number;

  @IsNumber() @Min(0) @Max(100)
  lodgingTaxPercent!: number;

  @IsNumber() @Min(0) @Max(1000)
  sanitationFeeUsdPerPerson!: number;
}

/** Office hours, resort time (both required when the block is sent; `start` before `end`). */
export class OfficeHoursDto {
  @Matches(TIME_OF_DAY_PATTERN, { message: 'officeHours.start must be HH:mm' })
  start!: string;

  @Matches(TIME_OF_DAY_PATTERN, { message: 'officeHours.end must be HH:mm' })
  end!: string;
}

export class UpdateSettingsDto {
  @IsOptional()
  @ValidateIf(notNull)
  @Matches(TIME_OF_DAY_PATTERN, { message: 'checkInTime must be HH:mm' })
  checkInTime?: string | null;

  @IsOptional()
  @ValidateIf(notNull)
  @Matches(TIME_OF_DAY_PATTERN, { message: 'checkOutTime must be HH:mm' })
  checkOutTime?: string | null;

  @IsOptional()
  @ValidateIf(notNull)
  @IsTimeZone()
  timeZone?: string | null;

  @IsOptional()
  @IsArray()
  @ArrayMaxSize(AIRPORTS_MAX)
  @ValidateNested({ each: true })
  @Type(() => AirportSettingDto)
  airports?: AirportSettingDto[];

  @IsOptional()
  @ValidateIf(notNull)
  @IsInt()
  @Min(1)
  @Max(168)
  transportAlertLeadHours?: number | null;

  @IsOptional()
  @ValidateNested()
  @Type(() => UpdatePmsSettingsDto)
  pms?: UpdatePmsSettingsDto;

  /** Digital check-in opens this many resort days before arrival (0 = arrival day). */
  @IsOptional()
  @IsInt()
  @Min(0)
  @Max(CHECK_IN_DAYS_MAX)
  checkInDaysBeforeArrival?: number;

  @IsOptional()
  @IsBoolean()
  allowGuestIdUpload?: boolean;

  @IsOptional()
  @IsBoolean()
  requireReleaseWaiver?: boolean;

  @IsOptional()
  @ValidateNested()
  @Type(() => WaiverTextDto)
  releaseWaiverText?: WaiverTextDto;

  /** On arrival day the stay checks in by itself only when its villa is CLEAN, AVAILABLE and free. */
  @IsOptional()
  @IsBoolean()
  autoCheckInRequiresCleanVilla?: boolean;

  @IsOptional()
  @IsBoolean()
  allowSelfCheckOut?: boolean;

  /** Guest Home content; replaces the stored block as a whole. */
  @IsOptional()
  @ValidateNested()
  @Type(() => PortalContentDto)
  portalContent?: PortalContentDto;

  /** House policies and fees; `null` clears them. */
  @IsOptional()
  @ValidateIf(notNull)
  @ValidateNested()
  @Type(() => StayPoliciesDto)
  stayPolicies?: StayPoliciesDto | null;

  @ValidateIf((_: object, value: unknown) => value !== undefined)
  @IsObject()
  @MaxJsonBytes(METADATA_MAX_BYTES)
  @ValidateNested()
  @Type(() => OfficeHoursDto)
  officeHours?: OfficeHoursDto;
}
