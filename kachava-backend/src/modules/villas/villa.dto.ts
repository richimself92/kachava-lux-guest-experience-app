import { Type } from 'class-transformer';
import {
  IsBoolean,
  IsIn,
  IsInt,
  IsNumber,
  IsNotEmpty,
  IsOptional,
  IsString,
  Matches,
  Max,
  MaxLength,
  Min,
  ValidateIf,
  ValidateNested,
} from 'class-validator';
import { CatalogImageDto, LongTextDto } from '../catalog/dto/catalog-common.dto';
import { ListQueryDto } from '../../common/listing/list-query';
import { QueryBoolean } from '../../common/listing/query-transforms';
import { ISO_DATE_PATTERN, LONG_TEXT_MAX, SHORT_TEXT_MAX } from '../../common/validation/field-limits';
import {
  VILLA_HOUSEKEEPING_STATUSES,
  VILLA_MAINTENANCE_STATUSES,
  VILLA_OPERATIONAL_STATUSES,
  VillaHousekeepingStatus,
  VillaMaintenanceStatus,
  VillaOperationalStatus,
} from '../../domain/models/resort-config.models';

export const VILLA_MAX_GUESTS_LIMIT = 50;

export class VillaWifiDto {
  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  ssid!: string;

  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  password!: string;
}

const ROOM_ID_MAX = 128;

/** The Cloudbeds room picked from `GET /admin/pms/rooms`. */
export class VillaPmsRoomDto {
  @IsString()
  @IsNotEmpty()
  @MaxLength(ROOM_ID_MAX)
  roomId!: string;

  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  roomName!: string;

  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  roomTypeName!: string;
}

const isObject = (value: unknown): boolean => typeof value === 'object' && value !== null;

/** Residence facts and occupancy policy, optional on create (a category preset fills them) and update. */
class VillaPolicyFieldsDto {
  @IsOptional() @IsInt() @Min(1) @Max(10)
  bedrooms?: number | null;

  @IsOptional() @IsNumber({ maxDecimalPlaces: 1 }) @Min(0) @Max(10)
  bathrooms?: number | null;

  @IsOptional() @IsInt() @Min(1) @Max(100_000)
  areaSqFt?: number | null;

  @IsOptional() @IsInt() @Min(1) @Max(VILLA_MAX_GUESTS_LIMIT)
  maxAdults?: number | null;

  @IsOptional() @IsInt() @Min(0) @Max(10)
  maxChildrenUnder3?: number | null;

  /** A catalog upload, its bare storage path (checked by the service) or `null` to clear it. */
  @IsOptional() @ValidateIf((dto: VillaPolicyFieldsDto) => isObject(dto.heroImage))
  @ValidateNested() @Type(() => CatalogImageDto)
  heroImage?: CatalogImageDto | string | null;

  @IsOptional() @ValidateIf((dto: VillaPolicyFieldsDto) => dto.highlights !== null)
  @ValidateNested() @Type(() => LongTextDto)
  highlights?: LongTextDto | null;
}

export class CreateVillaDto extends VillaPolicyFieldsDto {
  @IsString()
  @IsNotEmpty()
  @MaxLength(SHORT_TEXT_MAX)
  name!: string;

  @IsString()
  @IsNotEmpty()
  @MaxLength(SHORT_TEXT_MAX)
  category!: string;

  @IsInt()
  @Min(1)
  @Max(VILLA_MAX_GUESTS_LIMIT)
  capacity!: number;

  @IsOptional()
  @ValidateNested()
  @Type(() => VillaWifiDto)
  wifi?: VillaWifiDto;

  @IsIn(VILLA_OPERATIONAL_STATUSES)
  operationalStatus!: VillaOperationalStatus;

  @IsIn(VILLA_HOUSEKEEPING_STATUSES)
  housekeepingStatus!: VillaHousekeepingStatus;

  @IsIn(VILLA_MAINTENANCE_STATUSES)
  maintenanceStatus!: VillaMaintenanceStatus;

  @IsOptional()
  @IsString()
  @MaxLength(LONG_TEXT_MAX)
  maintenanceNote?: string;

  @IsOptional()
  @IsBoolean()
  isActive?: boolean;

  /** `null` clears the Cloudbeds room. */
  @IsOptional()
  @ValidateNested()
  @Type(() => VillaPmsRoomDto)
  pmsRoom?: VillaPmsRoomDto | null;
}

export class UpdateVillaDto extends VillaPolicyFieldsDto {
  @IsOptional()
  @IsString()
  @IsNotEmpty()
  @MaxLength(SHORT_TEXT_MAX)
  name?: string;

  @IsOptional()
  @IsString()
  @IsNotEmpty()
  @MaxLength(SHORT_TEXT_MAX)
  category?: string;

  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(VILLA_MAX_GUESTS_LIMIT)
  capacity?: number;

  @IsOptional()
  @ValidateNested()
  @Type(() => VillaWifiDto)
  wifi?: VillaWifiDto;

  @IsOptional()
  @IsIn(VILLA_OPERATIONAL_STATUSES)
  operationalStatus?: VillaOperationalStatus;

  @IsOptional()
  @IsIn(VILLA_HOUSEKEEPING_STATUSES)
  housekeepingStatus?: VillaHousekeepingStatus;

  @IsOptional()
  @IsIn(VILLA_MAINTENANCE_STATUSES)
  maintenanceStatus?: VillaMaintenanceStatus;

  @IsOptional()
  @IsString()
  @MaxLength(LONG_TEXT_MAX)
  maintenanceNote?: string;

  @IsOptional()
  @IsBoolean()
  isActive?: boolean;

  /** `null` clears the Cloudbeds room. */
  @IsOptional()
  @ValidateNested()
  @Type(() => VillaPmsRoomDto)
  pmsRoom?: VillaPmsRoomDto | null;
}

export class VillaListQueryDto extends ListQueryDto {
  @IsOptional()
  @QueryBoolean()
  @IsBoolean()
  isActive?: boolean;

  @IsOptional()
  @IsIn(VILLA_OPERATIONAL_STATUSES)
  operationalStatus?: VillaOperationalStatus;

  @IsOptional()
  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  category?: string;
}

/** `GET /admin/villas/available`: the nights to book (ISO dates, checkOut exclusive). */
export class AvailableVillasQueryDto {
  @Matches(ISO_DATE_PATTERN, { message: 'checkIn must be an ISO date (YYYY-MM-DD)' })
  checkIn!: string;

  @Matches(ISO_DATE_PATTERN, { message: 'checkOut must be an ISO date (YYYY-MM-DD)' })
  checkOut!: string;
}
