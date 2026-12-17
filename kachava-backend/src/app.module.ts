import { Module } from '@nestjs/common';
import { APP_GUARD } from '@nestjs/core';
import { ThrottlerGuard, ThrottlerModule } from '@nestjs/throttler';
import { AdminAuthGuard } from './common/guards/admin-auth.guard';
import { GuestTokenGuard } from './common/guards/guest-token.guard';
import { RolesGuard } from './common/guards/roles.guard';
import { buildThrottlerOptions } from './common/throttling/throttle-tracker';
import { FirebaseIdTokenVerifier } from './common/services/firebase-id-token.verifier';
import { SecurityTokenService } from './common/services/security-token.service';
import { CLOCK_PORT } from './domain/ports/clock.port';
import { PMS_RESERVATIONS_PORT } from './domain/ports/pms.ports';
import { createCloudbedsClient } from './infrastructure/pms/cloudbeds.client';
import { PmsSyncTokenGuard } from './common/guards/pms-sync-token.guard';
import { AdminPmsController, InternalPmsController } from './modules/pms/pms.controllers';
import { PmsInboxService } from './modules/pms/pms-inbox.service';
import { PmsRoomsService } from './modules/pms/pms-rooms.service';
import { PmsSyncService } from './modules/pms/pms-sync.service';
import { FirebaseInfrastructureModule } from './infrastructure/firebase/firebase-admin.module';
import { SystemClock } from './infrastructure/time/system-clock';
import { AdminFulfillmentService } from './modules/admin/admin-fulfillment.service';
import { AdminController } from './modules/admin/admin.controller';
import { AdminService } from './modules/admin/admin.service';
import { StaffSignInService } from './modules/admin/staff-sign-in.service';
import { StayPackageService } from './modules/admin/stay-package.service';
import { GuestCheckInService } from './modules/guest/guest-checkin.service';
import { CatalogAdminService } from './modules/catalog/catalog-admin.service';
import { CatalogRemovalService } from './modules/catalog/catalog-removal.service';
import { CatalogUploadsService } from './modules/catalog/catalog-uploads.service';
import {
  AdminServicesController,
  AdminUploadsController,
  GuestCatalogController,
} from './modules/catalog/catalog.controllers';
import { GuestCatalogService } from './modules/catalog/guest-catalog.service';
import { GuestAlertFolioHelper } from './modules/guest/guest-alert-folio.helper';
import { GuestBookingService } from './modules/guest/guest-booking.service';
import { BookingSlotCapacity } from './modules/guest/booking-slot-capacity.service';
import { GuestConciergeService } from './modules/guest/guest-concierge.service';
import { GuestPhotoLinks } from './modules/guest/guest-photo-links.service';
import { GuestRequestChangesService } from './modules/guest/guest-request-changes.service';
import { GuestStaysController } from './modules/guest/guest-stays.controller';
import { GuestService } from './modules/guest/guest.service';
import { SettingsController } from './modules/settings/settings.controller';
import { SettingsService } from './modules/settings/settings.service';
import { TransportProvidersController } from './modules/transport/transport-providers.controller';
import { TransportProvidersService } from './modules/transport/transport-providers.service';
import { GuestTripsService } from './modules/trips/guest-trips.service';
import { TripFactory } from './modules/trips/trip-factory.service';
import { GuestTripsController, TripsAdminController } from './modules/trips/trips.controllers';
import { TripsAdminService } from './modules/trips/trips-admin.service';
import { TripPackageService } from './modules/trips/trip-package.service';
import { VillasController } from './modules/villas/villas.controller';
import { ConversationsController } from './modules/conversations/conversations.controller';
import { ConversationsService } from './modules/conversations/conversations.service';
import { DashboardController } from './modules/dashboard/dashboard.controller';
import { DashboardService } from './modules/dashboard/dashboard.service';
import { NotificationsController } from './modules/notifications/notifications.controller';
import { NotificationsService } from './modules/notifications/notifications.service';
import { GuestsController, ReservationsController } from './modules/reservations/reservations.controllers';
import { ReservationsService } from './modules/reservations/reservations.service';
import { WelcomeEmailController, WelcomeQueueController } from './modules/welcome-email/welcome-email.controller';
import { WelcomeEmailService } from './modules/welcome-email/welcome-email.service';
import { WelcomeQueueService } from './modules/welcome-email/welcome-queue.service';
import { EMAIL_PORT } from './domain/ports/email.port';
import { createGraphMailClient } from './infrastructure/email/graph-mail.client';
import { createTestMailClient } from './infrastructure/email/test-mail.client';
import { TaskAutomation } from './modules/tasks/task-automation.service';
import { TasksController } from './modules/tasks/tasks.controller';
import { TasksService } from './modules/tasks/tasks.service';
import { VillasService } from './modules/villas/villas.service';
import { VillaAvailabilityService } from './modules/villas/villa-availability.service';
import { RequestsController } from './modules/requests/requests.controller';
import { RequestsService } from './modules/requests/requests.service';
import { StaffController } from './modules/staff/staff.controller';
import { RealtimeEmissionInterceptor } from './modules/realtime/realtime-emission.interceptor';
import { RealtimePublisher } from './modules/realtime/realtime-publisher.service';
import { RealtimeChannels } from './modules/realtime/realtime-channels.service';
import { StaffService } from './modules/staff/staff.service';
import { StaffAssignments } from './modules/staff/staff-assignments';

