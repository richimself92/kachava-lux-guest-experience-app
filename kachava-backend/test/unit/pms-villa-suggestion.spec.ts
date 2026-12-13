import { normalizeRoomName, suggestVillaId, SuggestableVilla } from '../../src/domain/pms/villa-suggestion';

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

describe('suggestVillaId with the official Cloudbeds room names', () => {
  /** The 8 Kachava villas; only some are already linked to their Cloudbeds room. */
  const villas: SuggestableVilla[] = [101, 102, 103, 104, 105, 106, 107, 108].map((n) => ({
    villaId: `v${n}`, name: `Villa ${n}`,
    pmsRoom: n === 101 ? { roomId: '900101', roomName: 'K’uhul -101', roomTypeName: 'Villa K’uhul — Divine' } : null,
  }));

  it.each([
    ['K’uhul -101', 'v101'], ["K'uhul -102", 'v102'], ['K´uhul-102', 'v102'],
    ['Náay-103', 'v103'], ['Naay - 104', 'v104'], ['Náay-105', 'v105'], ['NÁAY 106', 'v106'],
    ['Ka’an - 107', 'v107'], ['Ka´an–108', 'v108'],
  ])('test_roomName_%s_mapsToItsVilla', (roomName, villaId) => {
    expect(suggestVillaId({ roomId: 'unknown', roomName, roomTypeName: null }, villas)).toBe(villaId);
  });

  it('test_aLinkedRoomId_winsOverTheName', () => {
    expect(suggestVillaId({ roomId: '900101', roomName: 'Náay-103', roomTypeName: null }, villas)).toBe('v101');
  });

  it('test_aLinkedRoomName_matchesWithAnySpacing', () => {
    expect(suggestVillaId({ roomId: null, roomName: "k'uhul-101", roomTypeName: null }, villas)).toBe('v101');
  });

  it('test_aRoomNumberOfNoVilla_isNull', () => {
    expect(suggestVillaId({ roomId: null, roomName: 'Náay-109', roomTypeName: 'Villa Náay — Dream' }, villas)).toBeNull();
  });
});

describe('normalizeRoomName', () => {
  it('test_apostrophesDashesSpacesAndAccents_collapse', () => {
    expect(['K’uhul -101', "K'uhul-101", 'K´uhul 101', 'kuhul101'].map(normalizeRoomName)).toEqual(
      ['kuhul101', 'kuhul101', 'kuhul101', 'kuhul101'],
    );
    expect(normalizeRoomName('Ka’an - 107')).toBe('kaan107');
    expect(normalizeRoomName('Náay-103')).toBe('naay103');
  });
});
