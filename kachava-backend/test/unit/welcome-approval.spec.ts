import { applyWelcomeMark, toWelcomeQueueRow } from '../../src/domain/email/welcome-approval';
import { suggestedLanguageOf, welcomeLanguageOf } from '../../src/domain/email/guest-language';
import { claimWelcomeEmail, settleWelcomeEmail, welcomeChannelOf, welcomeEmailBlocker } from '../../src/domain/email/welcome-email';
import { toGuestStayView } from '../../src/domain/guest-stay-view';
import { StayAggregate } from '../../src/domain/models/domain.models';
import { staffSource } from '../../src/domain/stays/reservation-source';
import { toStayDetail } from '../../src/domain/stays/stay-admin-views';
import { applyStayAdminPatch } from '../../src/domain/stays/stay-transitions';
import { officeHoursView } from '../../src/domain/time/office-hours';
import { stayFixture } from '../support/stay-fixtures';

const AT = '2026-12-01T10:00:00.000Z';
const NOW = new Date(AT);
const BY = 'staff@test.local';

function stayOf(source: 'OTA' | 'DIRECT_STANDARD', profile: Partial<StayAggregate['guestProfile']> = {}): StayAggregate {
  const stay = stayFixture({ source: staffSource({ source }) });
  return { ...stay, guestProfile: { ...stay.guestProfile, email: 'guest@test.local', ...profile } };
}

function attempted(status: 'SENT' | 'FAILED' | 'UNCONFIRMED' | 'SENDING', stay = stayOf('DIRECT_STANDARD')): StayAggregate {
  const claimed = claimWelcomeEmail(stay, { attemptId: 'a1', to: 'guest@test.local', language: 'en', by: BY, at: AT, resend: false });
  return status === 'SENDING' ? claimed : settleWelcomeEmail(claimed, 'a1', status, AT);
}

const stateOf = (stay: StayAggregate, now = NOW) => toWelcomeQueueRow(stay, now)?.state ?? null;

describe('an email typed by staff', () => {
  it('test_anOtaStay_isEmailedOnlyOnceStaffTypedTheAddress', () => {
    const ota = stayOf('OTA');
    expect([welcomeChannelOf(ota), welcomeEmailBlocker(ota)]).toEqual(['OTA_MESSAGE', 'OTA_STAY']);

    const typed = applyStayAdminPatch(ota, { email: ' real@test.local ' }, AT);

    expect(typed.guestProfile).toMatchObject({ email: 'real@test.local', emailSetByStaff: true });
    expect([welcomeChannelOf(typed), welcomeEmailBlocker(typed)]).toEqual(['EMAIL', null]);
  });
});

describe('marks', () => {
  it('test_contactRequested_isForOtaMessagesOnly', () => {
    expect(applyWelcomeMark(stayOf('OTA'), 'CONTACT_REQUESTED', BY, AT).welcomeMark).toEqual({ mark: 'CONTACT_REQUESTED', by: BY, at: AT });
    expect(() => applyWelcomeMark(stayOf('DIRECT_STANDARD'), 'CONTACT_REQUESTED', BY, AT)).toThrow(/OTA/);
    expect(() => applyWelcomeMark(stayOf('OTA', { emailSetByStaff: true }), 'CONTACT_REQUESTED', BY, AT)).toThrow(/OTA/);
  });

  it('test_handled_thenReopen_clearsTheMark', () => {
    const handled = applyWelcomeMark(stayOf('DIRECT_STANDARD'), 'HANDLED', BY, AT);
    expect(handled.welcomeMark?.mark).toBe('HANDLED');
    expect(applyWelcomeMark(handled, 'REOPEN', BY, AT).welcomeMark).toBeNull();
  });
});

