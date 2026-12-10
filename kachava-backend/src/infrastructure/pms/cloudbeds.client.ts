import { resolveOptionalSecret } from '../../common/config/runtime-secrets';
import { CloudbedsReservation, CloudbedsRoom } from '../../domain/pms/pms.models';
import { PmsDateRange, PmsFetchWindow, PmsReservationsPort, PmsUnavailableError } from '../../domain/ports/pms.ports';

export const CLOUDBEDS_DEFAULT_BASE_URL = 'https://api.cloudbeds.com/api/v1.3';
export const CLOUDBEDS_PAGE_SIZE = 100;
const DEFAULT_TIMEOUT_MS = 15_000;
const DEFAULT_RETRY_DELAY_MS = 1_000;
/** Safety stop: 100 pages = 10,000 reservations in one window. */
const MAX_PAGES = 100;

export type CloudbedsFetch = (input: string, init?: RequestInit) => Promise<Response>;

export interface CloudbedsClientOptions {
  apiKey: string | null;
  baseUrl?: string;
  fetchFn?: CloudbedsFetch;
  timeoutMs?: number;
  retryDelayMs?: number;
}

interface CloudbedsPage<T> {
  success?: boolean;
  message?: string;
  data?: T[];
  total?: number;
}

/** `getRooms` groups the rooms of each property. */
/** One `getRatePlans` row (only the fields read here). */
interface CloudbedsRatePlan {
  rateID: string | number;
  promoCode?: string | null;
}

interface CloudbedsPropertyRooms {
  propertyID?: string;
  rooms?: CloudbedsRoom[];
}

/**
 * Cloudbeds API v1.3 `getReservations` / `getRooms` over native fetch: `x-api-key` auth, 15 s
 * timeout per request, pages of 100 until everything arrived, and one retry on 429 / 5xx.
 */
export class CloudbedsClient implements PmsReservationsPort {
  private readonly baseUrl: string;
  private readonly fetchFn: CloudbedsFetch;
  private readonly timeoutMs: number;
  private readonly retryDelayMs: number;

  constructor(private readonly options: CloudbedsClientOptions) {
    this.baseUrl = (options.baseUrl || CLOUDBEDS_DEFAULT_BASE_URL).replace(/\/+$/, '');
    this.fetchFn = options.fetchFn ?? ((input, init) => fetch(input, init));
    this.timeoutMs = options.timeoutMs ?? DEFAULT_TIMEOUT_MS;
    this.retryDelayMs = options.retryDelayMs ?? DEFAULT_RETRY_DELAY_MS;
  }

  isConfigured(): boolean {
    return !!this.options.apiKey;
  }

  async fetchReservations(window: PmsFetchWindow): Promise<CloudbedsReservation[]> {
    this.assertConfigured();
    const all: CloudbedsReservation[] = [];
    for (let pageNumber = 1; pageNumber <= MAX_PAGES; pageNumber += 1) {
      const page = await this.fetchPage<CloudbedsReservation>(this.reservationsUrl(window, pageNumber));
      const items = page.data ?? [];
      all.push(...items);
      if (items.length === 0 || all.length >= (page.total ?? 0)) break;
    }
    return all;
  }

  /** Rooms of every property; asks for the next page while a page comes back full. */
  async fetchRooms(): Promise<CloudbedsRoom[]> {
    this.assertConfigured();
    const all: CloudbedsRoom[] = [];
    for (let pageNumber = 1; pageNumber <= MAX_PAGES; pageNumber += 1) {
      const page = await this.fetchPage<CloudbedsPropertyRooms>(this.roomsUrl(pageNumber));
      const rooms = (page.data ?? []).flatMap((property) => property.rooms ?? []);
      all.push(...rooms);
      if (rooms.length < CLOUDBEDS_PAGE_SIZE) break;
    }
    return all;
  }

