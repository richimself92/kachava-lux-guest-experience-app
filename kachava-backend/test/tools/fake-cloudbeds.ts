/**
 * Local stand-in for Cloudbeds `getReservations` (black-box tests only; never deployed).
 *
 *   FAKE_CLOUDBEDS_PORT=4010 FAKE_CLOUDBEDS_API_KEY=local-key \
 *     npx ts-node test/tools/fake-cloudbeds.ts ./reservations.json
 *
 * Then run the backend with CLOUDBEDS_BASE_URL=http://127.0.0.1:4010/api/v1.3 and
 * CLOUDBEDS_API_KEY=local-key. The JSON file (an array of reservations) is re-read on each request.
 */
import * as fs from 'fs';
import { createServer, IncomingMessage, Server, ServerResponse } from 'http';

export interface FakeCloudbedsOptions {
  file: string;
  port: number;
  apiKey: string;
}

const DEFAULT_PORT = 4010;
const DEFAULT_API_KEY = 'local-cloudbeds-key';
const ROUTE = '/api/v1.3/getReservations';

export function startFakeCloudbeds(options: FakeCloudbedsOptions): Promise<Server> {
  const server = createServer((req, res) => handle(req, res, options));
  return new Promise((resolve) => server.listen(options.port, '127.0.0.1', () => resolve(server)));
}

function handle(req: IncomingMessage, res: ServerResponse, options: FakeCloudbedsOptions): void {
  const url = new URL(req.url ?? '/', 'http://localhost');
  if (req.method !== 'GET' || url.pathname !== ROUTE) return send(res, 404, { success: false, message: 'Not found' });
  if (req.headers['x-api-key'] !== options.apiKey) return send(res, 401, { success: false, message: 'Invalid API key' });
  const all = JSON.parse(fs.readFileSync(options.file, 'utf8')) as unknown[];
  const pageSize = Number(url.searchParams.get('pageSize') ?? 100);
  const pageNumber = Number(url.searchParams.get('pageNumber') ?? 1);
  const data = all.slice((pageNumber - 1) * pageSize, pageNumber * pageSize);
  send(res, 200, { success: true, data, count: data.length, total: all.length });
}

function send(res: ServerResponse, status: number, body: unknown): void {
  res.writeHead(status, { 'Content-Type': 'application/json' });
  res.end(JSON.stringify(body));
}

if (require.main === module) {
  const file = process.argv[2];
  if (!file) {
    console.error('Usage: ts-node test/tools/fake-cloudbeds.ts <reservations.json>');
    process.exit(1);
  }
  const port = Number(process.env.FAKE_CLOUDBEDS_PORT || DEFAULT_PORT);
  const apiKey = process.env.FAKE_CLOUDBEDS_API_KEY || DEFAULT_API_KEY;
  void startFakeCloudbeds({ file, port, apiKey }).then(() => {
    console.log(`Fake Cloudbeds on http://127.0.0.1:${port}/api/v1.3 (x-api-key: ${apiKey}) serving ${file}`);
  });
}