describe('queue state', () => {
  it('test_emailStays', () => {
    expect(stateOf(stayOf('DIRECT_STANDARD'))).toBe('TO_APPROVE');
    expect(stateOf(stayOf('DIRECT_STANDARD', { email: '' }))).toBe('NO_EMAIL');
    expect(stateOf(attempted('FAILED'))).toBe('TO_APPROVE');
    expect(stateOf(attempted('UNCONFIRMED'))).toBe('UNCONFIRMED');
    expect(stateOf(attempted('SENT'))).toBeNull();
    expect(stateOf({ ...attempted('SENT'), guestTokenUuid: 'new-token' })).toBe('LINK_CHANGED');
  });

  it('test_sending_isOut_untilItIsInterrupted', () => {
    expect(stateOf(attempted('SENDING'))).toBeNull();
    expect(stateOf(attempted('SENDING'), new Date(NOW.getTime() + 5 * 60_000))).toBe('UNCONFIRMED');
  });

  it('test_otaStays_askThenWait_thenAreApprovedOnceTheEmailIsTyped', () => {
    const asked = applyWelcomeMark(stayOf('OTA'), 'CONTACT_REQUESTED', BY, AT);
    expect(stateOf(stayOf('OTA'))).toBe('ASK_CONTACT');
    expect(toWelcomeQueueRow(asked, NOW)).toMatchObject({ state: 'WAITING_GUEST', since: AT });
    expect(stateOf(applyStayAdminPatch(asked, { email: 'real@test.local' }, AT))).toBe('TO_APPROVE');
  });

  it('test_handledAndStartedStays_areOut', () => {
    expect(stateOf(applyWelcomeMark(stayOf('OTA'), 'HANDLED', BY, AT))).toBeNull();
    expect(stateOf({ ...stayOf('DIRECT_STANDARD'), status: 'ACTIVE_STAY' })).toBeNull();
  });

  it('test_row_hasTheContractFields', () => {
    const stay = stayOf('OTA');
    expect(toWelcomeQueueRow(stay, NOW)).toEqual({
      stayId: stay.stayId, guestName: 'Test Guest', villaName: 'Test Villa', checkIn: '2026-12-01', checkOut: '2026-12-05',
      source: stay.source, state: 'ASK_CONTACT', since: stay.createdAt, notConfirmed: false,
    });
  });
});

describe('office hours', () => {
  const officeHours = { start: '09:00', end: '18:00' };
  it.each([
    ['2026-12-01T13:59:00.000Z', false], ['2026-12-01T14:00:00.000Z', true],
    ['2026-12-01T22:59:59.000Z', true], ['2026-12-01T23:00:00.000Z', false],
  ])('test_at_%s_inCancun_open_%s', (instant, open) => {
    expect(officeHoursView({ officeHours, timeZone: 'America/Cancun' }, new Date(instant))).toEqual({ ...officeHours, open });
  });

  it('test_withoutATimeZone_isNull', () => {
    expect(officeHoursView({ officeHours, timeZone: null }, NOW)).toBeNull();
  });
});

describe('language', () => {
  it.each([['MX', 'es'], ['ES', 'es'], ['US', 'en'], ['FR', 'en'], [null, null], [undefined, null]] as const)(
    'test_%s_suggests_%s', (country, language) => {
      expect(suggestedLanguageOf(country)).toBe(language);
    });

  it('test_staffChoice_winsOverTheHint_whichWinsOverEnglish', () => {
    const mexican = { ...stayOf('DIRECT_STANDARD'), pms: { provider: 'CLOUDBEDS' as const, reservationId: '1', syncedAt: AT, conflict: null, guestCountry: 'MX' } };
    const withLanguage = (language: string) => ({ ...mexican, guestProfile: { ...mexican.guestProfile, language } });
    expect(welcomeLanguageOf(mexican)).toBe('es');
    expect(welcomeLanguageOf(withLanguage('en-US'))).toBe('en');
    expect(welcomeLanguageOf(withLanguage('fr'))).toBe('en');
    expect(welcomeLanguageOf(stayOf('DIRECT_STANDARD', { language: 'es-MX' }))).toBe('es');
    expect(welcomeLanguageOf(stayOf('DIRECT_STANDARD'))).toBe('en');
  });
});

describe('who reads the new fields', () => {
  it('test_staffDetail_hasThem_evenOnOlderStays', () => {
    const marked = applyWelcomeMark(stayOf('OTA', { emailSetByStaff: true }), 'HANDLED', BY, AT);
    expect(toStayDetail(marked, '')).toMatchObject({ emailSetByStaff: true, welcomeMark: { mark: 'HANDLED', by: BY, at: AT } });
    expect(toStayDetail(stayFixture(), '')).toMatchObject({ emailSetByStaff: false, welcomeMark: null });
  });

  it('test_guestView_neverCarriesThem', () => {
    const stay = applyWelcomeMark(stayOf('OTA', { emailSetByStaff: true }), 'HANDLED', BY, AT);
    stay.pms = { provider: 'CLOUDBEDS', reservationId: '1', syncedAt: AT, conflict: null, guestCountry: 'MX' };
    expect(JSON.stringify(toGuestStayView(stay))).not.toMatch(/welcomeMark|emailSetByStaff|guestCountry|guest@test\.local/);
  });
});
