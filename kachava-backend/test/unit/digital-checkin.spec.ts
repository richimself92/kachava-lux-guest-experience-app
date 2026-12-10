import { BusinessRuleError } from '../../src/domain/domain-errors';
import {
  applyDigitalCheckIn,
  assertCheckInWindow,
  checkInOutcome,
  isIdentityDocumentPath,
  requestExpressCheckOut,
  signReleaseWaiver,
} from '../../src/domain/stays/digital-checkin';
import { stayFixture } from '../support/stay-fixtures';

const AT = '2026-11-20T15:00:00.000Z';
const settings = {
  checkInDaysBeforeArrival: 2,
  allowGuestIdUpload: true,
  requireReleaseWaiver: false,
  releaseWaiverText: { en: '', es: '' },
  autoCheckInRequiresCleanVilla: true,
  allowSelfCheckOut: true,
};
const readyVilla = { housekeepingStatus: 'CLEAN', operationalStatus: 'AVAILABLE' } as const;

function preArrival(checkInDate = '2026-11-21', checkOutDate = '2026-11-24') {
  return stayFixture({ status: 'PRE_ARRIVAL', checkInDate, checkOutDate });
}

describe('digital check-in window', () => {
  it('test_anyTimeBeforeArrival_isAllowed_evenMonthsAhead', () => {
    expect(() => assertCheckInWindow(preArrival('2027-03-01', '2027-03-05'), '2026-11-20', settings)).not.toThrow();
    expect(() => assertCheckInWindow(preArrival('2026-11-21'), '2026-11-20', settings)).not.toThrow();
  });

  it('test_onlyPreArrivalStays_onlyOnce', () => {
    expect(() => assertCheckInWindow(stayFixture({ status: 'ACTIVE_STAY' }), '2026-11-20', settings))
      .toThrow(BusinessRuleError);
    const done = { ...preArrival(), digitalCheckIn: { status: 'COMPLETED' as const, completedAt: AT } };
    expect(() => assertCheckInWindow(done, '2026-11-20', settings)).toThrow(/already/);
  });

  it('test_requiredWaiver_mustBeSignedFirst', () => {
    const waiver = { ...settings, requireReleaseWaiver: true };
    expect(() => assertCheckInWindow(preArrival(), '2026-11-20', waiver)).toThrow(/waiver/);
    const signed = { ...preArrival(), releaseWaiver: { signed: true, signedByName: 'Ana', signedAt: AT } };
    expect(() => assertCheckInWindow(signed, '2026-11-20', waiver)).not.toThrow();
  });
});

describe('checkInOutcome (villa gate)', () => {
  const base = { today: '2026-11-21', checkInDate: '2026-11-21', requiresCleanVilla: true, villa: readyVilla, villaHasOtherGuest: false };

  it('test_arrivalDay_cleanAvailableEmptyVilla_checksIn', () => {
    expect(checkInOutcome(base)).toBe('CHECKED_IN');
  });

  it.each([
    [{ villa: { ...readyVilla, housekeepingStatus: 'DIRTY' as const } }],
    [{ villa: { ...readyVilla, operationalStatus: 'CLEANING' as const } }],
    [{ villaHasOtherGuest: true }],
    [{ villa: null }],
  ])('test_villaNotReady_%j_isVillaPreparing', (override) => {
    expect(checkInOutcome({ ...base, ...override })).toBe('VILLA_PREPARING');
  });

  it('test_beforeArrivalDay_awaitsArrival', () => {
    expect(checkInOutcome({ ...base, today: '2026-11-20' })).toBe('AWAITING_ARRIVAL');
  });

  it('test_noCleanVillaRequirement_checksInOnArrivalDay', () => {
    expect(checkInOutcome({ ...base, requiresCleanVilla: false, villa: { ...readyVilla, housekeepingStatus: 'DIRTY' as const } }))
      .toBe('CHECKED_IN');
  });
});

