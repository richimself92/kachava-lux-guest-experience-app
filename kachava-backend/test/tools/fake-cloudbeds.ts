/**
 * Local stand-in for Cloudbeds `getReservations`, `getRooms` and `getRatePlans` (black-box tests only;
 * never deployed).
 *
 *   FAKE_CLOUDBEDS_PORT=4010 FAKE_CLOUDBEDS_API_KEY=local-key \
 *     npx ts-node test/tools/fake-cloudbeds.ts ./reservations.json [./rooms.json] [./rate-plans.json]
 *
 * Then run the backend with CLOUDBEDS_BASE_URL=http://127.0.0.1:4010/api/v1.3 and
 * CLOUDBEDS_API_KEY=local-key. The JSON files (an array of reservations, an array of rooms
 * `{roomID, roomName, roomTypeName, maxGuests}`, an array of rate plans `{rateID, promoCode}`) are re-read
 * on each request; a missing file = none.
 */
import * as fs from 'fs';
import { createServer, IncomingMessage, Server, ServerResponse } from 'http';

export interface FakeCloudbedsOptions {
  file: string;
  roomsFile?: string;
  ratePlansFile?: string;
  port: number;
  apiKey: string;
}

const DEFAULT_PORT = 4010;
const DEFAULT_API_KEY = 'local-cloudbeds-key';
const RESERVATIONS_ROUTE = '/api/v1.3/getReservations';
const ROOMS_ROUTE = '/api/v1.3/getRooms';
const RATE_PLANS_ROUTE = '/api/v1.3/getRatePlans';
const ROUTES = [RESERVATIONS_ROUTE, ROOMS_ROUTE, RATE_PLANS_ROUTE];
const PROPERTY_ID = '668083';

export function startFakeCloudbeds(options: FakeCloudbedsOptions): Promise<Server> {
  const server = createServer((req, res) => handle(req, res, options));
  return new Promise((resolve) => server.listen(options.port, '127.0.0.1', () => resolve(server)));
}

function handle(req: IncomingMessage, res: ServerResponse, options: FakeCloudbedsOptions): void {
  const url = new URL(req.url ?? '/', 'http://localhost');
  const known = ROUTES.includes(url.pathname);
  if (req.method !== 'GET' || !known) return send(res, 404, { success: false, message: 'Not found' });
  if (req.headers['x-api-key'] !== options.apiKey) return send(res, 401, { success: false, message: 'Invalid API key' });
  if (url.pathname === RATE_PLANS_ROUTE) return send(res, 200, { success: true, data: ratePlans(options, url) });
  if (url.pathname === ROOMS_ROUTE) {
    const rooms = slicePage(readArray(options.roomsFile), url);
    return send(res, 200, { success: true, data: [{ propertyID: PROPERTY_ID, rooms: rooms.data }], ...rooms.counts });
  }
  const reservations = slicePage(readArray(options.file), url);
  send(res, 200, { success: true, data: reservations.data, ...reservations.counts });
}

/** Rate plans of the file; `promoCode` (comma list) keeps only those codes, like Cloudbeds. */
function ratePlans(options: FakeCloudbedsOptions, url: URL): unknown[] {
  const codes = (url.searchParams.get('promoCode') ?? '').split(',').filter(Boolean);
  const all = readArray(options.ratePlansFile) as Array<{ promoCode?: string | null }>;
  return codes.length === 0 ? all : all.filter((plan) => codes.includes(plan.promoCode ?? ''));
}

function readArray(file: string | undefined): unknown[] {
  return file ? (JSON.parse(fs.readFileSync(file, 'utf8')) as unknown[]) : [];
}

function slicePage(all: unknown[], url: URL) {
  const pageSize = Number(url.searchParams.get('pageSize') ?? 100);
  const pageNumber = Number(url.searchParams.get('pageNumber') ?? 1);
  const data = all.slice((pageNumber - 1) * pageSize, pageNumber * pageSize);
  return { data, counts: { count: data.length, total: all.length } };
}

function send(res: ServerResponse, status: number, body: unknown): void {
  res.writeHead(status, { 'Content-Type': 'application/json' });
  res.end(JSON.stringify(body));
}

if (require.main === module) {
  const [file, roomsFile, ratePlansFile] = process.argv.slice(2);
  if (!file) {
    console.error('Usage: ts-node test/tools/fake-cloudbeds.ts <reservations.json> [rooms.json] [rate-plans.json]');
    process.exit(1);
  }
  const port = Number(process.env.FAKE_CLOUDBEDS_PORT || DEFAULT_PORT);
  const apiKey = process.env.FAKE_CLOUDBEDS_API_KEY || DEFAULT_API_KEY;
  void startFakeCloudbeds({ file, roomsFile, ratePlansFile, port, apiKey }).then(() => {
    console.log(`Fake Cloudbeds on http://127.0.0.1:${port}/api/v1.3 (x-api-key: ${apiKey}) serving ${file}`);
  });
}
