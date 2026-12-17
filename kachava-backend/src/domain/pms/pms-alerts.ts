import * as crypto from 'crypto';
import { OperationalAlert, StayAggregate } from '../models/domain.models';
import { PmsReservation } from './pms.models';
import { StaySyncPlan } from './pms-stay-sync';

/** One alert per write: a dates conflict outranks children waiting for their ages. */
export function staySyncAlert(
  plan: StaySyncPlan,
  stay: StayAggregate,
  reservation: PmsReservation,
  at: string,
): OperationalAlert | null {
  if (plan.raiseConflictAlert) return conflictAlert(stay, reservation, at);
  if (plan.raisePartyAlert) return childrenToConfirmAlert(stay, reservation, at);
  return null;
}

/**
 * A Cloudbeds booking newly waiting for a villa. It has no stay yet (empty `stayId` / `villaId`),
 * and its id comes from the reservation, so it can be created only once.
 */
export function newBookingAlert(reservation: PmsReservation, at: string): OperationalAlert {
  const { reservationId, guestName, checkIn, checkOut } = reservation;
  return {
    ...unreadReservationAlert(at),
    alertId: `alt_pms_${reservationId}`,
    stayId: '',
    villaId: '',
    villaName: '',
    guestNames: guestName,
    severity: 'HIGH',
    title: 'New booking: assign a villa and approve the welcome email',
    summary: `${guestName} · ${checkIn} – ${checkOut} · Cloudbeds #${reservationId}`,
    sourceDocumentPath: `pms_reservations/${reservationId}`,
    targetRef: { type: 'PMS_RESERVATION', id: reservationId },
    event: 'NEW_RESERVATION',
  };
}

function childrenToConfirmAlert(stay: StayAggregate, reservation: PmsReservation, at: string): OperationalAlert {
  return {
    ...conflictAlert(stay, reservation, at),
    severity: 'NORMAL',
    title: `${stay.villaName}: confirm the children's ages`,
    summary: `Cloudbeds #${reservation.reservationId} has ${reservation.children} children without ages; only under-3s are free`,
  };
}

function conflictAlert(stay: StayAggregate, reservation: PmsReservation, at: string): OperationalAlert {
  return {
    ...unreadReservationAlert(at),
    alertId: `alt_${crypto.randomUUID()}`,
    stayId: stay.stayId,
    villaId: stay.villaId,
    villaName: stay.villaName,
    guestNames: stay.guestProfile.name,
    severity: 'HIGH',
    title: `${stay.villaName}: Cloudbeds dates overlap another stay`,
    summary: `Cloudbeds #${reservation.reservationId} moved to ${reservation.checkIn} – ${reservation.checkOut}; dates not applied`,
    sourceDocumentPath: `stays/${stay.stayId}`,
    targetRef: { type: 'STAY', id: stay.stayId },
    event: 'ITINERARY_CHANGE',
  };
}

function unreadReservationAlert(createdAt: string) {
  return {
    category: 'RESERVATION' as const,
    assignedDepartment: null,
    isAcknowledged: false,
    acknowledgedByStaffId: null,
    acknowledgedAt: null,
    createdAt,
  };
}
