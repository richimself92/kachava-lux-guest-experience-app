import * as fs from 'fs';
import { AddressInfo } from 'net';
import * as os from 'os';
import * as path from 'path';
import { Server } from 'http';
import { CloudbedsClient } from '../../src/infrastructure/pms/cloudbeds.client';
import { startFakeCloudbeds } from '../tools/fake-cloudbeds';
import { cloudbedsReservation } from '../support/cloudbeds-fixtures';

describe('fake Cloudbeds server (local black-box tests)', () => {
  let server: Server;
  let baseUrl: string;
  let file: string;
  let roomsFile: string;
  let ratePlansFile: string;

  beforeEach(async () => {
    file = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'cb-')), 'reservations.json');
    const items = Array.from({ length: 101 }, (_, i) => cloudbedsReservation({ reservationID: `R${i}` }));
    fs.writeFileSync(file, JSON.stringify(items));
    roomsFile = path.join(path.dirname(file), 'rooms.json');
    fs.writeFileSync(roomsFile, JSON.stringify([{ roomID: '668083-0', roomName: 'KAN(1)', roomTypeName: 'Villa', maxGuests: 6 }]));
    ratePlansFile = path.join(path.dirname(file), 'rate-plans.json');
    fs.writeFileSync(ratePlansFile, JSON.stringify([
      { rateID: '901', promoCode: 'KACHAVAVPO' },
      { rateID: '100', promoCode: null },
    ]));
    server = await startFakeCloudbeds({ file, roomsFile, ratePlansFile, port: 0, apiKey: 'local-key' });
    baseUrl = `http://127.0.0.1:${(server.address() as AddressInfo).port}/api/v1.3`;
  });

  afterEach(() => new Promise<void>((resolve) => server.close(() => resolve())));

  it('test_realClient_pagesThroughTheFileContents', async () => {
    const result = await new CloudbedsClient({ apiKey: 'local-key', baseUrl, retryDelayMs: 0 })
      .fetchReservations({ checkOutFrom: '2026-01-01' });

    expect(result).toHaveLength(101);
  });

  it('test_wrongKey_is401', async () => {
    const client = new CloudbedsClient({ apiKey: 'wrong', baseUrl, retryDelayMs: 0 });

    await expect(client.fetchReservations({ checkOutFrom: '2026-01-01' })).rejects.toThrow(/401/);
  });

  it('test_fileIsReReadOnEachRequest', async () => {
    fs.writeFileSync(file, JSON.stringify([cloudbedsReservation({ reservationID: 'ONLY' })]));

    const result = await new CloudbedsClient({ apiKey: 'local-key', baseUrl }).fetchReservations({ checkOutFrom: '2026-01-01' });

    expect(result.map((r) => r.reservationID)).toEqual(['ONLY']);
  });

  it('test_getRooms_servesTheRoomsFile', async () => {
    const rooms = await new CloudbedsClient({ apiKey: 'local-key', baseUrl, retryDelayMs: 0 }).fetchRooms();

    expect(rooms.map((r) => r.roomID)).toEqual(['668083-0']);
  });

  it('test_getRatePlans_servesTheRatePlansOfThePromoCode', async () => {
    const ids = await new CloudbedsClient({ apiKey: 'local-key', baseUrl, retryDelayMs: 0 })
      .fetchRateIdsForPromoCode('KACHAVAVPO', { startDate: '2026-12-01', endDate: '2026-12-31' });

    expect(ids).toEqual(['901']);
  });
});
