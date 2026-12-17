import {
  claimWelcomeEmail, dayParts, fillTemplate, greetingOf, nightsText, settleWelcomeEmail, toWelcomeEmailView, welcomeChannelOf, welcomeEmailBlocker,
} from '../../src/domain/email/welcome-email';
import { toGuestStayView } from '../../src/domain/guest-stay-view';
import { staffSource } from '../../src/domain/stays/reservation-source';
import { loadWelcomeTemplate } from '../../src/modules/welcome-email/welcome-email.templates';
import { stayFixture } from '../support/stay-fixtures';

const AT = '2026-12-01T10:00:00.000Z';
const NAME = 'John Houston';

function directStay(email = 'guest@test.local') {
  const stay = stayFixture({ source: staffSource({ source: 'DIRECT_STANDARD' }) });
  return { ...stay, guestProfile: { ...stay.guestProfile, name: NAME, email } };
}
const claim = { to: 'guest@test.local', language: 'en' as const, by: 'staff@test.local', at: AT, attemptId: 'a1', resend: false };

describe('greetingOf', () => {
  it.each([
    ['en', 'MR', 'Dear Mr. Houston'], ['en', 'MRS', 'Dear Mrs. Houston'], ['en', 'MS', 'Dear Ms. Houston'],
    ['en', null, 'Dear John Houston'], ['es', 'MR', 'Estimado Sr. Houston'], ['es', 'MRS', 'Estimada Sra. Houston'],
    ['es', 'MS', 'Estimada Sra. Houston'], ['es', null, 'Estimado(a) John Houston'],
  ] as const)('test_%s_%s', (language, title, expected) => {
    expect(greetingOf({ language, title, guestName: NAME })).toBe(expected);
  });

  it('test_staffName_winsOverTheLastWord', () => {
    expect(greetingOf({ language: 'es', title: 'MR', guestName: 'Juan Gómez Pérez', addressName: ' Gómez ' })).toBe('Estimado Sr. Gómez');
  });
});

describe('template values', () => {
  it('test_dates_andNights_perLanguage', () => {
    expect(dayParts('2026-12-20', 'en')).toEqual({ day: 'December 20', year: '2026' });
    expect(dayParts('2026-12-20', 'es')).toEqual({ day: '20 de diciembre', year: '2026' });
    expect(nightsText(1, 'en')).toBe('1 night in your private residence');
    expect(nightsText(7, 'es')).toBe('7 noches en su residencia privada');
  });

  it('test_html_isEscaped_andValuesAreNeverExpandedAgain', () => {
    const out = fillTemplate('<p>{{GREETING}}</p>{{GUEST_APP_URL}}', { GREETING: '<b>{{GUEST_APP_URL}}</b>"', GUEST_APP_URL: 'U' }, true);
    expect(out).toBe('<p>&lt;b&gt;{{GUEST_APP_URL}}&lt;/b&gt;&quot;</p>U');
    expect(fillTemplate('{{GREETING}}', { GREETING: "A & B's" }, false)).toBe("A & B's");
  });

  it('test_anUnknownPlaceholder_fails', () => {
    expect(() => fillTemplate('{{NOPE}}', {}, true)).toThrow(/NOPE/);
  });
});

describe('templates', () => {
  it.each(['en', 'es'] as const)('test_%s_keepTheApprovedCopy_withoutInternalNotes', (language) => {
    const email = loadWelcomeTemplate('EMAIL', language);
    expect(email).not.toMatch(/complimentary|cortesía|Placeholders/i);
    expect(email).toContain('{{GUEST_APP_URL}}');
    expect(loadWelcomeTemplate('OTA_03', language)).toContain('{{GUEST_APP_URL}}');
    expect(loadWelcomeTemplate('OTA_04', language)).not.toContain('{{GUEST_APP_URL}}');
    expect(loadWelcomeTemplate('OTA_04', language)).not.toContain('===');
  });
});

