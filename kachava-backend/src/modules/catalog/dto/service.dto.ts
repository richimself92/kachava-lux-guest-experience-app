import { RESERVATION_SOURCES, ReservationSource } from '../../../domain/stays/reservation-source';
import { Type } from 'class-transformer';
import {
  ArrayMaxSize,
  IsArray,
  IsBoolean,
  IsDefined,
  IsIn,
  IsInt,
  IsOptional,
  IsString,
  Matches,
  Max,
  MaxLength,
  Min,
  ValidateIf,
  ValidateNested,
} from 'class-validator';
import { ListQueryDto } from '../../../common/listing/list-query';
import { QueryBoolean } from '../../../common/listing/query-transforms';
import { SHORT_TEXT_MAX } from '../../../common/validation/field-limits';

const QUESTION_OPTIONS_MAX = 20;
import {
  CATALOG_STATUSES,
  CatalogStatus,
  GALLERY_MAX_IMAGES,
  PACKAGE_CODE_PATTERN,
  RATE_PLANS,
  RatePlan,
  SERVICE_KINDS,
  SERVICE_SECTIONS,
  ServiceKind,
  ServiceSection,
  USAGE_TYPES,
  UsageType,
  CATEGORY_COVERS_MAX,
} from '../../../domain/catalog/catalog.models';
import {
  MAX_SERVICE_QUESTIONS,
  QUESTION_ID_PATTERN,
  QUESTION_TYPES,
  QuestionType,
} from '../../../domain/catalog/service-questions';
import { CatalogImageDto, LongTextDto, notNull, ShortTextDto, TAGS_MAX } from './catalog-common.dto';
import {
  AvailabilityDto,
  BarDetailsDto,
  CreatePricingDto,
  DiningDetailsDto,
  ExperienceDetailsDto,
  GuestFormDto,
  GuestInfoDto,
  OperationDto,
  PreferenceDetailsDto,
  StockingDetailsDto,
  TransportDetailsDto,
  UpdatePricingDto,
  WellnessDetailsDto,
} from './service-blocks.dto';

/** One per reservation source and choice option (e.g. breakfast for OTA, agencies and VPO). */
export const PACKAGE_INCLUSIONS_MAX = 16;
const PACKAGE_QUANTITY_MAX = 30;
const PACKAGE_CODE_MESSAGE = 'must be an UPPER_SNAKE code such as BESPOKE_CHOICE';

/** One rate plan that includes the service (see `PackageInclusion`). */
export class QuestionOptionDto {
  @Matches(QUESTION_ID_PATTERN, { message: 'option id must be lowercase letters, digits or _' })
  id!: string;

  @ValidateNested() @Type(() => ShortTextDto)
  label!: ShortTextDto;

  @IsOptional() @ValidateIf(notNull) @IsInt() @Min(1) @Max(10)
  minVillaBedrooms?: number | null;

  @IsOptional() @ValidateIf(notNull) @ValidateNested() @Type(() => LongTextDto)
  help?: LongTextDto | null;
}

export class QuestionConditionDto {
  @Matches(QUESTION_ID_PATTERN, { message: 'showIf.questionId must be a question id' })
  questionId!: string;

  @IsString() @MaxLength(SHORT_TEXT_MAX)
  equals!: string;
}

/** The photo above the items of one category (see CategoryCover). */
export class CategoryCoverDto {
  @IsString() @MaxLength(SHORT_TEXT_MAX)
  category!: string;

  @ValidateNested() @Type(() => CatalogImageDto)
  image!: CatalogImageDto;
}

/** One extra booking question (see domain/catalog/service-questions.ts). */
export class ServiceQuestionDto {
  @Matches(QUESTION_ID_PATTERN, { message: 'question id must be lowercase letters, digits or _' })
  id!: string;

  @ValidateNested() @Type(() => ShortTextDto)
  label!: ShortTextDto;

  @IsIn(QUESTION_TYPES)
  type!: QuestionType;

  @IsArray() @ArrayMaxSize(QUESTION_OPTIONS_MAX) @ValidateNested({ each: true }) @Type(() => QuestionOptionDto)
  options!: QuestionOptionDto[];

  @IsBoolean()
  perGuest!: boolean;

  @IsBoolean()
  required!: boolean;

  @IsOptional() @ValidateIf(notNull) @ValidateNested() @Type(() => LongTextDto)
  help?: LongTextDto | null;

  @IsOptional() @ValidateIf(notNull) @ValidateNested() @Type(() => QuestionConditionDto)
  showIf?: QuestionConditionDto | null;
}

export class PackageInclusionDto {
  @IsIn(RESERVATION_SOURCES)
  source!: ReservationSource;

  @IsInt() @Min(1) @Max(PACKAGE_QUANTITY_MAX)
  quantity!: number;

  @IsOptional() @IsBoolean()
  perNight?: boolean;

  @IsOptional() @ValidateIf(notNull) @Matches(PACKAGE_CODE_PATTERN, { message: `choiceGroup ${PACKAGE_CODE_MESSAGE}` })
  choiceGroup?: string | null;

  @IsOptional() @ValidateIf(notNull) @Matches(PACKAGE_CODE_PATTERN, { message: `choiceOption ${PACKAGE_CODE_MESSAGE}` })
  choiceOption?: string | null;

  @IsOptional() @ValidateIf(notNull) @IsString() @MaxLength(SHORT_TEXT_MAX)
  itemId?: string | null;
}

