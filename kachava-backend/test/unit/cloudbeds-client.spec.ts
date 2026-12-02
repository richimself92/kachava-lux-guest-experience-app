import { PmsUnavailableError } from '../../src/domain/ports/pms.ports';
import { CloudbedsClient, CloudbedsFetch } from '../../src/infrastructure/pms/cloudbeds.client';
import { cloudbedsReservation } from '../support/cloudbeds-fixtures';

const BASE = 'http://cloudbeds.test/api/v1.3';

function jsonResponse(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } });
}

function page(ids: string[], total: number) {
  return { success: true, data: ids.map((id) => cloudbedsReservation({ reservationID: id })), count: ids.length, total };
}

/** Test-only fetch: answers queued responses in order and records each request. */
function scriptedFetch(responses: Array<Response | (() => Promise<Response>)>) {
  const calls: Array<{ url: URL; headers: Headers }> = [];
  const fn: CloudbedsFetch = async (input, init) => {
    calls.push({ url: new URL(String(input)), headers: new Headers(init?.headers) });
    const next = responses.shift();
    if (!next) throw new Error('unexpected request');
    return typeof next === 'function' ? next() : next;
  };
  return { fn, calls };
}

function client(fetchFn: CloudbedsFetch, options: { apiKey?: string | null; timeoutMs?: number } = {}) {
  return new CloudbedsClient({
    apiKey: options.apiKey === undefined ? 'cbat_test' : options.apiKey,
    baseUrl: BASE, fetchFn, timeoutMs: options.timeoutMs ?? 1000, retryDelayMs: 0,
  });
}

describe('CloudbedsClient (getReservations)', () => {
  it('test_fetch_firstRun_sendsKeyAndCheckOutFromWithDetails', async () => {
    const { fn, calls } = scriptedFetch([jsonResponse(200, page(['A'], 1))]);

    const result = await client(fn).fetchReservations({ checkOutFrom: '2026-11-25' });

    expect(result.map((r) => r.reservationID)).toEqual(['A']);
    expect(calls[0].url.pathname).toBe('/api/v1.3/getReservations');
    expect(calls[0].headers.get('x-api-key')).toBe('cbat_test');
    expect(Object.fromEntries(calls[0].url.searchParams)).toEqual({
      checkOutFrom: '2026-11-25', pageSize: '100', pageNumber: '1',
      includeGuestsDetails: 'true', includeAllRooms: 'true',
    });
  });

  it('test_fetch_modifiedFrom_isSentVerbatimAsPropertyWallTime', async () => {
    const { fn, calls } = scriptedFetch([jsonResponse(200, page([], 0))]);

    await client(fn).fetchReservations({ modifiedFrom: '2026-11-25 04:05:00' });

    expect(calls[0].url.searchParams.get('modifiedFrom')).toBe('2026-11-25 04:05:00');
    expect(calls[0].url.searchParams.has('checkOutFrom')).toBe(false);
  });

  it('test_fetch_pagesUntilTotalIsReached', async () => {
    const first = Array.from({ length: 100 }, (_, i) => `R${i}`);
    const { fn, calls } = scriptedFetch([jsonResponse(200, page(first, 101)), jsonResponse(200, page(['R100'], 101))]);

    const result = await client(fn).fetchReservations({ checkOutFrom: '2026-11-25' });

    expect(result).toHaveLength(101);
    expect(calls.map((c) => c.url.searchParams.get('pageNumber'))).toEqual(['1', '2']);
  });

  it.each([429, 503])('test_fetch_%i_isRetriedOnce', async (status) => {
    const { fn, calls } = scriptedFetch([jsonResponse(status, { success: false }), jsonResponse(200, page(['A'], 1))]);

    const result = await client(fn).fetchReservations({ checkOutFrom: '2026-11-25' });

    expect(result).toHaveLength(1);
    expect(calls).toHaveLength(2);
  });

  it('test_fetch_failsTwice_throwsPmsUnavailableWithStatus', async () => {
    const { fn, calls } = scriptedFetch([jsonResponse(500, {}), jsonResponse(502, {})]);

    await expect(client(fn).fetchReservations({ checkOutFrom: '2026-11-25' })).rejects.toThrow(
      new PmsUnavailableError('Cloudbeds responded 502'),
    );
    expect(calls).toHaveLength(2);
  });

  it('test_fetch_401_isNotRetried', async () => {
    const { fn, calls } = scriptedFetch([jsonResponse(401, { success: false, message: 'Invalid API key' })]);

    await expect(client(fn).fetchReservations({ checkOutFrom: '2026-11-25' })).rejects.toThrow(
      'Cloudbeds responded 401: Invalid API key',
    );
    expect(calls).toHaveLength(1);
  });

  it('test_fetch_successFalse_throwsCloudbedsMessage', async () => {
    const { fn } = scriptedFetch([jsonResponse(200, { success: false, message: 'Property not found' })]);

    await expect(client(fn).fetchReservations({ checkOutFrom: '2026-11-25' })).rejects.toThrow(
      'Cloudbeds error: Property not found',
    );
  });

  it('test_fetch_noAnswerWithinTimeout_throwsTimedOut', async () => {
    const hang: CloudbedsFetch = (_input, init) =>
      new Promise((_resolve, reject) => init?.signal?.addEventListener('abort', () => reject(new Error('aborted'))));

    await expect(client(hang, { timeoutMs: 20 }).fetchReservations({ checkOutFrom: '2026-11-25' })).rejects.toThrow(
      'Cloudbeds did not answer within 20 ms',
    );
  });

  it('test_withoutApiKey_isNotConfiguredAndNeverCalls', async () => {
    const { fn, calls } = scriptedFetch([]);
    const unconfigured = client(fn, { apiKey: null });

    expect(unconfigured.isConfigured()).toBe(false);
    await expect(unconfigured.fetchReservations({ checkOutFrom: '2026-11-25' })).rejects.toThrow(/not configured/);
    expect(calls).toHaveLength(0);
  });
});

