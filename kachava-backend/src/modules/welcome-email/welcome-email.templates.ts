import * as fs from 'fs';
import * as path from 'path';
import { WelcomeLanguage } from '../../domain/email/welcome-email';

export type WelcomeTemplate = 'EMAIL' | 'OTA_03' | 'OTA_04';

/** Copied next to the compiled code by `npm run build`. */
const TEMPLATES_DIR = path.join(__dirname, 'templates');
const FILES: Record<WelcomeTemplate, (language: WelcomeLanguage) => string> = {
  EMAIL: (language) => `welcome-direct.${language}.html`,
  OTA_03: (language) => `ota-letter-03.${language}.txt`,
  OTA_04: (language) => `ota-letter-04.${language}.txt`,
};

export const WELCOME_SUBJECTS: Record<WelcomeLanguage, string> = {
  en: 'A personal welcome to Kachava Lux',
  es: 'Una bienvenida personal a Kachava Lux',
};

export function loadWelcomeTemplate(template: WelcomeTemplate, language: WelcomeLanguage): string {
  return fs.readFileSync(path.join(TEMPLATES_DIR, FILES[template](language)), 'utf8');
}
