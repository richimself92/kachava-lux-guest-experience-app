import { IsIn, IsInt, IsOptional, IsString, Matches, Max, MaxLength, Min, ValidateIf } from 'class-validator';
import { SHORT_TEXT_MAX } from '../../common/validation/field-limits';
import { PACKAGE_CODE_PATTERN } from '../../domain/catalog/catalog.models';
import {
  OTA_CHANNELS, OtaChannel, RESERVATION_SOURCES, ReservationSource,
} from '../../domain/stays/reservation-source';

const notNull = (_: unknown, value: unknown) => value !== null;
export const PACKAGE_ENTITLEMENT_QUANTITY_MAX = 60;
export const STAY_ENTITLEMENTS_MAX = 40;

/** Reservation source fields shared by stay create and update (ADR-015). */
export class StaySourceFieldsDto {
  /** Decides what the stay includes; replaces the legacy `ratePlan`. */
  @IsOptional() @IsIn(RESERVATION_SOURCES)
  source?: ReservationSource;

  /** OTA only (OTHER_OTA when absent). */
  @IsOptional() @ValidateIf(notNull) @IsIn(OTA_CHANNELS)
  otaChannel?: OtaChannel | null;

  /** MARKETING_AGENCY only. */
  @IsOptional() @ValidateIf(notNull) @IsString() @MaxLength(SHORT_TEXT_MAX)
  agencyName?: string | null;
}

/** One included service of a stay, set by staff (usage of the same service/item is kept). */
export class StayEntitlementDto {
  @IsString() @MaxLength(SHORT_TEXT_MAX)
  serviceId!: string;

  @IsOptional() @ValidateIf(notNull) @IsString() @MaxLength(SHORT_TEXT_MAX)
  itemId?: string | null;

  @IsInt() @Min(0) @Max(PACKAGE_ENTITLEMENT_QUANTITY_MAX)
  includedQuantity!: number;

  @IsOptional() @ValidateIf(notNull) @Matches(PACKAGE_CODE_PATTERN)
  choiceGroup?: string | null;

  @IsOptional() @ValidateIf(notNull) @Matches(PACKAGE_CODE_PATTERN)
  choiceOption?: string | null;
}

