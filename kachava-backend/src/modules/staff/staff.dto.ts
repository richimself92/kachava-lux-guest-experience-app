import {
  IsBoolean,
  IsEmail,
  IsIn,
  IsNotEmpty,
  IsOptional,
  IsString,
  Matches,
  MaxLength,
} from 'class-validator';
import { ListQueryDto } from '../../common/listing/list-query';
import { QueryBoolean } from '../../common/listing/query-transforms';
import { EMAIL_MAX, SHORT_TEXT_MAX, URL_MAX } from '../../common/validation/field-limits';
import { Department, DEPARTMENTS, RBAC_ROLES, RbacRole } from '../../domain/models/domain.models';

/** '' (no photo) or a catalog upload in the staff folder. */
const STAFF_PHOTO_PATH = /^(catalog\/staff\/[A-Za-z0-9._\/-]+)?$/;

export class CreateStaffDto {
  @IsString()
  @IsNotEmpty()
  @MaxLength(SHORT_TEXT_MAX)
  fullName!: string;

  @IsIn(RBAC_ROLES)
  rbacRole!: RbacRole;

  @IsIn(DEPARTMENTS)
  department!: Department;

  @IsEmail()
  @MaxLength(EMAIL_MAX)
  email!: string;

  @IsOptional()
  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  phone?: string;

  /** Job title shown to colleagues (e.g. "Head chef"). */
  @IsOptional()
  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  role?: string;

  /** Profile photo: a `catalog/staff/...` upload. */
  @IsOptional()
  @IsString()
  @Matches(STAFF_PHOTO_PATH, { message: 'photoPath must be an upload under catalog/staff/' })
  @MaxLength(URL_MAX)
  photoPath?: string;
}

export class UpdateStaffDto {
  @IsOptional()
  @IsString()
  @IsNotEmpty()
  @MaxLength(SHORT_TEXT_MAX)
  fullName?: string;

  @IsOptional()
  @IsIn(RBAC_ROLES)
  rbacRole?: RbacRole;

  @IsOptional()
  @IsIn(DEPARTMENTS)
  department?: Department;

  @IsOptional()
  @IsEmail()
  @MaxLength(EMAIL_MAX)
  email?: string;

  @IsOptional()
  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  phone?: string;

  @IsOptional()
  @IsString()
  @MaxLength(SHORT_TEXT_MAX)
  role?: string;

  @IsOptional()
  @IsBoolean()
  isActive?: boolean;

  /** Profile photo: a `catalog/staff/...` upload, or '' to remove it. */
  @IsOptional()
  @IsString()
  @Matches(STAFF_PHOTO_PATH, { message: 'photoPath must be an upload under catalog/staff/' })
  @MaxLength(URL_MAX)
  photoPath?: string;
}

/** `?isActive=&rbacRole=&department=&q=&page=&pageSize=&sort=`; no `isActive` lists everyone. */
export class StaffListQueryDto extends ListQueryDto {
  @IsOptional()
  @QueryBoolean()
  @IsBoolean()
  isActive?: boolean;

  @IsOptional()
  @IsIn(RBAC_ROLES)
  rbacRole?: RbacRole;

  @IsOptional()
  @IsIn(DEPARTMENTS)
  department?: Department;
}
