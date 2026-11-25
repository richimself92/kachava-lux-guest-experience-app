import { CloudbedsReservation } from '../../src/domain/pms/pms.models';

/** One raw `getReservations` item as Cloudbeds v1.3 returns it (numbers arrive as strings). */
export function cloudbedsReservation(overrides: Partial<CloudbedsReservation> = {}): CloudbedsReservation {
  return {
    reservationID: 'CB-1001',
    status: 'confirmed',
    startDate: '2026-12-10',
    endDate: '2026-12-14',
    guestName: 'Lucia Ferrer',
    adults: '2',
    children: '1',
    dateModified: '2026-11-24 15:30:00',
    sourceName: 'Booking.com',
    guestList: {
      '77': { guestEmail: 'partner@example.com', guestPhone: '', guestCellPhone: '', isMainGuest: false },
      '76': { guestEmail: 'lucia@example.com', guestPhone: '+34 600 000 000', guestCellPhone: '', isMainGuest: true },
    },
    rooms: [{ roomTypeName: 'Ocean Villa' }],
    ...overrides,
  };
}
