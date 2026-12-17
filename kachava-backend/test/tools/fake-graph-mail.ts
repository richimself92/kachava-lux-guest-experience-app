/**
 * Local stand-in for the Microsoft sign-in and Graph `sendMail` (black-box tests only; never deployed).
 * Nothing leaves the machine: accepted emails are kept in memory and listed at `GET /sent`.
 *
 *   npx ts-node test/tools/fake-graph-mail.ts
 *
 * Then run the backend with GRAPH_MAIL_LOGIN_BASE_URL and GRAPH_MAIL_GRAPH_BASE_URL set to
 * http://127.0.0.1:4020, and any GRAPH_MAIL_TENANT_ID, GRAPH_MAIL_CLIENT_ID, GRAPH_MAIL_CLIENT_SECRET
 * and GRAPH_MAIL_SENDER.
 */
import { createServer, IncomingMessage } from 'http';

const PORT = Number(process.env.FAKE_GRAPH_PORT ?? 4020);
const sent: unknown[] = [];

async function bodyOf(req: IncomingMessage): Promise<string> {
  const chunks: Buffer[] = [];
  for await (const chunk of req) chunks.push(chunk as Buffer);
  return Buffer.concat(chunks).toString('utf8');
}

createServer(async (req, res) => {
  const body = await bodyOf(req);
  const answer = (status: number, value?: unknown) => {
    res.writeHead(status, { 'Content-Type': 'application/json' });
    res.end(value === undefined ? undefined : JSON.stringify(value));
  };
  if (req.method === 'GET' && req.url === '/sent') return answer(200, sent);
  if (req.method === 'POST' && req.url?.endsWith('/oauth2/v2.0/token')) return answer(200, { access_token: 'local', expires_in: 3600 });
  if (req.method === 'POST' && req.url?.endsWith('/sendMail')) {
    sent.push(JSON.parse(body));
    return answer(202);
  }
  return answer(404, {});
}).listen(PORT, '127.0.0.1', () => process.stdout.write(`Fake Graph mail on http://127.0.0.1:${PORT}\n`));
