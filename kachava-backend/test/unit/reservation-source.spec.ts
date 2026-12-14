import {
  experienceModeOf,
  newStaySource,
  otaChannelOf,
  ratePlanOfSource,
  sourceFromOrigin,
  sourceFromRatePlan,
  staffSource,
  stayReservationSource,
  syncedSource,
} from '../../src/domain/stays/reservation-source';

describe('reservation source (ADR-015)', () => {
  describe('from a Cloudbeds origin', () => {
    it('test_vpoLanding_isDirectVpo', () => {
      expect(sourceFromOrigin({ channel: 'VPO', label: 'Landing VPO' })).toEqual({
        source: 'DIRECT_VPO', otaChannel: null, agencyName: null, needsReview: false, setByStaff: false,
      });
    });

    it('test_ota_keepsItsChannel', () => {
      expect(sourceFromOrigin({ channel: 'OTA', label: 'Booking.com' })).toMatchObject({ source: 'OTA', otaChannel: 'BOOKING_COM', needsReview: false });
      expect(sourceFromOrigin({ channel: 'OTA', label: 'Airbnb (API)' })).toMatchObject({ otaChannel: 'AIRBNB' });
      expect(sourceFromOrigin({ channel: 'OTA', label: 'Expedia' })).toMatchObject({ otaChannel: 'EXPEDIA' });
      expect(sourceFromOrigin({ channel: 'OTA', label: 'Hotelbeds' })).toMatchObject({ otaChannel: 'OTHER_OTA' });
    });

    it('test_website_isDirectStandard', () => {
      expect(sourceFromOrigin({ channel: 'WEBSITE', label: 'kachavalux.com' })).toMatchObject({ source: 'DIRECT_STANDARD', needsReview: false });
    });

    it('test_agency_isMarketingAgency_namedAfterTheSource', () => {
      expect(sourceFromOrigin({ channel: 'AGENCY', label: 'SAIL' })).toEqual({
        source: 'MARKETING_AGENCY', otaChannel: null, agencyName: 'SAIL', needsReview: false, setByStaff: false,
      });
    });

    it('test_otherSourcesOrNone_areDirectStandard_flaggedForReview', () => {
      expect(sourceFromOrigin({ channel: 'DIRECT', label: 'Phone' })).toMatchObject({ source: 'DIRECT_STANDARD', needsReview: true });
      expect(sourceFromOrigin(null)).toMatchObject({ source: 'DIRECT_STANDARD', needsReview: true });
    });
  });

  it('test_otaChannelOf_readsTheSourceName', () => {
    expect(otaChannelOf('booking com')).toBe('BOOKING_COM');
    expect(otaChannelOf('')).toBe('OTHER_OTA');
  });

  it('test_aStaffChoice_survivesTheNextSync', () => {
    const staff = staffSource({ source: 'MARKETING_AGENCY', agencyName: '  Lux Travel ' });
    expect(staff).toEqual({ source: 'MARKETING_AGENCY', otaChannel: null, agencyName: 'Lux Travel', needsReview: false, setByStaff: true });
    expect(syncedSource(staff, { channel: 'DIRECT', label: 'Email' })).toBe(staff);
    expect(syncedSource(undefined, { channel: 'OTA', label: 'Expedia' })).toMatchObject({ source: 'OTA', otaChannel: 'EXPEDIA' });
  });

  it('test_staffSource_keepsOnlyTheDetailOfItsSource', () => {
    expect(staffSource({ source: 'OTA', otaChannel: 'AIRBNB', agencyName: 'x' })).toMatchObject({ otaChannel: 'AIRBNB', agencyName: null });
    expect(staffSource({ source: 'OTA' })).toMatchObject({ otaChannel: 'OTHER_OTA' });
    expect(staffSource({ source: 'DIRECT_VPO', otaChannel: 'AIRBNB' })).toMatchObject({ otaChannel: null, agencyName: null });
  });

  it('test_ratePlanAndExperience_followTheSource', () => {
    expect(ratePlanOfSource('DIRECT_VPO')).toBe('VPO');
    expect(ratePlanOfSource('OTA')).toBe('STANDARD');
    expect(experienceModeOf('DIRECT_VPO')).toBe('PACKAGE');
    expect(experienceModeOf('MARKETING_AGENCY')).toBe('A_LA_CARTE');
    expect(sourceFromRatePlan('VPO')).toMatchObject({ source: 'DIRECT_VPO', setByStaff: true });
  });

  it('test_olderStays_deriveTheirSource', () => {
    expect(stayReservationSource({ ratePlan: 'VPO' })).toMatchObject({ source: 'DIRECT_VPO' });
    expect(stayReservationSource({ pms: { origin: { channel: 'OTA', label: 'Airbnb' } } as never })).toMatchObject({ source: 'OTA', otaChannel: 'AIRBNB' });
    expect(stayReservationSource({})).toMatchObject({ source: 'DIRECT_STANDARD', needsReview: false });
    const stored = staffSource({ source: 'OTA', otaChannel: 'EXPEDIA' });
    expect(stayReservationSource({ source: stored, ratePlan: 'STANDARD' })).toBe(stored);
  });

  it('test_aNewStay_takesStaffThenLegacyPlanThenCloudbedsThenDirect', () => {
    expect(newStaySource({ source: 'OTA', otaChannel: 'EXPEDIA', ratePlan: 'VPO' })).toMatchObject({ source: 'OTA', otaChannel: 'EXPEDIA', setByStaff: true });
    expect(newStaySource({ ratePlan: 'VPO' })).toMatchObject({ source: 'DIRECT_VPO', setByStaff: true });
    expect(newStaySource({}, { linked: true, origin: { channel: 'OTA', label: 'Airbnb' } })).toMatchObject({ source: 'OTA', setByStaff: false });
    expect(newStaySource({}, { linked: true, origin: null })).toMatchObject({ source: 'DIRECT_STANDARD', needsReview: true });
    expect(newStaySource({})).toMatchObject({ source: 'DIRECT_STANDARD', needsReview: false, setByStaff: true });
  });
});