describe('who gets the email', () => {
  it.each([['OTA', 'OTA_MESSAGE'], ['MARKETING_AGENCY', 'EMAIL'], ['DIRECT_VPO', 'EMAIL'], ['DIRECT_STANDARD', 'EMAIL']] as const)(
    'test_%s_uses_%s', (source, channel) => {
      expect(welcomeChannelOf(stayFixture({ source: staffSource({ source }) }))).toBe(channel);
    });

  it('test_blockers', () => {
    expect(welcomeEmailBlocker(directStay())).toBeNull();
    expect(welcomeEmailBlocker(directStay(''))).toBe('NO_EMAIL');
    expect(welcomeEmailBlocker(directStay('not-an-email'))).toBe('NO_EMAIL');
    expect(welcomeEmailBlocker({ ...directStay(), status: 'CANCELLED' })).toBe('STAY_CLOSED');
    expect(welcomeEmailBlocker({ ...directStay(), source: staffSource({ source: 'OTA' }) })).toBe('OTA_STAY');
  });
});

describe('claim and settle', () => {
  it('test_aSecondClickWhileSending_isRefused', () => {
    const first = claimWelcomeEmail(directStay(), claim);
    expect(first.welcomeEmail).toMatchObject({ status: 'SENDING', to: claim.to });
    expect(() => claimWelcomeEmail(first, { ...claim, attemptId: 'a2', resend: true })).toThrow(/being sent/);
  });

  it.each(['SENT', 'UNCONFIRMED'] as const)('test_%s_needsAnExplicitResend', (status) => {
    const stay = settleWelcomeEmail(claimWelcomeEmail(directStay(), claim), 'a1', status, AT);
    expect(() => claimWelcomeEmail(stay, { ...claim, attemptId: 'a2' })).toThrow(/already/);
    expect(claimWelcomeEmail(stay, { ...claim, attemptId: 'a2', resend: true }).welcomeEmail?.status).toBe('SENDING');
  });

  it('test_aFailedSend_canBeTriedAgain', () => {
    const stay = settleWelcomeEmail(claimWelcomeEmail(directStay(), claim), 'a1', 'FAILED', AT);
    expect(claimWelcomeEmail(stay, { ...claim, attemptId: 'a2' }).welcomeEmail?.status).toBe('SENDING');
  });

  it('test_aFailedResend_keepsTheEarlierDelivery', () => {
    const sent = settleWelcomeEmail(claimWelcomeEmail(directStay(), claim), 'a1', 'SENT', AT);
    const failed = settleWelcomeEmail(claimWelcomeEmail(sent, { ...claim, attemptId: 'a2', resend: true }), 'a2', 'FAILED', AT);
    expect(failed.welcomeEmail).toMatchObject({ status: 'SENT', attemptId: 'a1' });
  });

  it('test_aLateAnswer_neverOverwritesANewerAttempt', () => {
    const stay = claimWelcomeEmail(directStay(), claim);
    expect(settleWelcomeEmail(stay, 'other', 'SENT', AT)).toBe(stay);
  });

  it('test_theAddressChangedAfterThePreview_isRefused', () => {
    expect(() => claimWelcomeEmail(directStay('new@test.local'), claim)).toThrow(/changed/);
  });

  it('test_anInterruptedSend_readsAsUnconfirmed', () => {
    const stay = claimWelcomeEmail(directStay(), claim);
    const later = new Date(Date.parse(AT) + 5 * 60_000);
    expect(toWelcomeEmailView(stay, later)?.status).toBe('UNCONFIRMED');
    expect(() => claimWelcomeEmail(stay, { ...claim, at: later.toISOString(), attemptId: 'a2' })).toThrow(/already/);
  });

  it('test_aRegeneratedLink_marksTheEmailOutdated_andTheTokenStaysHidden', () => {
    const sent = settleWelcomeEmail(claimWelcomeEmail(directStay(), claim), 'a1', 'SENT', AT);
    expect(toWelcomeEmailView(sent, new Date(AT))).toMatchObject({ linkOutdated: false });
    const view = toWelcomeEmailView({ ...sent, guestTokenUuid: 'new-token' }, new Date(AT));
    expect(view).toMatchObject({ linkOutdated: true });
    expect(JSON.stringify(view)).not.toContain(sent.guestTokenUuid);
    expect(JSON.stringify(toGuestStayView(sent))).not.toContain('welcomeEmail');
  });
});