@Module({
  imports: [
    ThrottlerModule.forRoot(buildThrottlerOptions()),
    FirebaseInfrastructureModule,
  ],
  controllers: [
    GuestStaysController,
    GuestCatalogController,
    AdminController,
    SettingsController,
    VillasController,
    TransportProvidersController,
    AdminServicesController,
    AdminUploadsController,
    TripsAdminController,
    GuestTripsController,
    DashboardController,
    ReservationsController,
    WelcomeEmailController,
    WelcomeQueueController,
    GuestsController,
    TasksController,
    NotificationsController,
    ConversationsController,
    RequestsController,
    StaffController,
    AdminPmsController,
    InternalPmsController,
  ],
  providers: [
    SecurityTokenService,
    FirebaseIdTokenVerifier,
    GuestAlertFolioHelper,
    GuestBookingService,
    BookingSlotCapacity,
    GuestConciergeService,
    GuestPhotoLinks,
    GuestRequestChangesService,
    GuestService,
    AdminFulfillmentService,
    AdminService,
    StaffSignInService,
    StayPackageService,
    GuestCheckInService,
    SettingsService,
    VillasService,
    VillaAvailabilityService,
    TransportProvidersService,
    CatalogAdminService,
    CatalogRemovalService,
    CatalogUploadsService,
    GuestCatalogService,
    TripFactory,
    TripsAdminService,
    TripPackageService,
    GuestTripsService,
    DashboardService,
    ReservationsService,
    WelcomeEmailService,
    WelcomeQueueService,
    TasksService,
    TaskAutomation,
    NotificationsService,
    ConversationsService,
    RequestsService,
    StaffService,
    StaffAssignments,
    RealtimePublisher,
    RealtimeChannels,
    RealtimeEmissionInterceptor,
    PmsSyncService,
    PmsInboxService,
    PmsRoomsService,
    PmsSyncTokenGuard,
    { provide: PMS_RESERVATIONS_PORT, useFactory: () => createCloudbedsClient() },
    { provide: EMAIL_PORT, useFactory: () => createTestMailClient() ?? createGraphMailClient() },
    { provide: CLOCK_PORT, useClass: SystemClock },
    GuestTokenGuard,
    AdminAuthGuard,
    RolesGuard,
    {
      provide: APP_GUARD,
      useClass: ThrottlerGuard,
    },
  ],
})
export class AppModule {}
