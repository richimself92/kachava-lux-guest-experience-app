/** Rebuilds `email marketing/welcome-email/preview/*.html` from the real templates, with sample data. */
import * as fs from 'fs';
import * as path from 'path';
import { dayParts, fillTemplate, greetingOf, nightsText, WELCOME_LANGUAGES } from '../../src/domain/email/welcome-email';
import { loadWelcomeTemplate } from '../../src/modules/welcome-email/welcome-email.templates';

const OUT = path.resolve(__dirname, '../../../email marketing/welcome-email/preview');

for (const language of WELCOME_LANGUAGES) {
  const checkIn = dayParts('2026-12-20', language);
  const checkOut = dayParts('2026-12-27', language);
  const html = fillTemplate(loadWelcomeTemplate('EMAIL', language), {
    GREETING: greetingOf({ language, title: 'MR', guestName: 'John Houston' }),
    CHECK_IN_DAY: checkIn.day, CHECK_IN_YEAR: checkIn.year, CHECK_OUT_DAY: checkOut.day, CHECK_OUT_YEAR: checkOut.year,
    NIGHTS_TEXT: nightsText(7, language), GUEST_APP_URL: 'https://example.invalid/?guestId=SAMPLE',
  }, true);
  fs.writeFileSync(path.join(OUT, `welcome-direct.${language}.preview.html`), html);
}