  /** `getRatePlans` for the range filtered to `promoCode`; only rates carrying that code are kept. */
  async fetchRateIdsForPromoCode(promoCode: string, range: PmsDateRange): Promise<string[]> {
    this.assertConfigured();
    const params = new URLSearchParams({
      startDate: range.startDate, endDate: range.endDate, promoCode, includePromoCode: 'true',
    });
    const page = await this.fetchPage<CloudbedsRatePlan>(`${this.baseUrl}/getRatePlans?${params.toString()}`);
    const wanted = promoCode.trim().toUpperCase();
    const ids = (page.data ?? [])
      .filter((rate) => (rate.promoCode ?? '').trim().toUpperCase() === wanted)
      .map((rate) => String(rate.rateID));
    return [...new Set(ids)];
  }

  private assertConfigured(): void {
    if (!this.isConfigured()) throw new PmsUnavailableError('Cloudbeds is not configured');
  }

  private async fetchPage<T>(url: string): Promise<CloudbedsPage<T>> {
    let response = await this.request(url);
    if (isRetryable(response.status)) {
      await delay(this.retryDelayMs);
      response = await this.request(url);
    }
    const body = await readJson<T>(response);
    if (!response.ok) {
      const detail = body.message ? `: ${body.message}` : '';
      throw new PmsUnavailableError(`Cloudbeds responded ${response.status}${detail}`);
    }
    if (body.success === false) throw new PmsUnavailableError(`Cloudbeds error: ${body.message ?? 'unknown'}`);
    return body;
  }

  private reservationsUrl(window: PmsFetchWindow, pageNumber: number): string {
    const params = new URLSearchParams();
    if (window.modifiedFrom) params.set('modifiedFrom', window.modifiedFrom);
    if (window.checkOutFrom) params.set('checkOutFrom', window.checkOutFrom);
    setPage(params, pageNumber);
    params.set('includeGuestsDetails', 'true');
    params.set('includeAllRooms', 'true');
    return `${this.baseUrl}/getReservations?${params.toString()}`;
  }

  private roomsUrl(pageNumber: number): string {
    const params = new URLSearchParams();
    setPage(params, pageNumber);
    return `${this.baseUrl}/getRooms?${params.toString()}`;
  }

  private async request(url: string): Promise<Response> {
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), this.timeoutMs);
    try {
      return await this.fetchFn(url, {
        method: 'GET',
        headers: { 'x-api-key': this.options.apiKey ?? '', Accept: 'application/json' },
        signal: controller.signal,
      });
    } catch (error) {
      if (controller.signal.aborted) {
        throw new PmsUnavailableError(`Cloudbeds did not answer within ${this.timeoutMs} ms`);
      }
      throw new PmsUnavailableError(`Cloudbeds unreachable: ${(error as Error).message}`);
    } finally {
      clearTimeout(timer);
    }
  }
}

function setPage(params: URLSearchParams, pageNumber: number): void {
  params.set('pageSize', String(CLOUDBEDS_PAGE_SIZE));
  params.set('pageNumber', String(pageNumber));
}

function isRetryable(status: number): boolean {
  return status === 429 || status >= 500;
}

async function readJson<T>(response: Response): Promise<CloudbedsPage<T>> {
  try {
    return (await response.json()) as CloudbedsPage<T>;
  } catch {
    if (!response.ok) return {};
    throw new PmsUnavailableError('Cloudbeds returned an unreadable response');
  }
}

function delay(ms: number): Promise<void> {
  return new Promise((resolve) => setTimeout(resolve, ms));
}


/** Runtime client: key from `CLOUDBEDS_API_KEY` (optional), base URL overridable via `CLOUDBEDS_BASE_URL`. */
export function createCloudbedsClient(env: Readonly<Record<string, string | undefined>> = process.env): CloudbedsClient {
  return new CloudbedsClient({
    apiKey: resolveOptionalSecret('CLOUDBEDS_API_KEY', env),
    baseUrl: env.CLOUDBEDS_BASE_URL?.trim() || CLOUDBEDS_DEFAULT_BASE_URL,
  });
}
