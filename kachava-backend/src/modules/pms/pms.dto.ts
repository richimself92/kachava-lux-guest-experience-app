import { IsIn, IsNotEmpty, IsOptional, IsString, MaxLength } from 'class-validator';
import { ListQueryDto } from '../../common/listing/list-query';
import { PMS_INBOX_STATUSES, PmsInboxStatus } from '../../domain/pms/pms.models';

const ID_MAX = 128;

/** `?inboxStatus=PENDING&q=&sort=checkIn:asc|desc&page=&pageSize=`. */
export class PmsReservationListQueryDto extends ListQueryDto {
  @IsOptional()
  @IsIn(PMS_INBOX_STATUSES)
  inboxStatus?: PmsInboxStatus;
}

export class AssignPmsReservationDto {
  @IsString()
  @IsNotEmpty()
  @MaxLength(ID_MAX)
  villaId!: string;
}
