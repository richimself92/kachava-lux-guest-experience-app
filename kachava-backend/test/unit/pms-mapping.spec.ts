import { inboxStatusFor, toPmsReservation, toPmsRooms } from '../../src/domain/pms/cloudbeds-mapping';
import { cloudbedsReservation } from '../support/cloudbeds-fixtures';

const SYNCED_AT = '2026-11-25T12:00:00.000Z';

describe('Cloudbeds reservation mapping', () => {
  it('test_toPmsReservation_mapsMainGuestCountsDatesAndRoomType', () => {
    const mapped = toPmsReservation(cloudbedsReservation(), { syncedAt: SYNCED_AT, stayId: null });

    expect(mapped).toEqual({
      reservationId: 'CB-1001', provider: 'CLOUDBEDS', status: 'confirmed', guestName: 'Lucia Ferrer',
      email: 'lucia@example.com', phone: '+34 600 000 000', adults: 2, children: 1,
      checkIn: '2026-12-10', checkOut: '2026-12-14', roomId: null, roomTypeName: 'Ocean Villa', sourceName: 'Booking.com',
      modifiedAt: '2026-11-24T15:30:00.000Z', syncedAt: SYNCED_AT, stayId: null, inboxStatus: 'PENDING', guestCountry: null,
      ratePlan: 'STANDARD', ratePlanName: null, sourceId: null, origin: null,
    });
  });

  it('test_toPmsReservation_otaSource_keepsSourceIdAndOrigin', () => {
    const raw = cloudbedsReservation({ sourceID: 'ss-949071-1', sourceName: 'Expedia' });

    expect(toPmsReservation(raw, { syncedAt: SYNCED_AT, stayId: null })).toMatchObject({
      sourceId: 'ss-949071-1', sourceName: 'Expedia', origin: { channel: 'OTA', label: 'Expedia' },
    });
  });

  /** A guest whose room was booked on Cloudbeds rate `rateID` (`includeGuestsDetails`). */
  const bookedOnRate = (rateID: string, ratePlanName = 'Paquete VPO 5D/4N') => ({
    guestList: {
      '76': {
        guestEmail: 'lucia@example.com', guestPhone: '', guestCellPhone: '', isMainGuest: true,
        rooms: [{ rateID, ratePlanName }],
      },
    },
  });
  const VPO_RATES = { rateIds: new Set(['901']), ratePlanNames: new Set<string>() };

  it('test_toPmsReservation_roomOnAKachavavpoRate_isVpo', () => {
    const mapped = toPmsReservation(cloudbedsReservation(bookedOnRate('901')), { syncedAt: SYNCED_AT, stayId: null }, VPO_RATES);

    expect(mapped).toMatchObject({ ratePlan: 'VPO', ratePlanName: 'Paquete VPO 5D/4N' });
  });

  it('test_toPmsReservation_ratePlanNamedInTheVpoRule_isVpo_ignoringCaseAndSpaces', () => {
    const rule = { rateIds: new Set<string>(), ratePlanNames: new Set(['KACHAVA LUX VACATION PACKAGE']) };
    const raw = cloudbedsReservation(bookedOnRate('555', '  Kachava Lux Vacation Package '));

    expect(toPmsReservation(raw, { syncedAt: SYNCED_AT, stayId: null }, rule).ratePlan).toBe('VPO');
  });

  it('test_toPmsReservation_emptyVpoRule_isStandard', () => {
    expect(toPmsReservation(cloudbedsReservation(bookedOnRate('901')), { syncedAt: SYNCED_AT, stayId: null }).ratePlan).toBe('STANDARD');
  });

  it('test_toPmsReservation_vpoRateFromTheBookingEngine_isTheVpoLanding', () => {
    const raw = cloudbedsReservation({ ...bookedOnRate('901'), sourceID: 's-1', sourceName: 'Website/Booking Engine' });

    expect(toPmsReservation(raw, { syncedAt: SYNCED_AT, stayId: null }, VPO_RATES).origin)
      .toEqual({ channel: 'VPO', label: 'Landing VPO' });
  });

  it.each([
    ['another rate, even named VPO', bookedOnRate('100', 'VPO lookalike')],
    ['no guest room details', {}],
  ])('test_toPmsReservation_%s_isStandard', (_label, overrides) => {
    expect(toPmsReservation(cloudbedsReservation(overrides), { syncedAt: SYNCED_AT, stayId: null }, VPO_RATES).ratePlan)
      .toBe('STANDARD');
  });

  it('test_toPmsReservation_roomGuest_isTheStayingGuestAndFallsBackToHolderPhone', () => {
    // Real Cloudbeds shape: the holder booked; the room guest stays in the villa.
    const raw = cloudbedsReservation({
      guestName: 'Test 1 Test 2',
      guestList: {
        '195524741': { guestEmail: 'holder@example.com', guestPhone: '+52 (984) 125 1623', guestCellPhone: '', isMainGuest: true },
        '195524742': { guestEmail: 'paul@example.com', guestPhone: '', guestCellPhone: '', isMainGuest: false },
      },
      rooms: [{ roomID: '668083-7', roomName: 'KAN(2)', roomTypeName: "Villa Ka'an — Heaven", guestID: '195524742', guestName: 'Paul Mccartney' }],
    });

    const mapped = toPmsReservation(raw, { syncedAt: SYNCED_AT, stayId: null });

    expect(mapped).toMatchObject({ guestName: 'Paul Mccartney', email: 'paul@example.com', phone: '+52 (984) 125 1623' });
  });

  it('test_toPmsReservation_roomWithoutGuest_usesTheHolder', () => {
    const raw = cloudbedsReservation({ rooms: [{ roomTypeName: 'Ocean Villa', guestID: '', guestName: '' }] });

    expect(toPmsReservation(raw, { syncedAt: SYNCED_AT, stayId: null })).toMatchObject({
      guestName: 'Lucia Ferrer', email: 'lucia@example.com', phone: '+34 600 000 000',
    });
  });

  it('test_toPmsReservation_withoutGuestListOrRooms_usesNulls', () => {
    const raw = cloudbedsReservation({ guestList: undefined, rooms: [], sourceName: undefined, adults: 'x', children: '' });

    const mapped = toPmsReservation(raw, { syncedAt: SYNCED_AT, stayId: 'stay_1' });

    expect(mapped).toMatchObject({
      email: null, phone: null, roomId: null, roomTypeName: null, sourceName: null, adults: 0, children: 0,
      stayId: 'stay_1', inboxStatus: 'LINKED',
    });
  });

  it('test_toPmsReservation_noMainGuestFlag_usesFirstGuestAndCellPhone', () => {
    const raw = cloudbedsReservation({
      guestList: { '9': { guestEmail: 'a@example.com', guestPhone: '1', guestCellPhone: '2' } },
    });

    expect(toPmsReservation(raw, { syncedAt: SYNCED_AT, stayId: null })).toMatchObject({ email: 'a@example.com', phone: '2' });
  });

  it('test_toPmsReservation_roomId_isTheFirstAssignedRoom', () => {
    const raw = cloudbedsReservation({
      rooms: [{ roomID: '', roomName: '', roomTypeName: 'Villa Selva' }, { roomID: ' 668083-1 ', roomName: 'KAN(2)' }],
    });

    expect(toPmsReservation(raw, { syncedAt: SYNCED_AT, stayId: null })).toMatchObject({
      roomId: '668083-1', roomTypeName: 'Villa Selva',
    });
  });

  it('test_toPmsReservation_unassignedRooms_roomIdIsNull', () => {
    const raw = cloudbedsReservation({ rooms: [{ roomID: '', roomTypeName: 'Villa Selva' }] });

    expect(toPmsReservation(raw, { syncedAt: SYNCED_AT, stayId: null }).roomId).toBeNull();
  });

  it('test_toPmsRooms_keepsIdNameTypeSortedByName', () => {
    const rooms = toPmsRooms([
      { roomID: '668083-1', roomName: 'KAN(2)', roomTypeName: "Villa Ka'an — Heaven", maxGuests: 6 },
      { roomID: '668083-0', roomName: 'KAN(1)', roomTypeName: "Villa Ka'an — Heaven", maxGuests: 6 },
    ]);

    expect(rooms).toEqual([
      { roomId: '668083-0', roomName: 'KAN(1)', roomTypeName: "Villa Ka'an — Heaven" },
      { roomId: '668083-1', roomName: 'KAN(2)', roomTypeName: "Villa Ka'an — Heaven" },
    ]);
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

  it.each([
    ['mx', 'MX'], [' US ', 'US'], ['Mexico', null], ['', null], [null, null], [undefined, null], [484, null],
  ])('test_guestCountry_%s_is_%s', (guestCountry, expected) => {
    const guestList = {
      '1': { guestEmail: 'a@example.com', guestCountry: 'FR' },
      '2': { guestEmail: 'b@example.com', isMainGuest: true, guestCountry: guestCountry as string },
    };

    const mapped = toPmsReservation(cloudbedsReservation({ guestList }), { syncedAt: SYNCED_AT, stayId: null });

    expect(mapped.guestCountry).toBe(expected);
  });
});
