import { defineConfig, devices } from '@playwright/test';
import * as path from 'path';

/** Welcome email proof: headless Chromium, generous timeouts for a loaded machine. */
export default defineConfig({
  testDir: './tests',
  testMatch: /welcome-email\.e2e\.spec\.ts/,
  timeout: 900000,
  expect: { timeout: 60000 },
  fullyParallel: false,
  workers: 1,
  retries: 0,
  reporter: [
    ['list'],
    ['json', { outputFile: path.resolve(__dirname, '../docs/welcome-email/evidence/playwright-result-' + (process.env.WELCOME_PHASE ?? 'main') + '.json') }],
  ],
  outputDir: process.env.E2E_OUTPUT_DIR ?? '/private/tmp/claude-501/s/047547850712/scratchpad/pw-output',
  use: {
    headless: true,
    trace: 'off',
    screenshot: 'off',
    video: 'off',
    viewport: { width: 1280, height: 800 },
    actionTimeout: 60000,
    navigationTimeout: 120000,
  },
  projects: [{ name: 'chromium', use: { ...devices['Desktop Chrome'], viewport: { width: 1280, height: 800 } } }],
});
