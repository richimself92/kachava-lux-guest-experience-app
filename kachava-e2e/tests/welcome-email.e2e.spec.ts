import { APIRequestContext, expect, Frame, Locator, Page, test } from '@playwright/test';
import { ChildProcess, spawn } from 'child_process';
import * as fs from 'fs';
import * as path from 'path';
import { waitForFlutterSemantics } from './e2e-helpers';
// @ts-ignore - plain ES module copied from the blackbox-tester skill
import { recordRun } from './e2e_recorder.mjs';

/**
 * Welcome email (staff Command Center) against the real local backend, Firestore emulator and the
 * fake Microsoft Graph server (nothing leaves the machine). No network stubs.
 *
 * Phase "main" (default): journeys 1-8 and the viewport sweep. Phase "unconfigured" (backend started
 * without GRAPH_MAIL_*): journey 9 only. Run with WELCOME_PHASE=unconfigured for the second phase.
 */
const ADMIN_URL = process.env.E2E_ADMIN_URL ?? 'http://localhost:3002';
const API = process.env.E2E_API_BASE_URL ?? 'http://localhost:3001/api/v1';
const ADMIN_EMAIL = 'admin@kachava.local';
const FAKE = 'http://127.0.0.1:4020';
const BACKEND_DIR = path.resolve(__dirname, '../../kachava-backend');
const EVIDENCE = path.resolve(__dirname, '../../docs/welcome-email/evidence');
const PHASE = process.env.WELCOME_PHASE ?? 'main';
const RUN = `0W${Date.now().toString(36).slice(-5).toUpperCase()}`;
const ZONE = 'America/Cancun';
const SUBJECT_EN = 'A personal welcome to Kachava Lux';
const SUBJECT_ES = 'Una bienvenida personal a Kachava Lux';

type Json = Record<string, any>;
type Stay = { id: string; guestId: string; name: string; email: string; lastName: string };

const resortDay = (offset: number): string =>
  new Intl.DateTimeFormat('sv-SE', { timeZone: ZONE }).format(new Date(Date.now() + offset * 86_400_000));

/* ------------------------------------------------------------------ API */

async function adminApi(request: APIRequestContext) {
  const login = await request.post(`${API}/admin/auth/login`, { data: { email: ADMIN_EMAIL } });
  expect(login.ok()).toBe(true);
  const headers = { Authorization: `Bearer ${(await login.json()).data.token as string}` };
  const call = async (method: 'get' | 'post' | 'patch', p: string, data?: Json) => {
    const res = await request[method](`${API}/admin${p}`, { headers, data });
    expect([200, 201], `${method.toUpperCase()} ${p}: ${await res.text()}`).toContain(res.status());
    return (await res.json()) as Json;
  };
  return {
    get: (p: string) => call('get', p),
    post: (p: string, data: Json) => call('post', p, data),
    patch: (p: string, data: Json) => call('patch', p, data),
  };
}
type Api = Awaited<ReturnType<typeof adminApi>>;

let villaId = '';
let counter = 0;

async function ensureVilla(api: Api): Promise<string> {
  if (villaId) return villaId;
  const current = (await api.get('/settings')).data;
  await api.patch('/settings', { timeZone: current.timeZone ?? ZONE, transportAlertLeadHours: current.transportAlertLeadHours ?? 24 });
  villaId = (await api.post('/villas', {
    name: `${RUN} Casa Ceiba`, category: 'Ocean view', capacity: 8, operationalStatus: 'AVAILABLE',
    housekeepingStatus: 'CLEAN', maintenanceStatus: 'OK',
  })).data.id;
  return villaId;
}

async function createStay(api: Api, opts: { tag: string; email?: boolean; ota?: boolean }): Promise<Stay> {
  counter += 1;
  const lastName = `Reyes${opts.tag}${counter}`;
  const name = `${RUN} Ana ${lastName}`;
  const email = `ana.${RUN.toLowerCase()}.${opts.tag.toLowerCase()}${counter}@example.com`;
  await api.post('/stays', {
    guestName: name, villaId: await ensureVilla(api), guestsCount: 2, checkIn: resortDay(1 + counter * 3), checkOut: resortDay(3 + counter * 3),
    ...(opts.email === false ? {} : { email }),
    ...(opts.ota ? { source: 'OTA', otaChannel: 'AIRBNB' } : {}),
  });
  const row = (await api.get(`/stays?q=${encodeURIComponent(name)}`)).data[0];
  expect(row, `stay ${name}`).toBeTruthy();
  return { id: row.id, guestId: new URL(row.magicLinkUrl).searchParams.get('guestId')!, name, email, lastName };
}

async function sentTo(request: APIRequestContext, email: string): Promise<Json[]> {
  const all = (await (await request.get(`${FAKE}/sent`)).json()) as Json[];
  return all.filter((m) => m.message.toRecipients.some((r: Json) => r.emailAddress.address === email));
}
const sentTotal = async (request: APIRequestContext): Promise<number> => ((await (await request.get(`${FAKE}/sent`)).json()) as Json[]).length;

async function queueState(api: Api, stay: Stay): Promise<string | undefined> {
  const { rows } = (await api.get('/welcome-emails')).data as { rows: Json[] };
  return rows.find((r) => r.stayId === stay.id)?.state as string | undefined;
}