function roomsPage(ids: string[]) {
  return {
    success: true,
    data: [{ propertyID: '668083', rooms: ids.map((id) => ({ roomID: id, roomName: `N-${id}`, roomTypeName: 'Villa', maxGuests: 6 })) }],
    count: ids.length,
    total: ids.length,
  };
}

describe('CloudbedsClient (getRooms)', () => {
  it('test_fetchRooms_sendsKeyAndPageParams_flattensProperties', async () => {
    const { fn, calls } = scriptedFetch([jsonResponse(200, roomsPage(['668083-0', '668083-1']))]);

    const rooms = await client(fn).fetchRooms();

    expect(rooms.map((r) => r.roomID)).toEqual(['668083-0', '668083-1']);
    expect(calls[0].url.pathname).toBe('/api/v1.3/getRooms');
    expect(calls[0].headers.get('x-api-key')).toBe('cbat_test');
    expect(Object.fromEntries(calls[0].url.searchParams)).toEqual({ pageSize: '100', pageNumber: '1' });
  });

  it('test_fetchRooms_pagesWhileAPageIsFull', async () => {
    const full = Array.from({ length: 100 }, (_, i) => `R${i}`);
    const { fn, calls } = scriptedFetch([jsonResponse(200, roomsPage(full)), jsonResponse(200, roomsPage(['R100']))]);

    const rooms = await client(fn).fetchRooms();

    expect(rooms).toHaveLength(101);
    expect(calls.map((c) => c.url.searchParams.get('pageNumber'))).toEqual(['1', '2']);
  });

  it('test_fetchRooms_503_isRetriedOnce_thenThrows', async () => {
    const { fn, calls } = scriptedFetch([jsonResponse(503, {}), jsonResponse(503, {})]);

    await expect(client(fn).fetchRooms()).rejects.toThrow(new PmsUnavailableError('Cloudbeds responded 503'));
    expect(calls).toHaveLength(2);
  });

  it('test_fetchRooms_withoutApiKey_neverCalls', async () => {
    const { fn, calls } = scriptedFetch([]);

    await expect(client(fn, { apiKey: null }).fetchRooms()).rejects.toThrow(/not configured/);
    expect(calls).toHaveLength(0);
  });
});

describe('CloudbedsClient (getRatePlans)', () => {
  it('test_rateIdsForPromoCode_asksTheRangeAndKeepsOnlyThatCode', async () => {
    const { fn, calls } = scriptedFetch([jsonResponse(200, {
      success: true,
      data: [
        { rateID: 901, promoCode: 'KACHAVAVPO' },
        { rateID: '902', promoCode: 'kachavavpo' },
        { rateID: '100', promoCode: null },
        { rateID: '300', promoCode: 'OTHER' },
      ],
    })]);

    const ids = await client(fn).fetchRateIdsForPromoCode('KACHAVAVPO', { startDate: '2026-12-10', endDate: '2026-12-21' });

    expect(ids).toEqual(['901', '902']);
    expect(calls[0].url.pathname).toBe('/api/v1.3/getRatePlans');
    expect(Object.fromEntries(calls[0].url.searchParams)).toEqual({
      startDate: '2026-12-10', endDate: '2026-12-21', promoCode: 'KACHAVAVPO', includePromoCode: 'true',
    });
  });

  it('test_rateIdsForPromoCode_failure_isPmsUnavailable', async () => {
    const { fn } = scriptedFetch([jsonResponse(500, {}), jsonResponse(500, {})]);

    await expect(client(fn).fetchRateIdsForPromoCode('KACHAVAVPO', { startDate: '2026-12-10', endDate: '2026-12-11' }))
      .rejects.toBeInstanceOf(PmsUnavailableError);
  });
});
