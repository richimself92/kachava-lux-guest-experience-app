import { Type } from 'class-transformer';
import {
  ArrayMaxSize,
  IsArray,
  IsBoolean,
  IsEmail,
  IsNotEmpty,
  IsOptional,
  IsString,
  IsUrl,
  Matches,
  MaxLength,
  ValidateIf,
  ValidateNested,
} from 'class-validator';
import { LONG_TEXT_MAX, SHORT_TEXT_MAX, URL_MAX } from '../../common/validation/field-limits';
import { LongTextDto, ShortTextDto } from '../catalog/dto/catalog-common.dto';
import { EMERGENCY_CONTACTS_MAX, FAQ_MAX, FEATURED_SLIDES_MAX } from '../../domain/portal/portal-content';

const SLIDE_ID = /^[A-Za-z0-9_-]{1,60}$/;
const URL_OPTIONS = { require_protocol: true, protocols: ['http', 'https'] };
/** Empty strings clear a link; anything else must be a full http(s) URL. */
const filled = (field: string) => (dto: object) => (dto as Record<string, unknown>)[field] !== '';

/** Long directory copy (check-in instructions, villa information, house rules). */
export class DirectoryTextDto {
  @IsOptional() @IsString() @MaxLength(LONG_TEXT_MAX * 5)
  en?: string;

  @IsOptional() @IsString() @MaxLength(LONG_TEXT_MAX * 5)
  es?: string;
}

export class FeaturedSlideDto {
  @Matches(SLIDE_ID, { message: 'id may only contain letters, digits, _ and - (max 60)' })
  id!: string;

  @IsOptional() @ValidateNested() @Type(() => ShortTextDto)
  title?: ShortTextDto;

  @IsOptional() @ValidateNested() @Type(() => ShortTextDto)
  subtitle?: ShortTextDto;

  /** `https://…`, a bundled `assets/…` image or a catalog upload storage path. */
  @IsString() @IsNotEmpty() @MaxLength(URL_MAX)
  imageUrlOrPath!: string;

  @IsOptional() @ValidateIf((d: FeaturedSlideDto) => d.targetServiceId !== null)
  @IsString() @MaxLength(SHORT_TEXT_MAX)
  targetServiceId?: string | null;

  @IsOptional() @ValidateIf((d: FeaturedSlideDto) => d.externalUrl !== null && d.externalUrl !== '')
  @IsUrl(URL_OPTIONS) @MaxLength(URL_MAX)
  externalUrl?: string | null;
}

export class MapDirectionsDto {
  @IsOptional() @ValidateNested() @Type(() => LongTextDto)
  address?: LongTextDto;

  @IsOptional() @IsString() @MaxLength(SHORT_TEXT_MAX)
  coordinatesLabel?: string;

  @IsOptional() @ValidateIf(filled('mapUrl')) @IsUrl(URL_OPTIONS) @MaxLength(URL_MAX)
  mapUrl?: string;
}

export class ContactAndSocialsDto {
  @IsOptional() @IsString() @MaxLength(40)
  messagingPhone?: string;

  @IsOptional() @ValidateIf(filled('reservationsEmail')) @IsEmail()
  reservationsEmail?: string;

  @IsOptional() @ValidateIf(filled('instagram')) @IsUrl(URL_OPTIONS) @MaxLength(URL_MAX)
  instagram?: string;

  @IsOptional() @ValidateIf(filled('tiktok')) @IsUrl(URL_OPTIONS) @MaxLength(URL_MAX)
  tiktok?: string;

  @IsOptional() @ValidateIf(filled('facebook')) @IsUrl(URL_OPTIONS) @MaxLength(URL_MAX)
  facebook?: string;

  @IsOptional() @ValidateIf(filled('youtube')) @IsUrl(URL_OPTIONS) @MaxLength(URL_MAX)
  youtube?: string;

  @IsOptional() @ValidateIf(filled('spotify')) @IsUrl(URL_OPTIONS) @MaxLength(URL_MAX)
  spotify?: string;