describe('applyDigitalCheckIn', () => {
  it('test_checkedIn_movesTheStayInHouse', () => {
    const next = applyDigitalCheckIn(preArrival(), {
      at: AT, outcome: 'CHECKED_IN', guestConfirmedDetails: true, partyGuests: [],
    });
    expect(next.status).toBe('ACTIVE_STAY');
    expect(next.digitalCheckIn).toEqual({
      status: 'COMPLETED', completedAt: AT, outcome: 'CHECKED_IN', guestConfirmedDetails: true,
      idDocumentStoragePath: null, partyGuests: [],
    });
    expect(next.statusHistory?.at(-1)).toMatchObject({ from: 'PRE_ARRIVAL', to: 'ACTIVE_STAY' });
  });

  it('test_villaPreparing_keepsPreArrival', () => {
    const next = applyDigitalCheckIn(preArrival(), {
      at: AT, outcome: 'VILLA_PREPARING', guestConfirmedDetails: true, partyGuests: [],
    });
    expect(next.status).toBe('PRE_ARRIVAL');
    expect(next.digitalCheckIn?.outcome).toBe('VILLA_PREPARING');
  });

  it('test_storesTheParty_andTheLeadPassportIsTheStaysIdPhoto', () => {
    const lead = {
      fullName: 'Ana Ruiz', nationality: 'Mexico', dateOfBirth: '1990-04-12', passportNumber: 'G1',
      passportPhotoPath: '/private/stays/s/concierge/identity-document/ana.jpg',
    };
    const kid = { ...lead, fullName: 'Leo Ruiz', passportPhotoPath: null };
    const next = applyDigitalCheckIn(preArrival(), {
      at: AT, outcome: 'AWAITING_ARRIVAL', guestConfirmedDetails: true, partyGuests: [lead, kid],
    });
    expect(next.digitalCheckIn?.partyGuests).toEqual([lead, kid]);
    expect(next.digitalCheckIn?.idDocumentStoragePath).toBe(lead.passportPhotoPath);
  });
});

describe('identity document path', () => {
  it('test_onlyThisStaysIdentityFolder', () => {
    expect(isIdentityDocumentPath('stay-1', '/private/stays/stay-1/concierge/identity-document/passport.jpg')).toBe(true);
    expect(isIdentityDocumentPath('stay-1', '/private/stays/stay-2/concierge/identity-document/p.jpg')).toBe(false);
    expect(isIdentityDocumentPath('stay-1', '/private/stays/stay-1/concierge/req_1/p.jpg')).toBe(false);
    expect(isIdentityDocumentPath('stay-1', '/private/stays/stay-1/concierge/identity-document/../x')).toBe(false);
  });
});

describe('release waiver', () => {
  it('test_signsWithTheTrimmedFullName', () => {
    const next = signReleaseWaiver(preArrival(), '  Ana Ruiz ', AT, { ...settings, requireReleaseWaiver: true });
    expect(next.releaseWaiver).toEqual({ signed: true, signedByName: 'Ana Ruiz', signedAt: AT });
  });

  it('test_alreadySigned_is422_soTheSignatureIsNeverOverwritten', () => {
    const required = { ...settings, requireReleaseWaiver: true };
    const signed = signReleaseWaiver(preArrival(), 'Ana Ruiz', AT, required);
    expect(() => signReleaseWaiver(signed, 'Someone Else', AT, required)).toThrow(/already signed/);
  });

  it('test_closedStay_cannotSign', () => {
    const required = { ...settings, requireReleaseWaiver: true };
    for (const status of ['CHECKED_OUT', 'CANCELLED'] as const) {
      expect(() => signReleaseWaiver({ ...preArrival(), status }, 'Ana Ruiz', AT, required)).toThrow(/upcoming or in-house/);
    }
  });

  it('test_notRequired_orBlankName_is422', () => {
    expect(() => signReleaseWaiver(preArrival(), 'Ana', AT, settings)).toThrow(/not required/);
    expect(() => signReleaseWaiver(preArrival(), '  ', AT, { ...settings, requireReleaseWaiver: true })).toThrow(/name/);
  });
});

describe('express check-out', () => {
  const inHouse = () => stayFixture({ status: 'ACTIVE_STAY', checkInDate: '2026-11-21', checkOutDate: '2026-11-24' });

  it('test_departureDay_recordsTheRequest_withoutCheckingOut', () => {
    const next = requestExpressCheckOut(inHouse(), '2026-11-24', AT, settings);
    expect(next.selfCheckOutRequestedAt).toBe(AT);
    expect(next.status).toBe('ACTIVE_STAY');
  });

  it.each([
    ['disabled', inHouse(), '2026-11-24', { ...settings, allowSelfCheckOut: false }, /not available/],
    ['not departure day', inHouse(), '2026-11-23', settings, /departure day/],
    ['not in house', preArrival('2026-11-24', '2026-11-26'), '2026-11-24', settings, /in-house/],
  ])('test_%s_is422', (_label, stay, today, s, message) => {
    expect(() => requestExpressCheckOut(stay, today, AT, s)).toThrow(message);
  });

  it('test_secondRequest_is422', () => {
    const once = requestExpressCheckOut(inHouse(), '2026-11-24', AT, settings);
    expect(() => requestExpressCheckOut(once, '2026-11-24', AT, settings)).toThrow(/already/);
  });
});
