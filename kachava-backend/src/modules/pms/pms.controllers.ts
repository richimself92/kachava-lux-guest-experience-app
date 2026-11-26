import { Body, Controller, Get, Param, Post, Query, UseGuards } from '@nestjs/common';
import { ANY_STAFF_ROLE, CurrentStaff, Roles } from '../../common/decorators/auth.decorators';
import { AdminAuthGuard } from '../../common/guards/admin-auth.guard';
import { PmsSyncTokenGuard } from '../../common/guards/pms-sync-token.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { StaffMember } from '../../domain/models/domain.models';
import { PmsInboxService } from './pms-inbox.service';
import { PmsRoomsService } from './pms-rooms.service';
import { PmsSyncService } from './pms-sync.service';
import { AssignPmsReservationDto, PmsReservationListQueryDto } from './pms.dto';

/** Cloudbeds for staff: run a sync and list rooms (HOST_ADMIN), the "To assign" inbox and villa assignment. */
@Controller('admin/pms')
@UseGuards(AdminAuthGuard, RolesGuard)
export class AdminPmsController {
  constructor(
    private readonly sync: PmsSyncService,
    private readonly inbox: PmsInboxService,
    private readonly rooms: PmsRoomsService,
  ) {}

  @Post('sync')
  @Roles('HOST_ADMIN')
  syncNow() {
    return this.sync.syncNow();
  }

  @Get('rooms')
  @Roles('HOST_ADMIN')
  listRooms() {
    return this.rooms.list();
  }

  @Get('reservations')
  @Roles(...ANY_STAFF_ROLE)
  list(@Query() query: PmsReservationListQueryDto) {
    return this.inbox.list(query);
  }

  @Post('reservations/:reservationId/assign')
  @Roles('HOST_ADMIN')
  assign(
    @Param('reservationId') reservationId: string,
    @Body() dto: AssignPmsReservationDto,
    @CurrentStaff() staff: StaffMember,
  ) {
    return this.inbox.assign(reservationId, dto.villaId, staff);
  }
}

/** Scheduler route: no staff JWT, authenticated by `X-Sync-Token` only. */
@Controller('internal/pms')
@UseGuards(PmsSyncTokenGuard)
export class InternalPmsController {
  constructor(private readonly sync: PmsSyncService) {}

  @Post('sync')
  syncIfDue() {
    return this.sync.syncIfDue();
  }
}
