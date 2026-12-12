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

describe('check-in party guests', () => {
  it('test_leadGuest_isTrimmed_andKeepsTheirPassportPhoto', () => {
    expect(normalizePartyGuests(stay(), [lead], rules)).toEqual([{
      fullName: 'Ana Ruiz', nationality: 'Mexico', dateOfBirth: '1990-04-12',
      passportNumber: 'G1234567', passportPhotoPath: photo('ana'),
    }]);
  });

  it('test_leadGuest_isRequired_withEveryField', () => {
    expect(() => normalizePartyGuests(stay(), [], rules)).toThrow(/lead guest/);
    expect(() => normalizePartyGuests(stay(), undefined, rules)).toThrow(/lead guest/);
    for (const field of ['fullName', 'nationality', 'dateOfBirth', 'passportNumber'] as const) {
      expect(() => normalizePartyGuests(stay(), [{ ...lead, [field]: ' ' }], rules)).toThrow(BusinessRuleError);
    }
  });

  it('test_samePassportPhotoForTwoGuests_isRejected', () => {
    const leo = { fullName: 'Leo Ruiz', nationality: 'Mexico', dateOfBirth: '1992-01-01', passportNumber: 'H1', passportPhotoPath: photo('ana') };

    expect(() => normalizePartyGuests(stay(), [lead, leo], rules)).toThrow(/own passport photo/);
  });

  it('test_leadPassportPhoto_isRequired_onlyWhenTheResortAsksForIt', () => {
    const noPhoto = { ...lead, passportPhotoPath: undefined };
    expect(() => normalizePartyGuests(stay(), [noPhoto], rules)).toThrow(/passport photo/);
    const optional = { photoRequired: false, uploadsAllowed: false, today: TODAY };
    expect(normalizePartyGuests(stay(), [noPhoto], optional)[0].passportPhotoPath).toBeNull();
  });

  it('test_otherGuests_areOptional_emptyOnesAreDropped_partialOnesKept', () => {
    const party = normalizePartyGuests(stay(), [
      lead,
      { fullName: 'Leo Ruiz', passportPhotoPath: photo('leo') },
      { fullName: ' ', nationality: '', dateOfBirth: '', passportNumber: '' },
      { nationality: 'Canada' },
    ], rules);
    expect(party).toHaveLength(3);
    expect(party[1]).toEqual({
      fullName: 'Leo Ruiz', nationality: '', dateOfBirth: null, passportNumber: '', passportPhotoPath: photo('leo'),
    });
    expect(party[2].nationality).toBe('Canada');
  });

  it('test_noMoreGuests_thanTheReservation', () => {
    const six = Array.from({ length: 6 }, (_, i) => ({ ...lead, fullName: `Guest ${i + 1}`, passportPhotoPath: photo(`g${i}`) }));
    expect(normalizePartyGuests(stay(6), six, rules)).toHaveLength(6);
    expect(() => normalizePartyGuests(stay(6), [...six, lead], rules)).toThrow(/6 guests/);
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
      expect(() => normalizePartyGuests(stay(), [{ ...lead, dateOfBirth }], rules)).toThrow(/date of birth/);
    }
  });

  it('test_passportPhotos_comeOnlyFromThisStaysIdentityFolder', () => {
    const foreign = { ...lead, passportPhotoPath: '/private/stays/other/concierge/identity-document/x.jpg' };
    expect(() => normalizePartyGuests(stay(), [foreign], rules)).toThrow(/upload-url/);
    const off = { photoRequired: false, uploadsAllowed: false, today: TODAY };
    expect(() => normalizePartyGuests(stay(), [lead], off)).toThrow(/ID upload is not enabled/);
  });
});
