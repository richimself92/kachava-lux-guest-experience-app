import { Inject, Injectable } from '@nestjs/common';
import { ListSpec, PaginatedResult, toListQuery } from '../../common/listing/list-query';
import { BusinessRuleError, EntityConflictError, EntityNotFoundError } from '../../domain/domain-errors';
import { StaffMember, StayAggregate } from '../../domain/models/domain.models';
import { PMS_NOT_CONFIRMED_STATUS, PMS_PROVIDER, PmsReservation } from '../../domain/pms/pms.models';
import { suggestVillaId } from '../../domain/pms/villa-suggestion';
import { CLOCK_PORT, ClockPort } from '../../domain/ports/clock.port';
import { PMS_RESERVATION_REPOSITORY_PORT, PmsReservationRepositoryPort } from '../../domain/ports/pms.ports';
import {
  STAY_REPOSITORY_PORT,
  StayRepositoryPort,
  VILLA_REPOSITORY_PORT,
  VillaRepositoryPort,
} from '../../domain/ports/repository.ports';
import { AdminService } from '../admin/admin.service';
import { PmsReservationListQueryDto } from './pms.dto';

const PMS_LIST_SPEC: ListSpec = { sortable: ['checkIn'], defaultSort: { field: 'checkIn', direction: 'asc' } };

/** Inbox row: the reservation plus the villa its Cloudbeds room suggests (staff confirms). */
export type PmsInboxRow = PmsReservation & { suggestedVillaId: string | null };

/** Cloudbeds reservations waiting for a villa ("To assign") and their manual villa assignment. */
@Injectable()
export class PmsInboxService {
  constructor(
    @Inject(PMS_RESERVATION_REPOSITORY_PORT) private readonly reservations: PmsReservationRepositoryPort,
    @Inject(STAY_REPOSITORY_PORT) private readonly stays: StayRepositoryPort,
    @Inject(VILLA_REPOSITORY_PORT) private readonly villas: VillaRepositoryPort,
    @Inject(CLOCK_PORT) private readonly clock: ClockPort,
    private readonly admin: AdminService,
  ) {}

  /** One villa read per page feeds every row's `suggestedVillaId`. */
  async list(dto: PmsReservationListQueryDto): Promise<PaginatedResult<PmsInboxRow>> {
    const query = toListQuery(dto, PMS_LIST_SPEC);
    const [page, villas] = await Promise.all([
      this.reservations.page({
        inboxStatus: dto.inboxStatus, q: query.q, direction: query.sort.direction,
        page: query.page, pageSize: query.pageSize,
      }),
      this.villas.list(),
    ]);
    const rows = page.data.map((r) => ({ ...r, suggestedVillaId: suggestVillaId(r, villas) }));
    return new PaginatedResult(rows, page.meta);
  }

  /**
   * Creates the stay through `AdminService.createReservation` (occupancy 422, overlap 409; only the
   * "check-in before today" rule is skipped) and links the reservation to it. 409 when already linked.
   */
  async assign(
    reservationId: string,
    villaId: string,
    staff: StaffMember,
  ): Promise<{ stay: StayAggregate; magicLinkUrl: string }> {
    const reservation = await this.requireAssignable(reservationId);
    const created = await this.admin.createReservation(
      {
        guestName: reservation.guestName, villaId, checkIn: reservation.checkIn, checkOut: reservation.checkOut,
        // Cloudbeds sends no ages: children wait for the Resort Host (`pms.childrenToConfirm`).
        adultsCount: Math.max(1, reservation.adults), childrenUnder3Count: 0,
        // No rate plan: the source (and so the plan) comes from the Cloudbeds origin below.
        reservationCode: reservationId,
        email: reservation.email ?? undefined, phone: reservation.phone ?? undefined,
      },
      staff,
      {
        pms: {
          provider: PMS_PROVIDER, reservationId, syncedAt: this.clock.now().toISOString(), conflict: null,
          origin: reservation.origin ?? null, guestCountry: reservation.guestCountry ?? null,
          notConfirmed: reservation.status === PMS_NOT_CONFIRMED_STATUS,
          party: { adults: reservation.adults, children: reservation.children }, childrenToConfirm: reservation.children,
        },
      },
    );
    await this.reservations.save({ ...reservation, stayId: created.stay.stayId, inboxStatus: 'LINKED' });
    return created;
  }

  private async requireAssignable(reservationId: string): Promise<PmsReservation> {
    const [reservation, linked] = await Promise.all([
      this.reservations.findById(reservationId),
      this.stays.findByPmsReservationId(reservationId),
    ]);
    if (!reservation) throw new EntityNotFoundError('Cloudbeds reservation', reservationId);
    if (linked || reservation.stayId) {
      throw new EntityConflictError(`Cloudbeds reservation ${reservationId} is already linked to a stay`);
    }
    if (reservation.inboxStatus !== 'PENDING') {
      throw new BusinessRuleError(`Cloudbeds reservation ${reservationId} is ${reservation.status}; it cannot be assigned`);
    }
    return reservation;
  }
}