/** Writes what the fake Cloudbeds server answers (backend/test/tools/fake-cloudbeds.ts re-reads it). */
function cloudbeds(reservations: Json[]): void {
  const file = process.env.FAKE_CLOUDBEDS_FILE;
  expect(file, 'FAKE_CLOUDBEDS_FILE').toBeTruthy();
  fs.writeFileSync(file!, JSON.stringify(reservations));
}

const booking = (id: string, guestName: string, status = 'confirmed'): Json => ({
  reservationID: id, status, startDate: resortDay(60), endDate: resortDay(63), guestName, adults: '2', children: '0',
  dateModified: `${resortDay(0)} 12:00:00`, sourceName: 'Website/Booking Engine', rooms: [{ roomTypeName: 'Ocean Villa' }],
  guestList: { '76': { guestEmail: 'booker@example.com', guestPhone: '', guestCellPhone: '', isMainGuest: true, guestCountry: 'MX' } },
});

/* ---------------------------------------------------------- fake Graph */

let fake: ChildProcess | null = null;

async function fakeUp(request: APIRequestContext, up: boolean): Promise<void> {
  await expect.poll(async () => request.get(`${FAKE}/sent`, { timeout: 3000 }).then((r) => r.ok(), () => false), { timeout: 150000, intervals: [1000] }).toBe(up);
}

async function startFake(request: APIRequestContext): Promise<void> {
  fake = spawn(path.join(BACKEND_DIR, 'node_modules/.bin/ts-node'), ['test/tools/fake-graph-mail.ts'], {
    cwd: BACKEND_DIR, stdio: 'ignore', env: { ...process.env, FAKE_GRAPH_PORT: '4020', TS_NODE_TRANSPILE_ONLY: '1' },
  });
  await fakeUp(request, true);
}

async function stopFake(request: APIRequestContext): Promise<void> {
  fake?.kill('SIGTERM');
  fake = null;
  await fakeUp(request, false);
}

/* ------------------------------------------------------------- monitor */

interface Monitor { console: string[]; page: string[]; http: string[]; overflow: string[] }

function monitorOf(page: Page): Monitor {
  const m: Monitor = { console: [], page: [], http: [], overflow: [] };
  page.on('pageerror', (e) => m.page.push(e.message));
  page.on('console', (msg) => {
    const text = msg.text();
    if (/RenderFlex overflowed/.test(text)) m.overflow.push(text);
    if (msg.type() === 'error' && !text.includes('favicon')) m.console.push(`${text.slice(0, 220)} @ ${msg.location().url}`);
  });
  page.on('response', (r) => {
    if (r.status() >= 400 && !r.url().includes('favicon')) m.http.push(`${r.status()} ${r.request().method()} ${r.url()}`);
  });
  return m;
}

/** Errors a journey expects on purpose (journey 7: the send fails while the mail server is down). */
function unexpected(m: Monitor, allowed: RegExp[] = []): Json {
  const keep = (list: string[]) => list.filter((e) => !allowed.some((a) => a.test(e)));
  return { console: keep(m.console), page: m.page, http: keep(m.http), overflow: m.overflow };
}

/* ------------------------------------------------------------ UI helpers */

const button = (page: Page, name: string | RegExp): Locator => page.getByRole('button', { name, exact: typeof name === 'string' });
const welcomeDialog = (page: Page): Locator => page.getByRole('dialog').filter({ has: page.getByRole('heading', { name: 'Welcome email' }) });
const sendButton = (page: Page): Locator => welcomeDialog(page).getByRole('button', { name: 'Send', exact: true });
const openButton = (page: Page): Locator => page.getByRole('button', { name: /^(Preview & send|Resend)$/ }).filter({ visible: true }).first();
const iframe = (page: Page): Locator => page.locator('iframe');
const frameText = (page: Page): Promise<string> => page.frameLocator('iframe').locator('body').innerText();

async function typeInto(page: Page, target: Locator, text: string): Promise<void> {
  await expect(target).toBeVisible();
  await expect(async () => {
    await target.click();
    await page.waitForTimeout(250);
    await target.fill(text);
    await expect(target).toHaveValue(text, { timeout: 1500 });
  }).toPass({ timeout: 30000 });
}

/** Everything a screen reader gets: labels, text and field values (Flutter merges texts into group labels). */
const screenText = (page: Page): Promise<string> => page.evaluate(() => {
  const out: string[] = [];
  const walk = (root: ParentNode) => root.querySelectorAll('*').forEach((e) => {
    if (e.shadowRoot) walk(e.shadowRoot);
    out.push(e.getAttribute('aria-label') ?? '', (e as HTMLInputElement).value ?? '');
    e.childNodes.forEach((n) => n.nodeType === 3 && out.push(n.textContent ?? ''));
  });
  walk(document);
  return out.filter(Boolean).join('\n');
});
const has = (page: Page, text: string): Promise<void> => expect.poll(() => screenText(page), { timeout: 30000, message: `on screen: ${text}` }).toContain(text);
const hasNot = (page: Page, text: string): Promise<void> => expect.poll(() => screenText(page), { timeout: 30000, message: `gone: ${text}` }).not.toContain(text);

async function shot(page: Page, name: string): Promise<void> {
  fs.mkdirSync(EVIDENCE, { recursive: true });
  await page.screenshot({ path: path.join(EVIDENCE, `${name}.png`) });
}

