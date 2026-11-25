import { inboxStatusFor, toPmsReservation } from '../../src/domain/pms/cloudbeds-mapping';
import { cloudbedsReservation } from '../support/cloudbeds-fixtures';

const SYNCED_AT = '2026-11-25T12:00:00.000Z';

describe('Cloudbeds reservation mapping', () => {
  it('test_toPmsReservation_mapsMainGuestCountsDatesAndRoomType', () => {
    const mapped = toPmsReservation(cloudbedsReservation(), { syncedAt: SYNCED_AT, stayId: null });

    expect(mapped).toEqual({
      reservationId: 'CB-1001', provider: 'CLOUDBEDS', status: 'confirmed', guestName: 'Lucia Ferrer',
      email: 'lucia@example.com', phone: '+34 600 000 000', adults: 2, children: 1,
      checkIn: '2026-12-10', checkOut: '2026-12-14', roomTypeName: 'Ocean Villa', sourceName: 'Booking.com',
      modifiedAt: '2026-11-24T15:30:00.000Z', syncedAt: SYNCED_AT, stayId: null, inboxStatus: 'PENDING',
    });
  });

  it('test_toPmsReservation_withoutGuestListOrRooms_usesNulls', () => {
    const raw = cloudbedsReservation({ guestList: undefined, rooms: [], sourceName: undefined, adults: 'x', children: '' });

    const mapped = toPmsReservation(raw, { syncedAt: SYNCED_AT, stayId: 'stay_1' });

    expect(mapped).toMatchObject({
      email: null, phone: null, roomTypeName: null, sourceName: null, adults: 0, children: 0,
      stayId: 'stay_1', inboxStatus: 'LINKED',
    });
  });

  it('test_toPmsReservation_noMainGuestFlag_usesFirstGuestAndCellPhone', () => {
    const raw = cloudbedsReservation({
      guestList: { '9': { guestEmail: 'a@example.com', guestPhone: '1', guestCellPhone: '2' } },
    });

    expect(toPmsReservation(raw, { syncedAt: SYNCED_AT, stayId: null })).toMatchObject({ email: 'a@example.com', phone: '2' });
  });

  it.each([
    ['not_confirmed', null, 'PENDING'],
    ['confirmed', null, 'PENDING'],
    ['checked_in', null, 'PENDING'],
    ['canceled', null, 'DISMISSED'],
    ['no_show', null, 'DISMISSED'],
    ['checked_out', null, 'DISMISSED'],
    ['canceled', 'stay_1', 'LINKED'],
  ])('test_inboxStatusFor_%s_stay%s_is%s', (status, stayId, expected) => {
    expect(inboxStatusFor(status, stayId)).toBe(expected);
  });
});
