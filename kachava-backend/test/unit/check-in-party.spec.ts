import { BusinessRuleError } from '../../src/domain/domain-errors';
import { normalizePartyGuests, PartyGuestInput } from '../../src/domain/stays/check-in-party';
import { stayFixture } from '../support/stay-fixtures';

const TODAY = '2026-11-20';
const photo = (name: string) => `/private/stays/stay-1/concierge/identity-document/${name}.jpg`;
const stay = (guestsCount = 6) => stayFixture({ stayId: 'stay-1', status: 'PRE_ARRIVAL', guestsCount });

const lead: PartyGuestInput = {
  fullName: '  Ana Ruiz ',
  nationality: 'Mexico',
  dateOfBirth: '1990-04-12',
  passportNumber: ' g1234567 ',
  passportPhotoPath: photo('ana'),
};
const rules = { photoRequired: true, uploadsAllowed: true, today: TODAY };

const second: PartyGuestInput = {
  fullName: 'Leo Ruiz', nationality: 'Mexico', dateOfBirth: '2015-06-01', passportNumber: 'g7654321',
  passportPhotoPath: photo('leo'),
};

describe('check-in party guests', () => {
  it('test_everyGuest_isTrimmed_andKeepsTheirPassportPhoto', () => {
    expect(normalizePartyGuests(stay(2), [lead, second], rules)).toEqual([
      { fullName: 'Ana Ruiz', nationality: 'Mexico', dateOfBirth: '1990-04-12', passportNumber: 'G1234567', passportPhotoPath: photo('ana') },
      { fullName: 'Leo Ruiz', nationality: 'Mexico', dateOfBirth: '2015-06-01', passportNumber: 'G7654321', passportPhotoPath: photo('leo') },
    ]);
  });

  it('test_oneEntryPerGuestOfTheReservation_isRequired', () => {
    expect(() => normalizePartyGuests(stay(2), [], rules)).toThrow(/all 2 guests/);
    expect(() => normalizePartyGuests(stay(2), undefined, rules)).toThrow(/all 2 guests/);
    expect(() => normalizePartyGuests(stay(2), [lead], rules)).toThrow(/all 2 guests/);
    expect(() => normalizePartyGuests(stay(2), [lead, second, second], rules)).toThrow(/all 2 guests/);
  });

  it('test_everyGuest_needsEveryField', () => {
    for (const field of ['fullName', 'nationality', 'dateOfBirth', 'passportNumber'] as const) {
      expect(() => normalizePartyGuests(stay(2), [lead, { ...second, [field]: ' ' }], rules)).toThrow(/guest 2/);
      expect(() => normalizePartyGuests(stay(2), [{ ...lead, [field]: ' ' }, second], rules)).toThrow(BusinessRuleError);
    }
  });

  it('test_everyPassportPhoto_isRequired_onlyWhenTheResortAsksForIt', () => {
    const noPhoto = { ...second, passportPhotoPath: undefined };
    expect(() => normalizePartyGuests(stay(2), [lead, noPhoto], rules)).toThrow(/passport photo of guest 2/);
    const optional = { photoRequired: false, uploadsAllowed: false, today: TODAY };
    const party = normalizePartyGuests(stay(2), [{ ...lead, passportPhotoPath: undefined }, noPhoto], optional);
    expect(party.map((g) => g.passportPhotoPath)).toEqual([null, null]);
  });

  it('test_twoGuests_cannotShareOnePassportPhoto', () => {
    const same = { ...second, passportPhotoPath: lead.passportPhotoPath };
    expect(() => normalizePartyGuests(stay(2), [lead, same], rules)).toThrow(/own passport photo.*guest 2/);
  });

  it('test_aSixGuestReservation_needsSixPassports', () => {
    const six = Array.from({ length: 6 }, (_, i) => ({ ...lead, fullName: `Guest ${i + 1}`, passportPhotoPath: photo(`g${i}`) }));
    expect(normalizePartyGuests(stay(6), six, rules)).toHaveLength(6);
    expect(() => normalizePartyGuests(stay(6), six.slice(0, 5), rules)).toThrow(/all 6 guests/);
  });

  it('test_childrenStillToConfirm_canBeRegisteredAtCheckIn', () => {
    const linked = stayFixture({
      stayId: 'stay-1', status: 'PRE_ARRIVAL', guestsCount: 2,
      pms: { provider: 'CLOUDBEDS', reservationId: 'CB-1', syncedAt: TODAY, conflict: null, childrenToConfirm: 1 },
    });
    const three = Array.from({ length: 3 }, (_, i) => ({ ...lead, fullName: `Guest ${i + 1}`, passportPhotoPath: photo(`c${i}`) }));

    expect(normalizePartyGuests(linked, three, rules)).toHaveLength(3);
  });

  it('test_dateOfBirth_mustBeARealPastDay', () => {
    for (const dateOfBirth of ['12/04/1990', '1990-02-30', '2026-11-21']) {
      expect(() => normalizePartyGuests(stay(1), [{ ...lead, dateOfBirth }], rules)).toThrow(/date of birth/);
    }
  });

  it('test_passportPhotos_comeOnlyFromThisStaysIdentityFolder', () => {
    const foreign = { ...lead, passportPhotoPath: '/private/stays/other/concierge/identity-document/x.jpg' };
    expect(() => normalizePartyGuests(stay(1), [foreign], rules)).toThrow(/upload-url/);
    const off = { photoRequired: false, uploadsAllowed: false, today: TODAY };
    expect(() => normalizePartyGuests(stay(1), [lead], off)).toThrow(/ID upload is not enabled/);
  });
});
