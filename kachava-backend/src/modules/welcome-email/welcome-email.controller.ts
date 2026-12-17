import { Body, Controller, Get, HttpCode, Param, Post, UseGuards } from '@nestjs/common';
import { auditActorOf, CurrentStaff, Roles } from '../../common/decorators/auth.decorators';
import { AdminAuthGuard } from '../../common/guards/admin-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { StaffMember } from '../../domain/models/domain.models';
import { MarkWelcomeDto, PreviewWelcomeEmailDto, SendWelcomeEmailDto } from './welcome-email.dto';
import { WelcomeEmailService } from './welcome-email.service';
import { WelcomeQueueService } from './welcome-queue.service';

@Controller('admin/stays/:stayId/welcome-email')
@UseGuards(AdminAuthGuard, RolesGuard)
@Roles('HOST_ADMIN', 'CONCIERGE_STAFF')
export class WelcomeEmailController {
  constructor(
    private readonly welcome: WelcomeEmailService,
    private readonly queue: WelcomeQueueService,
  ) {}

  @Post('preview')
  @HttpCode(200)
  preview(@Param('stayId') stayId: string, @Body() dto: PreviewWelcomeEmailDto) {
    return this.welcome.preview(stayId, dto);
  }

  @Post('send')
  @HttpCode(200)
  send(@Param('stayId') stayId: string, @Body() dto: SendWelcomeEmailDto, @CurrentStaff() staff: StaffMember) {
    return this.welcome.send(stayId, dto, auditActorOf(staff));
  }

  @Post('mark')
  @HttpCode(200)
  mark(@Param('stayId') stayId: string, @Body() dto: MarkWelcomeDto, @CurrentStaff() staff: StaffMember) {
    return this.queue.mark(stayId, dto.mark, auditActorOf(staff));
  }
}

/** Upcoming stays whose guest still has to be welcomed. */
@Controller('admin/welcome-emails')
@UseGuards(AdminAuthGuard, RolesGuard)
@Roles('HOST_ADMIN', 'CONCIERGE_STAFF')
export class WelcomeQueueController {
  constructor(private readonly queue: WelcomeQueueService) {}

  @Get()
  list() {
    return this.queue.list();
  }
}
