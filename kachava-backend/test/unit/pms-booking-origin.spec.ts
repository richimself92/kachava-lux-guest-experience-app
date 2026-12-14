import { bookingOriginOf, mergeVpoRateIds, stayOriginOf } from '../../src/domain/pms/booking-origin';
import { stayFixture } from '../support/stay-fixtures';

describe('bookingOriginOf (where a Cloudbeds reservation came from)', () => {
  it.each([
    ['an OTA source (ss-*) is the OTA by name', { sourceID: 'ss-949071-1', sourceName: 'Expedia' }, 'STANDARD', { channel: 'OTA', label: 'Expedia' }],
    ['the booking engine (s-1) is the website', { sourceID: 's-1', sourceName: 'Website/Booking Engine' }, 'STANDARD', { channel: 'WEBSITE', label: 'kachavalux.com' }],
    ['a VPO rate is the VPO landing whatever the source', { sourceID: 's-1', sourceName: 'Website/Booking Engine' }, 'VPO', { channel: 'VPO', label: 'Landing VPO' }],
    ['another internal source is direct by name', { sourceID: 's-2', sourceName: 'Walk-In' }, 'STANDARD', { channel: 'DIRECT', label: 'Walk-In' }],
    ['an OTA source without a name keeps its id', { sourceID: 'ss-1-0', sourceName: ' ' }, 'STANDARD', { channel: 'OTA', label: 'ss-1-0' }],
  ] as const)('test_%s', (_label, raw, ratePlan, expected) => {
    expect(bookingOriginOf(raw, ratePlan)).toEqual(expected);
  });

  it.each([
    ['no source id', { sourceName: 'Booking.com' }],
    ['an empty source id', { sourceID: '  ', sourceName: 'Phone' }],
  ])('test_%s_isNull', (_label, raw) => {
    expect(bookingOriginOf(raw, 'STANDARD')).toBeNull();
  });

  it('test_vpoWithoutSource_isStillVpo', () => {
    expect(bookingOriginOf({}, 'VPO')).toEqual({ channel: 'VPO', label: 'Landing VPO' });
  });
});

describe('bookingOriginOf with marketing agency sources (Settings › Cloudbeds)', () => {
  const agencies = new Set(['SAIL']);

  it.each([
    ['an internal source', { sourceID: 's-7', sourceName: 'SAIL' }],
    ['a third-party source', { sourceID: 'ss-12-1', sourceName: 'Sail' }],
    ['spacing and case aside', { sourceID: 's-7', sourceName: '  sail ' }],
  ])('test_%s_listedAsAnAgency_isTheAgencyByName', (_label, raw) => {
    expect(bookingOriginOf(raw, 'STANDARD', agencies)).toEqual({ channel: 'AGENCY', label: raw.sourceName.trim() });
  });

  it('test_vpoStillWins_overAnAgency', () => {
    expect(bookingOriginOf({ sourceID: 's-7', sourceName: 'SAIL' }, 'VPO', agencies)).toEqual({ channel: 'VPO', label: 'Landing VPO' });
  });

  it('test_unlistedSources_keepTheirChannel', () => {
    expect(bookingOriginOf({ sourceID: 's-2', sourceName: 'Walk-In' }, 'STANDARD', agencies)).toEqual({ channel: 'DIRECT', label: 'Walk-In' });
    expect(bookingOriginOf({ sourceID: 's-7', sourceName: 'SAIL' }, 'STANDARD')).toEqual({ channel: 'DIRECT', label: 'SAIL' });
  });
});

describe('stayOriginOf (the origin shown for a stay)', () => {
  it('test_manualStay_isKachavaManual', () => {
    expect(stayOriginOf(stayFixture())).toEqual({ channel: 'MANUAL', label: 'Kachava' });
  });

  it('test_linkedStay_isItsSyncedOrigin', () => {
    const origin = { channel: 'OTA' as const, label: 'Expedia' };
    const stay = stayFixture({ pms: { provider: 'CLOUDBEDS', reservationId: '1', syncedAt: 'x', conflict: null, origin } });

    expect(stayOriginOf(stay)).toEqual(origin);
  });

  it('test_linkedStayNotYetResynced_isNull', () => {
    const stay = stayFixture({ pms: { provider: 'CLOUDBEDS', reservationId: '1', syncedAt: 'x', conflict: null } });

    expect(stayOriginOf(stay)).toBeNull();
  });
});

describe('mergeVpoRateIds (a VPO rate stays known after it stops selling)', () => {
  it('test_unionOfStoredAndFetched_sortedWithoutDuplicates', () => {
    expect(mergeVpoRateIds(['3401058', '3401057'], ['3401057', '3420876'])).toEqual(['3401057', '3401058', '3420876']);
  });

  it('test_nothingStored_isTheFetchedIds', () => {
    expect(mergeVpoRateIds(undefined, ['9'])).toEqual(['9']);
  });

  it('test_blankIdsAreDropped', () => {
    expect(mergeVpoRateIds([' '], ['', '7'])).toEqual(['7']);
  });
});