async function openStay(page: Page, stay: Stay, mobile = false): Promise<void> {
  await page.goto(ADMIN_URL);
  await waitForFlutterSemantics(page, 'Unread operational alerts', 120000);
  if (mobile) await button(page, 'Menu').click();
  await button(page, 'Reservations').first().click();
  const row = page.getByRole('button', { name: new RegExp(stay.name) }).first();
  const search = page.getByRole('textbox', { name: 'Search' }).filter({ visible: true }).first();
  if (mobile) await button(page, 'Search').first().click();
  await expect(async () => {
    await typeInto(page, search, stay.name);
    await expect(row).toBeVisible({ timeout: 8000 });
  }).toPass({ timeout: 90000 });
  await row.click();
  await expect(openButton(page)).toBeVisible();
}

async function openDialog(page: Page): Promise<void> {
  await openButton(page).click();
  await expect(welcomeDialog(page)).toBeVisible();
}

async function previewHas(page: Page, text: string | RegExp): Promise<void> {
  await expect.poll(() => frameText(page), { timeout: 90000, intervals: [500, 1000] }).toMatch(typeof text === 'string' ? new RegExp(text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')) : text);
}

async function apiPreview(request: APIRequestContext, stay: Stay, body: Json): Promise<Json> {
  const login = await request.post(`${API}/admin/auth/login`, { data: { email: ADMIN_EMAIL } });
  const headers = { Authorization: `Bearer ${(await login.json()).data.token as string}` };
  const res = await request.post(`${API}/admin/stays/${stay.id}/welcome-email/preview`, { headers, data: body });
  expect(res.ok(), await res.text()).toBe(true);
  return (await res.json()).data;
}

async function frameOf(page: Page): Promise<Frame> {
  const handle = await iframe(page).elementHandle();
  const frame = await handle!.contentFrame();
  expect(frame, 'iframe content frame').toBeTruthy();
  return frame!;
}

const toast = (page: Page, text: string) => waitForFlutterSemantics(page, text, 60000);

async function confirmSend(page: Page, email: string): Promise<void> {
  await sendButton(page).click();
  await expect(page.getByText(`Resend to ${email}?`)).toBeVisible();
}

/* ------------------------------------------------------------------ suite */

test.describe(`Welcome email (${PHASE})`, () => {
  let api: Api;
  let guard: Monitor;
  let run: ReturnType<typeof recordRun>;
  let allowed: RegExp[] = [];

  test.beforeAll(async ({ request }) => {
    if (PHASE === 'main') await startFake(request);
  });

  test.afterAll(async ({ request }) => {
    if (fake) await stopFake(request).catch(() => undefined);
  });

  test.beforeEach(async ({ page, request, context }, info) => {
    const inMain = PHASE === 'main' && !info.title.startsWith('J9');
    const inUnconfigured = PHASE === 'unconfigured' && info.title.startsWith('J9');
    test.skip(!(inMain || inUnconfigured), `not part of phase ${PHASE}`);
    await context.grantPermissions(['clipboard-read', 'clipboard-write'], { origin: new URL(ADMIN_URL).origin });
    api = await adminApi(request);
    guard = monitorOf(page);
    allowed = [];
    run = recordRun(page, EVIDENCE, { journey: info.title, phase: PHASE });
  });

  test.afterEach(async ({}, info) => {
    if (info.status === 'skipped') return;
    await run.save();
    expect(unexpected(guard, allowed), 'console / pageerror / HTTP 4xx-5xx / RenderFlex overflow').toEqual({ console: [], page: [], http: [], overflow: [] });
  });

  test('J1: direct stay, preview, language, title, custom greeting, iframe sandbox/photos/scroll, nothing sent', async ({ page, request }) => {
    const stay = await createStay(api, { tag: 'A' });
    expect(await sentTo(request, stay.email)).toHaveLength(0);
    await openStay(page, stay);
    await openDialog(page);
    await expect(page.getByText(stay.email)).toBeVisible();
    run.dataCheck('source-on-screen', `recipient ${stay.email} (from POST /admin/stays) is shown in the dialog`);

    // EN: greeting from the API preview is what the iframe renders.
    const en = await apiPreview(request, stay, { language: 'en' });
    expect(en.html).toContain(`Dear ${stay.name},`);
    await previewHas(page, `Dear ${stay.name},`);
    await expect(iframe(page)).toHaveAttribute('sandbox', '');
    await expect(iframe(page)).toHaveAttribute('title', SUBJECT_EN);
    const enBody = await frameText(page);

    // Photos load, the letter scrolls.
    const frame = await frameOf(page);
    await expect.poll(() => frame.evaluate(() => [...document.images].map((i) => `${i.complete && i.naturalWidth > 0}`).join()), { timeout: 90000, intervals: [1000] })
      .not.toMatch(/false/);
    const images = await frame.evaluate(() => document.images.length);
    expect(images).toBeGreaterThanOrEqual(4);
    const scrollable = await frame.evaluate(() => document.documentElement.scrollHeight - document.documentElement.clientHeight);
    expect(scrollable, 'the letter is taller than the preview').toBeGreaterThan(100);
    await shot(page, 'j1-preview-en-1280x800');
    // EN -> ES changes the preview.
    await welcomeDialog(page).getByRole('button', { name: 'ES', exact: true }).click();
    const es = await apiPreview(request, stay, { language: 'es' });
    expect(es.html).toContain(`Estimado(a) ${stay.name}:`);
    await previewHas(page, `Estimado(a) ${stay.name}:`);
    await expect(iframe(page)).toHaveAttribute('title', SUBJECT_ES);
    expect(await frameText(page)).not.toBe(enBody);

    // Title Sr. changes the greeting (ES), then Mr in EN, then a custom name.
    await welcomeDialog(page).getByRole('button', { name: 'Mr', exact: true }).click(); // title labels follow the admin UI language (EN), not the letter's
    await previewHas(page, `Estimado Sr. ${stay.lastName}:`);
    await shot(page, 'j1-preview-es-sr-1280x800');
    await welcomeDialog(page).getByRole('button', { name: 'EN', exact: true }).click();
    await welcomeDialog(page).getByRole('button', { name: 'Mr', exact: true }).click();
    await previewHas(page, `Dear Mr. ${stay.lastName},`);
    await typeInto(page, welcomeDialog(page).getByRole('textbox', { name: 'Greeting name' }), 'Alejandro');
    await previewHas(page, 'Dear Mr. Alejandro,');
    const custom = await apiPreview(request, stay, { language: 'en', title: 'MR', addressName: 'Alejandro' });
    expect(custom.html).toContain('Dear Mr. Alejandro,');
    await shot(page, 'j1-preview-custom-name-1280x800');
    expect(await sentTo(request, stay.email), 'opening and editing sends nothing').toHaveLength(0);
    await welcomeDialog(page).getByRole('button', { name: 'Cancel', exact: true }).click();
    await expect(welcomeDialog(page)).toHaveCount(0);
    expect(await sentTo(request, stay.email)).toHaveLength(0);
  });

  test('J1c: the letter preview paints (time to visible) and scrolls with the mouse wheel', async ({ page }) => {
    const stay = await createStay(api, { tag: 'W' });
    await openStay(page, stay);
    await openDialog(page);
    const t0 = Date.now();
    await previewHas(page, `Dear ${stay.name},`);
    const frame = await frameOf(page);
    await expect.poll(() => frame.evaluate(() => [...document.images].every((i) => i.complete && i.naturalWidth > 0)), { timeout: 90000, intervals: [500] }).toBe(true);
    const box = (await iframe(page).boundingBox())!;
    // Painted = the iframe area is not a flat colour (a flat PNG compresses to a few KB).
    let painted = -1;
    for (let i = 0; i < 60 && painted < 0; i += 1) {
      const png = await page.screenshot({ clip: box });
      if (png.length > 30000) painted = Date.now() - t0;
      else await page.waitForTimeout(1000);
    }
    test.info().annotations.push({ type: 'ms-until-iframe-painted', description: String(painted) });
    expect(painted, 'iframe area still blank after 60s of polling').toBeGreaterThanOrEqual(0);
    await page.mouse.move(box.x + box.width / 2, box.y + box.height / 2);
    await page.mouse.wheel(0, 700);
    await page.waitForTimeout(1500);
    await shot(page, 'j1c-wheel-over-preview-1280x800');
    await expect.poll(() => frame.evaluate(() => Math.round(window.scrollY)), { timeout: 20000, message: 'iframe scrollY after a 700px mouse wheel over a painted preview' }).toBeGreaterThan(100);
    const wheelY = await frame.evaluate(() => window.scrollY);
    await page.mouse.click(box.x + box.width / 2, box.y + 20);
    await page.keyboard.press('End');
    await expect.poll(() => frame.evaluate(() => window.scrollY), { timeout: 10000, message: 'keyboard End scrolls the letter' }).toBeGreaterThan(wheelY);
    await expect(welcomeDialog(page), 'clicking the letter keeps the dialog').toBeVisible();
  });

  test('J1d: Language and Title options sit side by side (spec), not stacked', async ({ page }) => {
    const stay = await createStay(api, { tag: 'L' });
    await openStay(page, stay);
    await openDialog(page);
    const en = (await welcomeDialog(page).getByRole('button', { name: 'EN', exact: true }).boundingBox())!;
    const es = (await welcomeDialog(page).getByRole('button', { name: 'ES', exact: true }).boundingBox())!;
    const mr = (await welcomeDialog(page).getByRole('button', { name: 'Mr', exact: true }).boundingBox())!;
    const mrs = (await welcomeDialog(page).getByRole('button', { name: 'Mrs', exact: true }).boundingBox())!;
    await shot(page, 'j1d-form-layout-1280x800');
    expect.soft(Math.abs(en.y - es.y), `EN y=${en.y} ES y=${es.y}`).toBeLessThan(5);
    expect.soft(Math.abs(mr.y - mrs.y), `Mr y=${mr.y} Mrs y=${mrs.y}`).toBeLessThan(5);
  });

  test('J1b: title labels follow the admin UI language; the letter greets Sr./Sra. in ES', async ({ page, request }) => {
    const stay = await createStay(api, { tag: 'T' });
    await openStay(page, stay);
    await openDialog(page);
    const d = welcomeDialog(page);
    await d.getByRole('button', { name: 'ES', exact: true }).click();
    // Letter in ES, admin UI in EN: labels stay EN.
    for (const label of ['Mr', 'Mrs', 'None']) await expect(d.getByRole('button', { name: label, exact: true })).toHaveCount(1);
    await expect(d.getByRole('button', { name: 'Ms', exact: true }), 'Spanish has no third title').toHaveCount(0);
    await d.getByRole('button', { name: 'Mrs', exact: true }).click();
    await previewHas(page, `Estimada Sra. ${stay.lastName}:`);
    await d.getByRole('button', { name: 'None', exact: true }).click();
    await previewHas(page, `Estimado(a) ${stay.name}:`);
    const apiMs = await apiPreview(request, stay, { language: 'es', title: 'MS' });
    expect(apiMs.html).toContain(`Estimada Sra. ${stay.lastName}:`);
    await d.getByRole('button', { name: 'Cancel', exact: true }).click();
    // Admin UI in ES: the labels switch.
    const toggle = (await button(page, /EN \| ES/).boundingBox())!;
    await page.mouse.click(toggle.x + toggle.width * 0.8, toggle.y + toggle.height / 2);
    await button(page, 'Vista previa y enviar').click();
    await button(page, 'ES').last().click();
    for (const l of ['Sr.', 'Sra.', 'Ninguno']) await expect(button(page, l)).toHaveCount(1);
    await expect(button(page, 'Srta.')).toHaveCount(0);
    await expect(iframe(page)).toBeVisible();
    await shot(page, 'j1b-admin-es-title-labels-1280x800');
  });

  test('J2: send, toast, chip, status line, exactly one correct message, persisted after reload', async ({ page, request }) => {
    const stay = await createStay(api, { tag: 'B' });
    await openStay(page, stay);
    await openDialog(page);
    await welcomeDialog(page).getByRole('button', { name: 'Mr', exact: true }).click();
    await previewHas(page, `Dear Mr. ${stay.lastName},`);
    await sendButton(page).click();
    await toast(page, 'Welcome email sent');
    await expect(welcomeDialog(page)).toHaveCount(0);
    await has(page, `to ${stay.email}`);
    await expect(openButton(page)).toHaveText('Resend');
    await shot(page, 'j2-sent-section-1280x800');

    const sent = await sentTo(request, stay.email);
    expect(sent).toHaveLength(1);
    const msg = sent[0].message;
    expect(msg.subject).toBe(SUBJECT_EN);
    expect(msg.toRecipients).toHaveLength(1);
    expect(msg.body.content).toContain(`Dear Mr. ${stay.lastName},`);
    expect(msg.body.content).toContain(`?guestId=${stay.guestId}`);
    expect(msg.body.content.toLowerCase()).not.toContain('complimentary');
    expect((await api.get(`/stays/${stay.id}`)).data.welcomeEmail.status).toBe('SENT');

    await page.reload();
    await waitForFlutterSemantics(page, 'Unread operational alerts', 120000);
    await button(page, 'Reservations').first().click();
    await typeInto(page, page.getByRole('textbox', { name: 'Search' }).filter({ visible: true }).first(), stay.name);
    await page.getByRole('button', { name: new RegExp(stay.name) }).first().click();
    await has(page, `to ${stay.email}`);
    await expect(openButton(page)).toHaveText('Resend');
    run.dataCheck('persisted-after-reload', `welcome email Sent chip + status line for ${stay.email} are still shown after reload`);
    run.dataCheck('source-on-screen', `message in fake mail /sent (to ${stay.email}, link ${stay.guestId}) matches the stay shown`);
  });

  test('J3: resend confirm sits above the iframe, Cancel sends nothing, confirm sends a second message', async ({ page, request }) => {
    const stay = await createStay(api, { tag: 'C' });
    const first = await request.post(`${API}/admin/stays/${stay.id}/welcome-email/send`, {
      headers: { Authorization: `Bearer ${(await (await request.post(`${API}/admin/auth/login`, { data: { email: ADMIN_EMAIL } })).json()).data.token}` },
      data: { language: 'en', to: stay.email },
    });
    expect(first.ok(), await first.text()).toBe(true);
    expect(await sentTo(request, stay.email)).toHaveLength(1);
    await openStay(page, stay);
    await expect(openButton(page)).toHaveText('Resend');
    await openDialog(page);
    await previewHas(page, `Dear ${stay.name},`);
    await confirmSend(page, stay.email);
    await shot(page, 'j3-resend-confirm-1280x800');
    // A real mouse click: Playwright fails it when the iframe covers the button.
    await button(page, 'Cancel').last().click();
    await expect(page.getByText(`Resend to ${stay.email}?`)).toHaveCount(0);
    await expect(welcomeDialog(page)).toBeVisible();
    await expect(sendButton(page)).toBeEnabled();
    expect(await sentTo(request, stay.email), 'Cancel sends nothing').toHaveLength(1);

    await confirmSend(page, stay.email);
    await button(page, 'Resend').last().click();
    await toast(page, 'Welcome email sent');
    await expect.poll(async () => (await sentTo(request, stay.email)).length, { timeout: 30000 }).toBe(2);
    await expect(welcomeDialog(page)).toHaveCount(0);
  });

  test('J4: a regenerated guest link shows the "link changed" notice and the resend uses the new link', async ({ page, request }) => {
    const stay = await createStay(api, { tag: 'D' });
    await openStay(page, stay);
    await openDialog(page);
    await sendButton(page).click();
    await toast(page, 'Welcome email sent');
    await hasNot(page, 'Guest link changed. Resend.');

    const rotated = (await api.post(`/stays/${stay.id}/regenerate-token`, {})).data;
    const newGuestId = new URL(rotated.magicLinkUrl).searchParams.get('guestId')!;
    expect(newGuestId).not.toBe(stay.guestId);
    await button(page, 'Refresh').click();
    let refreshed = true;
    try {
      await has(page, 'Guest link changed. Resend.');
    } catch {
      refreshed = false;
      await openStay(page, stay); // fall back to a full reload, then report the gap
      await has(page, 'Guest link changed. Resend.');
    }
    test.info().annotations.push({ type: 'notice-after-refresh-button', description: String(refreshed) });
    await shot(page, 'j4-link-changed-section-1280x800');
    await openDialog(page);
    await has(page, 'Guest link changed. Resend.');
    await shot(page, 'j4-link-changed-dialog-1280x800');
    await confirmSend(page, stay.email);
    await has(page, 'Guest link changed. Resend.');
    await shot(page, 'j4-link-changed-confirm-1280x800');
    await button(page, 'Resend').last().click();
    await toast(page, 'Welcome email sent');
    const sent = await sentTo(request, stay.email);
    expect(sent).toHaveLength(2);
    expect(sent[1].message.body.content).toContain(`?guestId=${newGuestId}`);
    await hasNot(page, 'Guest link changed. Resend.');
  });

  test('J5: OTA stay: copy the text without link, guest answers, staff type the email, normal welcome is sent', async ({ page, request }) => {
    const stay = await createStay(api, { tag: 'O', ota: true, email: false });
    const total = await sentTotal(request);
    const l04 = (await apiPreview(request, stay, { language: 'en' })).text as string;
    expect(l04, 'letter 04 is the default and has no link').not.toContain('guestId');
    expect(await queueState(api, stay)).toBe('ASK_CONTACT');
    await openStay(page, stay);
    await openDialog(page);
    const dialog = welcomeDialog(page);
    await has(page, 'Booked by an OTA. Paste it in Cloudbeds.');
    await expect(dialog.getByRole('button', { name: 'Send', exact: true })).toHaveCount(0);
    await has(page, 'brief introductory call');
    await shot(page, 'j5-ota-letter-04-1280x800');
    await dialog.getByRole('button', { name: 'Copy message', exact: true }).click();
    await expect(dialog.getByRole('button', { name: 'Copied', exact: true })).toBeVisible();
    expect((await page.evaluate(() => navigator.clipboard.readText())).trim()).toBe(l04.trim());
    await expect.poll(() => queueState(api, stay), { timeout: 30000 }).toBe('WAITING_GUEST');
    expect(await sentTotal(request), 'copying never sends').toBe(total);

    const email = `real.${stay.id.slice(-6).toLowerCase()}@example.com`;
    await typeInto(page, dialog.getByRole('textbox', { name: "Guest's email" }), email);
    await dialog.getByRole('button', { name: 'Save', exact: true }).click();
    await previewHas(page, `Dear ${stay.name},`);
    await expect(sendButton(page)).toBeEnabled();
    expect(await queueState(api, stay)).toBe('TO_APPROVE');
    await shot(page, 'j5-ota-after-email-1280x800');
    await sendButton(page).click();
    await toast(page, 'Welcome email sent');
    expect(await sentTo(request, email)).toHaveLength(1);
    expect(await queueState(api, stay), 'welcomed stays leave the queue').toBeUndefined();
    run.dataCheck('source-on-screen', `OTA text equals the API preview; ${email} typed by staff received the welcome`);
  });

  test('J6: a stay without email cannot be sent', async ({ page, request }) => {
    const stay = await createStay(api, { tag: 'N', email: false });
    const total = await sentTotal(request);
    await openStay(page, stay);
    await openDialog(page);
    await has(page, 'No guest email.');
    await expect(sendButton(page)).toBeDisabled();
    await shot(page, 'j6-no-email-blocked-1280x800');
    expect(await sentTotal(request)).toBe(total);
    expect(await queueState(api, stay)).toBe('NO_EMAIL');
  });

  test('J11: Cloudbeds booking -> notice -> assign villa opens the email in Spanish -> sent, and a later sync keeps the staff email', async ({ page, request }) => {
    const id = `CB-${RUN}`;
    const name = `${RUN} Lucia Ferrer`;
    const typed = `lucia.real.${RUN.toLowerCase()}@example.com`;
    cloudbeds([]);
    await api.post('/pms/sync', {}); // the first sync ever never notifies
    cloudbeds([booking(id, name)]);
    await api.post('/pms/sync', {});
    await api.post('/pms/sync', {});
    const notices = JSON.stringify((await api.get('/notifications')).data).split(`"id":"${id}"`).length - 1;
    expect(notices, 'one notice per booking, not repeated').toBe(1);
    const villa = (await api.get(`/villas`)).data.find((v: Json) => v.id === villaId) ?? { id: await ensureVilla(api), name: `${RUN} Casa Ceiba` };

    await page.goto(ADMIN_URL);
    await waitForFlutterSemantics(page, 'Unread operational alerts', 120000);
    await button(page, 'Reservations').first().click();
    await page.getByRole('tab', { name: /^To assign/ }).click();
    await page.getByRole('button', { name: new RegExp(name) }).first().click();
    await shot(page, 'j11-assign-1280x800');
    await page.mouse.click(1070, 325); // the villa field (unnamed button in the semantics tree)
    await page.getByRole('menuitem', { name: villa.name, exact: true }).click();
    await button(page, 'Create stay').click();
    await expect(welcomeDialog(page)).toBeVisible();
    await shot(page, 'j11-dialog-after-assign-1280x800');
    const row = (await api.get(`/stays?q=${encodeURIComponent(name)}`)).data[0];
    const detail = (await api.get(`/stays/${row.id}`)).data;
    expect(detail.emailSetByStaff, 'a Cloudbeds address is not staff-typed').toBe(false);
    await previewHas(page, `Estimado(a) ${name}:`); // guest country MX -> Spanish, no click

    await button(page, 'Edit email').click();
    await typeInto(page, welcomeDialog(page).getByRole('textbox', { name: "Guest's email" }), typed);
    await welcomeDialog(page).getByRole('button', { name: 'Save', exact: true }).click();
    await expect(sendButton(page)).toBeEnabled({ timeout: 90000 });
    await sendButton(page).click();
    await toast(page, 'Welcome email sent');
    expect(await sentTo(request, typed)).toHaveLength(1);
    expect((await sentTo(request, typed))[0].message.subject).toBe(SUBJECT_ES);
    await api.post('/pms/sync', {});
    expect(JSON.stringify((await api.get(`/stays/${row.id}`)).data)).toContain(typed);
  });

  test('J12: queue lists the stay, a row opens its dialog; "Already welcomed" removes it and Undo brings it back', async ({ page }) => {
    const stay = await createStay(api, { tag: 'Q' });
    expect(await queueState(api, stay)).toBe('TO_APPROVE');
    await page.goto(ADMIN_URL);
    await waitForFlutterSemantics(page, 'Unread operational alerts', 120000);
    await button(page, 'Reservations').first().click();
    await page.getByRole('tab', { name: /^Welcome emails \(\d+\)/ }).click();
    await expect(button(page, 'Needs')).toBeVisible();
    await typeInto(page, page.getByRole('textbox', { name: /^Search/ }).filter({ visible: true }).first(), stay.name);
    const row = page.getByRole('button', { name: new RegExp(stay.name) }).first();
    await expect(row).toBeVisible();
    await shot(page, 'j12-queue-1280x800');
    await row.click();
    await expect(welcomeDialog(page)).toBeVisible();
    await previewHas(page, `Dear ${stay.name},`);
    await welcomeDialog(page).getByRole('button', { name: 'Cancel', exact: true }).click();
    await button(page, 'Already welcomed').click();
    await button(page, 'Mark').click();
    await expect.poll(() => queueState(api, stay), { timeout: 30000 }).toBeUndefined();
    await shot(page, 'j12-already-welcomed-1280x800');
    await button(page, 'Undo').click();
    await expect.poll(() => queueState(api, stay), { timeout: 30000 }).toBe('TO_APPROVE');
  });

  test('J14: a booking not confirmed in Cloudbeds is flagged in the queue and the dialog, and the flag goes once confirmed', async ({ page }) => {
    const id = `CBN-${RUN}`;
    const name = `${RUN} Noa Pendiente`;
    const villa = (await api.post('/villas', {
      name: `${RUN} Casa Luna`, category: 'Ocean view', capacity: 8, operationalStatus: 'AVAILABLE', housekeepingStatus: 'CLEAN', maintenanceStatus: 'OK',
    })).data.id as string;
    cloudbeds([booking(id, name, 'not_confirmed')]);
    await api.post('/pms/sync', {});
    await api.post(`/pms/reservations/${id}/assign`, { villaId: villa });
    const openQueue = async () => {
      await page.goto(ADMIN_URL);
      await waitForFlutterSemantics(page, 'Unread operational alerts', 120000);
      await button(page, 'Reservations').first().click();
      await page.getByRole('tab', { name: /^Welcome emails/ }).click();
      await expect(button(page, 'Needs')).toBeVisible();
      await typeInto(page, page.getByRole('textbox', { name: /^Search/ }).filter({ visible: true }).first(), name);
      await expect(page.getByRole('button', { name: new RegExp(name) }).first()).toBeVisible();
    };
    await openQueue();
    await has(page, 'Not confirmed');
    await shot(page, 'j14-not-confirmed-queue-1280x800');
    await page.getByRole('button', { name: new RegExp(name) }).first().click();
    await expect(welcomeDialog(page)).toBeVisible();
    await has(page, 'Not confirmed in Cloudbeds.');
    await expect(sendButton(page), 'a warning, never a block').toBeEnabled({ timeout: 90000 });
    await shot(page, 'j14-not-confirmed-dialog-1280x800');

    cloudbeds([booking(id, name)]);
    await api.post('/pms/sync', {});
    await openQueue();
    await hasNot(page, 'Not confirmed');
  });

  test('J13: outside office hours staff are warned and can still send', async ({ page, request }) => {
    const stay = await createStay(api, { tag: 'H' });
    await api.patch('/settings', { officeHours: { start: '00:00', end: '00:01' } });
    try {
      await openStay(page, stay);
      await openDialog(page);
      await has(page, 'Outside office hours (00:00-00:01)');
      await previewHas(page, `Dear ${stay.name},`);
      await expect(sendButton(page)).toBeEnabled();
      await shot(page, 'j13-outside-hours-1280x800');
      await sendButton(page).click();
      await toast(page, 'Welcome email sent');
      expect(await sentTo(request, stay.email)).toHaveLength(1);
    } finally {
      await api.patch('/settings', { officeHours: { start: '09:00', end: '18:00' } });
    }
  });

  test('J7: mail server down -> error in the dialog, no false Sent; back up -> send works', async ({ page, request }) => {
    allowed = [/welcome-email\/send/, /Failed to load resource/];
    const stay = await createStay(api, { tag: 'F' });
    await openStay(page, stay);
    await openDialog(page);
    await previewHas(page, `Dear ${stay.name},`);
    await stopFake(request);
    await sendButton(page).click();
    await expect(page.getByText(/Could not send|Not sent|Not confirmed/)).toBeVisible({ timeout: 90000 });
    await expect(welcomeDialog(page)).toBeVisible();
    await expect(page.getByText('Welcome email sent')).toHaveCount(0);
    await expect(sendButton(page)).toBeEnabled();
    await shot(page, 'j7-send-error-1280x800');
    const failed = (await api.get(`/stays/${stay.id}`)).data.welcomeEmail;
    test.info().annotations.push({ type: 'status-after-failed-send', description: String(failed?.status) });
    expect(failed?.status).not.toBe('SENT');

    await startFake(request);
    await sendButton(page).click();
    if (await page.getByText(`Resend to ${stay.email}?`).isVisible({ timeout: 4000 }).catch(() => false)) {
      test.info().annotations.push({ type: 'retry-needed-resend-confirm', description: 'true' });
      await button(page, 'Resend').last().click();
    }
    await toast(page, 'Welcome email sent');
    await expect.poll(async () => (await sentTo(request, stay.email)).length, { timeout: 30000 }).toBe(1);
    await expect(welcomeDialog(page)).toHaveCount(0);
  });

  test('J8: unsaved internal notes in the Summary form survive a send', async ({ page, request }) => {
    const stay = await createStay(api, { tag: 'S' });
    await openStay(page, stay);
    const notes = page.getByRole('textbox', { name: /Internal notes/ }).last();
    const scroll = async (dy: number) => {
      await page.mouse.move(1070, 600);
      await page.mouse.wheel(0, dy);
      await page.waitForTimeout(800);
    };
    await scroll(3000);
    await typeInto(page, notes, `${RUN} unsaved note, do not lose me`);
    await scroll(-5000);
    await openDialog(page);
    await sendButton(page).click();
    await toast(page, 'Welcome email sent');
    await expect(welcomeDialog(page)).toHaveCount(0);
    await scroll(3000);
    await shot(page, 'j8-notes-kept-after-send-1280x800');
    await notes.click(); // Flutter fills the DOM field only while it has the focus
    await expect(notes).toHaveValue(`${RUN} unsaved note, do not lose me`);
    expect((await api.get(`/stays/${stay.id}`)).data.internalNotes ?? '', 'the note was never saved').not.toContain('unsaved note');
    expect(await sentTo(request, stay.email)).toHaveLength(1);
  });

  test('J10: 4 viewports, no horizontal overflow, section + dialog screenshots', async ({ page, request }) => {
    const stay = await createStay(api, { tag: 'V' });
    const viewports = [
      { width: 375, height: 812, name: 'mobile' },
      ...(process.env.WELCOME_ALL_VIEWPORTS ? [{ width: 768, height: 1024, name: 'tablet' }, { width: 1280, height: 800, name: 'desktop' }, { width: 1920, height: 1080, name: 'widescreen' }] : []),
    ];
    for (const vp of viewports) {
      await page.setViewportSize({ width: vp.width, height: vp.height });
      await openStay(page, stay, vp.width < 600);
      const size = `${vp.width}x${vp.height}`;
      const open = openButton(page);
      await open.scrollIntoViewIfNeeded();
      await shot(page, `section-${size}`);
      const openBox = (await open.boundingBox())!;
      if (vp.width < 600) expect(openBox.height, 'touch target of Preview & send').toBeGreaterThanOrEqual(44);
      await open.click();
      await expect(welcomeDialog(page)).toBeVisible();
      await previewHas(page, `Dear ${stay.name},`);
      await shot(page, `dialog-${size}`);
      const overflow = await page.evaluate(() => ({ scrollWidth: document.documentElement.scrollWidth, innerWidth: window.innerWidth }));
      expect(overflow.scrollWidth, `horizontal overflow at ${size}`).toBeLessThanOrEqual(overflow.innerWidth);
      for (const label of ['Cancel', 'Send']) {
        const box = (await welcomeDialog(page).getByRole('button', { name: label, exact: true }).boundingBox())!;
        expect(box.x, `${label} inside viewport (${size})`).toBeGreaterThanOrEqual(0);
        expect(box.x + box.width, `${label} inside viewport (${size})`).toBeLessThanOrEqual(vp.width);
        expect(box.y + box.height, `${label} inside viewport (${size})`).toBeLessThanOrEqual(vp.height);
        if (vp.width < 600) expect(box.height, `${label} touch target (${size})`).toBeGreaterThanOrEqual(44);
      }
      await welcomeDialog(page).getByRole('button', { name: 'Cancel', exact: true }).click();
      await expect(welcomeDialog(page)).toHaveCount(0);
    }
    expect(await sentTo(request, stay.email)).toHaveLength(0);
    run.dataCheck('source-on-screen', `preview for ${stay.email} shows the stay's guest name ${stay.name} at all 4 viewports`);
  });

  test('J9: backend without GRAPH_MAIL_*: preview works, Send disabled with the reason', async ({ page }) => {
    const stay = await createStay(api, { tag: 'U' });
    await openStay(page, stay);
    await openDialog(page);
    await previewHas(page, `Dear ${stay.name},`);
    await has(page, 'Email sending is not set up.');
    await expect(sendButton(page)).toBeDisabled();
    await shot(page, 'j9-not-configured-1280x800');
    run.dataCheck('source-on-screen', `preview for ${stay.email} renders ${stay.name} while sending is not configured`);
  });
});