/** Fields shared by create and update; nested blocks merge one level deep on PATCH. */
class ServiceFieldsDto {
  @IsOptional() @ValidateIf(notNull) @IsString() @MaxLength(SHORT_TEXT_MAX)
  category?: string | null;

  @IsOptional() @ValidateNested() @Type(() => ShortTextDto)
  shortDescription?: ShortTextDto;

  @IsOptional() @ValidateNested() @Type(() => LongTextDto)
  description?: LongTextDto;

  @IsOptional() @IsArray() @ArrayMaxSize(TAGS_MAX) @IsString({ each: true }) @MaxLength(SHORT_TEXT_MAX, { each: true })
  tags?: string[];

  @IsOptional() @IsInt() @Min(0) @Max(10_000)
  order?: number;

  @IsOptional() @IsBoolean()
  featured?: boolean;

  @IsOptional() @ValidateIf(notNull) @ValidateNested() @Type(() => CatalogImageDto)
  cover?: CatalogImageDto | null;

  @IsOptional() @IsArray() @ArrayMaxSize(GALLERY_MAX_IMAGES) @ValidateNested({ each: true }) @Type(() => CatalogImageDto)
  gallery?: CatalogImageDto[];

  @IsOptional() @ValidateNested() @Type(() => AvailabilityDto)
  availability?: AvailabilityDto;

  @IsOptional() @ValidateNested() @Type(() => GuestInfoDto)
  guestInfo?: GuestInfoDto;

  @IsOptional() @ValidateNested() @Type(() => GuestFormDto)
  guestForm?: GuestFormDto;

  @IsOptional() @ValidateNested() @Type(() => OperationDto)
  operation?: OperationDto;

  @IsOptional() @ValidateNested() @Type(() => BarDetailsDto)
  bar?: BarDetailsDto;

  @IsOptional() @ValidateNested() @Type(() => DiningDetailsDto)
  dining?: DiningDetailsDto;

  @IsOptional() @ValidateNested() @Type(() => StockingDetailsDto)
  stocking?: StockingDetailsDto;

  @IsOptional() @ValidateNested() @Type(() => ExperienceDetailsDto)
  experience?: ExperienceDetailsDto;

  @IsOptional() @ValidateNested() @Type(() => WellnessDetailsDto)
  wellness?: WellnessDetailsDto;

  @IsOptional() @ValidateNested() @Type(() => PreferenceDetailsDto)
  preference?: PreferenceDetailsDto;

  @IsOptional() @ValidateNested() @Type(() => TransportDetailsDto)
  transport?: TransportDetailsDto;

  @IsOptional() @IsIn(CATALOG_STATUSES)
  status?: CatalogStatus;

  /** Replaces the whole list on PATCH; [] = included for no reservation source. */
  @IsOptional() @IsArray() @ArrayMaxSize(PACKAGE_INCLUSIONS_MAX)
  @ValidateNested({ each: true }) @Type(() => PackageInclusionDto)
  packageInclusions?: PackageInclusionDto[];

  /** Replaces the whole list on PATCH; [] = no category covers. */
  @IsOptional() @IsArray() @ArrayMaxSize(CATEGORY_COVERS_MAX)
  @ValidateNested({ each: true }) @Type(() => CategoryCoverDto)
  categoryCovers?: CategoryCoverDto[];

  /** Replaces the whole list on PATCH; [] = no extra questions. */
  @IsOptional() @IsArray() @ArrayMaxSize(MAX_SERVICE_QUESTIONS)
  @ValidateNested({ each: true }) @Type(() => ServiceQuestionDto)
  questions?: ServiceQuestionDto[];
}

export class CreateServiceDto extends ServiceFieldsDto {
  @IsIn(SERVICE_KINDS)
  kind!: ServiceKind;

  @IsIn(SERVICE_SECTIONS)
  section!: ServiceSection;

  @IsIn(USAGE_TYPES)
  usageType!: UsageType;

  @IsDefined() @ValidateNested() @Type(() => ShortTextDto)
  name!: ShortTextDto;

  @IsDefined() @ValidateNested() @Type(() => CreatePricingDto)
  pricing!: CreatePricingDto;
}

export class UpdateServiceDto extends ServiceFieldsDto {
  /** Accepted only to reject a change explicitly: the kind of a service is immutable. */
  @IsOptional() @IsIn(SERVICE_KINDS)
  kind?: ServiceKind;

  @IsOptional() @IsIn(SERVICE_SECTIONS)
  section?: ServiceSection;

  @IsOptional() @IsIn(USAGE_TYPES)
  usageType?: UsageType;

  @IsOptional() @ValidateNested() @Type(() => ShortTextDto)
  name?: ShortTextDto;

  @IsOptional() @ValidateNested() @Type(() => UpdatePricingDto)
  pricing?: UpdatePricingDto;
}

export class ServiceListQueryDto extends ListQueryDto {
  @IsOptional() @IsIn(SERVICE_SECTIONS)
  section?: ServiceSection;

  @IsOptional() @IsIn(CATALOG_STATUSES)
  status?: CatalogStatus;

  @IsOptional() @IsIn(USAGE_TYPES)
  usageType?: UsageType;

  @IsOptional() @IsIn(SERVICE_KINDS)
  kind?: ServiceKind;

  @IsOptional() @QueryBoolean() @IsBoolean()
  featured?: boolean;
}

export class GuestCatalogQueryDto extends ListQueryDto {
  @IsOptional() @IsIn(SERVICE_SECTIONS)
  section?: ServiceSection;
}