  @IsOptional() @ValidateNested() @Type(() => LongTextDto)
  footerFinePrint?: LongTextDto;

  @IsOptional() @IsString() @MaxLength(40)
  urgentPhone?: string;

  @IsOptional() @ValidateNested() @Type(() => LongTextDto)
  responseTime?: LongTextDto;
}

/** The words of the welcome (eyebrow, headline, story). */
export class WelcomeCopyDto {
  @IsOptional() @ValidateNested() @Type(() => ShortTextDto)
  eyebrow?: ShortTextDto;

  @IsOptional() @ValidateNested() @Type(() => ShortTextDto)
  headline?: ShortTextDto;

  @IsOptional() @ValidateNested() @Type(() => LongTextDto)
  story?: LongTextDto;
}

/** The one-time welcome: story copy and its service slides (same shape as the Home slides). */
export class WelcomeModalDto extends WelcomeCopyDto {
  @IsOptional() @IsBoolean()
  enabled?: boolean;

  /** ADR-015: copy for PACKAGE (VPO) stays; empty fields fall back to the general copy. */
  @IsOptional() @ValidateNested() @Type(() => WelcomeCopyDto)
  packageCopy?: WelcomeCopyDto;

  @IsOptional() @IsArray() @ArrayMaxSize(FEATURED_SLIDES_MAX)
  @ValidateNested({ each: true }) @Type(() => FeaturedSlideDto)
  slides?: FeaturedSlideDto[];
}

/** One frequent question; a row with neither question nor answer is dropped. */
export class FaqEntryDto {
  @IsOptional() @ValidateNested() @Type(() => ShortTextDto)
  question?: ShortTextDto;

  @IsOptional() @ValidateNested() @Type(() => LongTextDto)
  answer?: LongTextDto;
}

/** One emergency number; a row without a phone is dropped. */
export class EmergencyContactDto {
  @IsOptional() @ValidateNested() @Type(() => ShortTextDto)
  label?: ShortTextDto;

  @IsOptional() @IsString() @MaxLength(40)
  phone?: string;
}

/** The whole guest Home content block; a PATCH replaces it (absent fields become empty). */
export class PortalContentDto {
  @IsOptional() @ValidateNested() @Type(() => ShortTextDto)
  welcomeTitle?: ShortTextDto;

  @IsOptional() @ValidateNested() @Type(() => ShortTextDto)
  welcomeSubtitle?: ShortTextDto;

  @IsOptional() @IsString() @MaxLength(URL_MAX)
  heroImageUrlOrPath?: string;

  @IsOptional() @ValidateNested() @Type(() => DirectoryTextDto)
  checkInInstructions?: DirectoryTextDto;

  @IsOptional() @ValidateNested() @Type(() => DirectoryTextDto)
  villaInformation?: DirectoryTextDto;

  @IsOptional() @ValidateNested() @Type(() => DirectoryTextDto)
  houseRules?: DirectoryTextDto;

  @IsOptional() @ValidateNested() @Type(() => MapDirectionsDto)
  mapDirections?: MapDirectionsDto;

  @IsOptional() @IsArray() @ArrayMaxSize(FEATURED_SLIDES_MAX)
  @ValidateNested({ each: true }) @Type(() => FeaturedSlideDto)
  featuredSlides?: FeaturedSlideDto[];

  @IsOptional() @ValidateNested() @Type(() => ContactAndSocialsDto)
  contactAndSocials?: ContactAndSocialsDto;

  @IsOptional() @ValidateNested() @Type(() => WelcomeModalDto)
  welcomeModal?: WelcomeModalDto;

  @IsOptional() @IsArray() @ArrayMaxSize(FAQ_MAX)
  @ValidateNested({ each: true }) @Type(() => FaqEntryDto)
  faq?: FaqEntryDto[];

  @IsOptional() @IsArray() @ArrayMaxSize(EMERGENCY_CONTACTS_MAX)
  @ValidateNested({ each: true }) @Type(() => EmergencyContactDto)
  emergencyContacts?: EmergencyContactDto[];
}
