import { ReservationSource } from '../domain/stays/reservation-source';

/**
 * ADR-015: one sample stay per reservation source on the LOCAL stack, printing each guest link, to see
 * the package and à la carte portals side by side. A DRY RUN unless `--apply`; refuses any API that is
 * not localhost (it never touches production).
 *
 *   npm run sample:source-stays:local [-- --apply] [-- --api http://127.0.0.1:3001/api/v1]
 */
export interface SampleStay {
  source: ReservationSource;
  body: Record<string, unknown> & { source: ReservationSource; checkIn: string; checkOut: string };
}

export interface AdminApi {
  villas(): Promise<Array<{ villaId: string; name: string }>>;
  /** Creates the stay; resolves its guest magic link. */
  createStay(body: Record<string, unknown>): Promise<string>;
}

const SOURCES: Array<{ source: ReservationSource; guestName: string; extra: Record<string, string> }> = [
  { source: 'OTA', guestName: 'Sample OTA Guest', extra: { otaChannel: 'BOOKING_COM' } },
  { source: 'MARKETING_AGENCY', guestName: 'Sample Agency Guest', extra: { agencyName: 'Sample Agency' } },
  { source: 'DIRECT_STANDARD', guestName: 'Sample Direct Guest', extra: {} },
  { source: 'DIRECT_VPO', guestName: 'Sample VPO Guest', extra: {} },
];
/** Far enough ahead to miss real bookings; one week apart so the villa is free. */
const FIRST_DAY_OFFSET = 90;
const DAYS_APART = 7;
const NIGHTS = 3;

function addDays(day: string, days: number): string {
  const date = new Date(`${day}T00:00:00Z`);
  date.setUTCDate(date.getUTCDate() + days);
  return date.toISOString().slice(0, 10);
}

export function samplePlan(villaId: string, today: string): SampleStay[] {
  return SOURCES.map(({ source, guestName, extra }, i) => {
    const checkIn = addDays(today, FIRST_DAY_OFFSET + i * DAYS_APART);
    return {
      source,
      body: { guestName, villaId, checkIn, checkOut: addDays(checkIn, NIGHTS), adultsCount: 2, source, ...extra },
    };
  });
}

export function assertLocalApi(url: string): void {
  const host = new URL(url).hostname;
  if (host !== '127.0.0.1' && host !== 'localhost') {
    throw new Error(`Refusing ${url}: sample stays are for the local stack only`);
  }
}

export async function createSampleStays(
  api: AdminApi,
  today: string,
  options: { apply: boolean },
): Promise<Array<{ source: ReservationSource; guestName: string; magicLinkUrl: string | null }>> {
  const [villa] = await api.villas();
  if (!villa) throw new Error('No villas: provision the local catalog first');
  const results = [];
  for (const { source, body } of samplePlan(villa.villaId, today)) {
    const magicLinkUrl = options.apply ? await api.createStay(body) : null;
    results.push({ source, guestName: String(body.guestName), magicLinkUrl });
  }
  return results;
}

/** The admin API with the local silent staff login (dev stacks only). */
export async function httpAdminApi(baseUrl: string, email: string): Promise<AdminApi> {
  assertLocalApi(baseUrl);
  const login = await call(baseUrl, '/admin/auth/login', { method: 'POST', body: { email } });
  const auth = { Authorization: `Bearer ${login.token}` };
  return {
    villas: async () => (await call(baseUrl, '/admin/villas', { headers: auth })) as never,
    createStay: async (body) => (await call(baseUrl, '/admin/stays', { method: 'POST', body, headers: auth })).magicLinkUrl,
  };
}

async function call(
  baseUrl: string,
  path: string,
  init: { method?: string; body?: object; headers?: Record<string, string> },
): Promise<Record<string, string>> {
  const res = await fetch(`${baseUrl}${path}`, {
    method: init.method ?? 'GET',
    headers: { 'Content-Type': 'application/json', ...init.headers },
    body: init.body ? JSON.stringify(init.body) : undefined,
  });
  const json = (await res.json()) as { data?: unknown; message?: unknown };
  if (!res.ok) throw new Error(`${init.method ?? 'GET'} ${path} → ${res.status} ${JSON.stringify(json.message)}`);
  return json.data as Record<string, string>;
}

function argValue(argv: string[], flag: string, fallback: string): string {
  const i = argv.indexOf(flag);
  return i >= 0 && argv[i + 1] ? argv[i + 1] : fallback;
}

async function main(): Promise<void> {
  const argv = process.argv.slice(2);
  const apply = argv.includes('--apply');
  const api = await httpAdminApi(
    argValue(argv, '--api', 'http://127.0.0.1:3001/api/v1'),
    argValue(argv, '--email', 'admin@kachava.local'),
  );
  const today = new Date().toISOString().slice(0, 10);
  const results = await createSampleStays(api, today, { apply });
  process.stdout.write(`${apply ? 'Created' : 'DRY RUN (add --apply to create)'}:\n`);
  for (const r of results) process.stdout.write(`  ${r.source.padEnd(17)} ${r.guestName.padEnd(20)} ${r.magicLinkUrl ?? ''}\n`);
}

if (require.main === module) {
  main().catch((error: unknown) => {
    process.stderr.write(`[sample-source-stays] ${error instanceof Error ? error.message : String(error)}\n`);
    process.exitCode = 1;
  });
}
