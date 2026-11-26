import { suggestVillaId, SuggestableVilla } from '../../src/domain/pms/villa-suggestion';

function villa(villaId: string, roomId: string | null, roomTypeName = ''): SuggestableVilla {
  return { villaId, pmsRoom: roomId === null ? null : { roomId, roomName: `R-${roomId}`, roomTypeName } };
}

describe('suggestVillaId (Cloudbeds room -> Kachava villa)', () => {
  it('test_suggest_villaWithTheSameRoomId_wins', () => {
    const villas = [villa('v1', '668083-0', "Villa Ka'an — Heaven"), villa('v2', '668083-1', "Villa Ka'an — Heaven")];

    expect(suggestVillaId({ roomId: '668083-1', roomTypeName: "Villa Ka'an — Heaven" }, villas)).toBe('v2');
  });

  it('test_suggest_noRoomId_onlyVillaOfThatRoomType_isSuggested', () => {
    const villas = [villa('v1', '1', 'Villa Selva'), villa('v2', '2', "Villa Ka'an — Heaven"), villa('v3', null)];

    expect(suggestVillaId({ roomId: null, roomTypeName: '  villa ka’an — HEAVEN ' }, villas)).toBe('v2');
  });

  it('test_suggest_roomTypeMatch_ignoresAccents', () => {
    const villas = [villa('v1', '1', 'Villa Jardín')];

    expect(suggestVillaId({ roomId: null, roomTypeName: 'villa jardin' }, villas)).toBe('v1');
  });

  it('test_suggest_unknownRoomId_fallsBackToTheRoomType', () => {
    const villas = [villa('v1', '1', 'Villa Selva')];

    expect(suggestVillaId({ roomId: '999', roomTypeName: 'Villa Selva' }, villas)).toBe('v1');
  });

  it('test_suggest_twoVillasOfThatRoomType_isNull', () => {
    const villas = [villa('v1', '1', 'Villa Selva'), villa('v2', '2', 'Villa Selva')];

    expect(suggestVillaId({ roomId: null, roomTypeName: 'Villa Selva' }, villas)).toBeNull();
  });

  it.each([
    [{ roomId: null, roomTypeName: null }],
    [{ roomId: null, roomTypeName: '' }],
    [{ roomId: null, roomTypeName: 'Ocean Villa' }],
  ])('test_suggest_nothingMatches_%j_isNull', (reservation) => {
    expect(suggestVillaId(reservation, [villa('v1', '1', ''), villa('v2', null)])).toBeNull();
  });
});
