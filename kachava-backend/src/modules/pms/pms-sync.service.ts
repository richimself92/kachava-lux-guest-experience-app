import { Inject, Injectable, Logger } from '@nestjs/common';
import * as crypto from 'crypto';
import { OperationalAlert, StayAggregate } from '../../domain/models/domain.models';
import { mergeVpoRateIds, sourceNameKey } from '../../domain/pms/booking-origin';
import { stayReservationSource } from '../../domain/stays/reservation-source';
import { toPmsReservation, VpoMatch, vpoNameKey } from '../../domain/pms/cloudbeds-mapping';
import { PmsNotConfiguredError, PmsUnavailableError } from '../../domain/pms/pms-errors';
import { planStaySync, StaySyncOutcome, StaySyncPlan, syncedStaySource } from '../../domain/pms/pms-stay-sync';
import { nightsBetween } from '../../domain/stays/stay-dates';
import { StayPackageService } from '../admin/stay-package.service';
import { CloudbedsReservation, emptySyncSummary, PmsReservation, PmsSettings, PmsSyncSummary, VpoRule, normalizeAgencyRule, normalizeVpoRule } from '../../domain/pms/pms.models';
import { CLOCK_PORT, ClockPort } from '../../domain/ports/clock.port';
import {
  PMS_RESERVATION_REPOSITORY_PORT,
  PMS_RESERVATIONS_PORT,
  PmsDateRange,
  PmsFetchWindow,
  PmsReservationRepositoryPort,
  PmsReservationsPort,
} from '../../domain/ports/pms.ports';
import {
  SETTINGS_REPOSITORY_PORT,
  SettingsRepositoryPort,
  STAY_REPOSITORY_PORT,
  StayRepositoryPort,
} from '../../domain/ports/repository.ports';
import { RealtimeChange } from '../../domain/realtime/realtime-signal';
import { resortDate, resortWallTime } from '../../domain/time/zoned-time';
import { RealtimePublisher } from '../realtime/realtime-publisher.service';
import { VillaAvailabilityService } from '../villas/villa-availability.service';

/** The manual sync re-reads 6 h before the last run: Cloudbeds stamps may lag or use another time zone. */
export const SYNC_OVERLAP_MS = 6 * 60 * 60_000;
const MS_PER_MINUTE = 60_000;
/** A run may start this early: a daily Scheduler trigger is not skipped by a few seconds. */
export const DUE_TOLERANCE_MS = 5 * MS_PER_MINUTE;

export type PmsSyncResult = PmsSyncSummary & { lastSyncAt: string };
export type ScheduledSyncResult = { ran: false } | { ran: true; summary: PmsSyncSummary };

/** One sync run: what changed (for counters and realtime signals). */
interface SyncRun {
  at: string;
  summary: PmsSyncSummary;
  changes: RealtimeChange[];
}

/**
 * Pulls Cloudbeds reservations into `pms_reservations` and applies them to linked stays
 * (docs/cloudbeds-sync/PLAN.md). Runs from the admin button or the scheduler route.
 */
@Injectable()
export class PmsSyncService {
  private readonly logger = new Logger(PmsSyncService.name);

  constructor(
    @Inject(PMS_RESERVATIONS_PORT) private readonly cloudbeds: PmsReservationsPort,
    @Inject(PMS_RESERVATION_REPOSITORY_PORT) private readonly reservations: PmsReservationRepositoryPort,
    @Inject(STAY_REPOSITORY_PORT) private readonly stays: StayRepositoryPort,
    @Inject(SETTINGS_REPOSITORY_PORT) private readonly settings: SettingsRepositoryPort,
    @Inject(CLOCK_PORT) private readonly clock: ClockPort,
    private readonly availability: VillaAvailabilityService,
    private readonly publisher: RealtimePublisher,
    private readonly packages: StayPackageService,
  ) {}

  /** 503 without an API key, 502 (recorded in settings) when Cloudbeds fails. */
  async syncNow(mode: 'MANUAL' | 'SCHEDULED' = 'MANUAL'): Promise<PmsSyncResult> {
    if (!this.cloudbeds.isConfigured()) throw new PmsNotConfiguredError();
    const run: SyncRun = { at: this.clock.now().toISOString(), summary: emptySyncSummary(), changes: [] };
    const current = await this.settings.get();
    const fetched = await this.fetch(current, mode === 'SCHEDULED');
    const rule = normalizeVpoRule(current.pms.vpoRule);
    const today = resortDate(this.clock.now(), current.timeZone);
    const vpoRateIds = mergeVpoRateIds(current.pms.vpoRateIds, await this.vpoRateIds(fetched, rule, today));
    run.summary.fetched = fetched.length;
    const vpo: VpoMatch = { rateIds: new Set(vpoRateIds), ratePlanNames: new Set(rule.ratePlanNames.map(vpoNameKey)) };
    const agencies = new Set(normalizeAgencyRule(current.pms.agencyRule).sourceNames.map(sourceNameKey));
    for (const raw of fetched) await this.syncOne(raw, run, vpo, agencies);
    await this.recordOutcome({
      lastSyncAt: run.at, lastSyncStatus: 'OK', lastSyncSummary: run.summary, lastError: null, vpoRateIds,
      ...(mode === 'SCHEDULED' ? { lastScheduledSyncAt: run.at } : {}),
    });
    for (const change of dedupe(run.changes)) await this.publisher.publish(change);
    return { ...run.summary, lastSyncAt: run.at };
  }

  /** Scheduler entry: runs only with auto-sync on and once `intervalMinutes` have passed. */
  async syncIfDue(): Promise<ScheduledSyncResult> {
    const { pms } = await this.settings.get();
    if (!pms.autoSync || !this.cloudbeds.isConfigured() || !isDue(pms, this.clock.now())) return { ran: false };
    const { lastSyncAt: _lastSyncAt, ...summary } = await this.syncNow('SCHEDULED');
    return { ran: true, summary };
  }

  /** The scheduled run reads every upcoming stay, so nothing an incremental window missed stays missed. */
  private fetch(current: { timeZone: string | null; pms: PmsSettings }, full: boolean): Promise<CloudbedsReservation[]> {
    const window = full ? this.fullWindow(current.timeZone) : this.windowFor(current);
    return this.guarded(() => this.cloudbeds.fetchReservations(window));
  }

  /**
   * Rates of the VPO promo codes from resort today to the last fetched check-out (Cloudbeds answers
   * "No rate found" for past dates). Cloudbeds only lists rates on sale in the range, so the caller
   * merges them with the ones already known; a failed lookup never stops the sync (rate plan names
   * and the known rates still detect VPO).
   */
  private async vpoRateIds(fetched: CloudbedsReservation[], rule: VpoRule, today: string): Promise<string[]> {
    const range = promoRange(fetched, today);
    if (!range) return [];
    const ids: string[] = [];
    for (const code of rule.promoCodes) {
      try {
        ids.push(...(await this.cloudbeds.fetchRateIdsForPromoCode(code, range)));
      } catch (error) {
        if (!(error instanceof PmsUnavailableError)) throw error;
        this.logger.warn(`Promo code ${code} rates skipped: ${error.message}`);
      }
    }
    return ids;
  }

  /**
   * Entitlements of the reservation's source for the nights the stay will have (its own nights when
   * the new dates are blocked); none when neither the source nor the night count moves.
   */
  private async freshEntitlements(stay: StayAggregate, reservation: PmsReservation, datesOverlap: boolean) {
    const nights = datesOverlap ? stay.nights : nightsBetween(reservation.checkIn, reservation.checkOut);
    const source = syncedStaySource(stay, reservation).source;
    if (nights === stay.nights && source === stayReservationSource(stay).source) return undefined;
    return this.packages.entitlementsFor(source, nights);
  }

  /** A Cloudbeds failure is recorded in settings (502); nothing is synced with partial data. */
  private async guarded<T>(call: () => Promise<T>): Promise<T> {
    try {
      return await call();
    } catch (error) {
      const message = error instanceof PmsUnavailableError ? error.message : 'Cloudbeds request failed';
      await this.recordOutcome({ lastSyncStatus: 'ERROR', lastError: message });
      throw error instanceof PmsUnavailableError ? error : new PmsUnavailableError(message);
    }
  }

  private fullWindow(timeZone: string | null): PmsFetchWindow {
    return { checkOutFrom: resortDate(this.clock.now(), timeZone) };
  }

  private windowFor({ timeZone, pms }: { timeZone: string | null; pms: PmsSettings }): PmsFetchWindow {
    if (!pms.lastSyncAt) return this.fullWindow(timeZone);
    const since = new Date(Date.parse(pms.lastSyncAt) - SYNC_OVERLAP_MS);
    return { modifiedFrom: `${resortWallTime(since, timeZone).replace('T', ' ')}:00` };
  }

  private async syncOne(raw: CloudbedsReservation, run: SyncRun, vpo: VpoMatch, agencies: ReadonlySet<string>): Promise<void> {
    const reservationId = String(raw.reservationID);
    const [previous, stay] = await Promise.all([
      this.reservations.findById(reservationId),
      this.stays.findByPmsReservationId(reservationId),
    ]);
    const next = toPmsReservation(raw, { syncedAt: run.at, stayId: stay?.stayId ?? null }, vpo, agencies);
    if (stay) count(run, await this.applyToStay(stay, next, run));
    else countInbox(run, previous, next);
    await this.reservations.save(next);
  }

  private async applyToStay(stay: StayAggregate, reservation: PmsReservation, run: SyncRun): Promise<StaySyncOutcome> {
    const range = { checkIn: reservation.checkIn, checkOut: reservation.checkOut };
    const datesMoved = stay.checkInDate !== range.checkIn || stay.checkOutDate !== range.checkOut;
    const datesOverlap = datesMoved && (await this.availability.isTakenByAnotherStay(stay.villaId, range, stay.stayId));
    const packageEntitlements = await this.freshEntitlements(stay, reservation, datesOverlap);
    const plan = planStaySync(stay, reservation, { at: run.at, datesOverlap, packageEntitlements });
    if (!plan.next) return plan.outcome;
    const next = plan.next;
    const alertOf = alertFor(plan, next, reservation, run.at);
    await this.stays.updateStay(stay.stayId, () => next, alertOf);
    if (plan.outcome !== 'UNCHANGED') run.changes.push({ scope: 'stay', stayId: stay.stayId, topic: 'stay' });
    if (alertOf) run.changes.push({ scope: 'admin-only', topic: 'notifications' });
    return plan.outcome;
  }

  private recordOutcome(outcome: Partial<PmsSettings>): Promise<unknown> {
    return this.settings.update((current) => ({ ...current, pms: { ...current.pms, ...outcome } }));
  }
}

/** Due once `intervalMinutes` (minus the 5 min tolerance) passed since the last scheduled run; manual syncs don't count. */
export function isDue(pms: PmsSettings, now: Date): boolean {
  if (!pms.lastScheduledSyncAt) return true;
  return now.getTime() - Date.parse(pms.lastScheduledSyncAt) >= pms.intervalMinutes * MS_PER_MINUTE - DUE_TOLERANCE_MS;
}

/** Today (or the earliest later check-in) to the last check-out; none when every stay ends today or before. */
function promoRange(fetched: CloudbedsReservation[], today: string): PmsDateRange | null {
  if (fetched.length === 0) return null;
  const firstStart = fetched.map((r) => r.startDate).sort()[0];
  const startDate = firstStart > today ? firstStart : today;
  const endDate = fetched.map((r) => r.endDate).sort().reverse()[0];
  return endDate > startDate ? { startDate, endDate } : null;
}

const OUTCOME_COUNTER: Record<StaySyncOutcome, keyof PmsSyncSummary | null> = {
  UNCHANGED: null, UPDATED: 'updated', CANCELLED: 'cancelled', CONFLICT: 'conflicts',
};

function count(run: SyncRun, outcome: StaySyncOutcome): void {
  const counter = OUTCOME_COUNTER[outcome];
  if (counter) run.summary[counter] += 1;
}

/** Inbox moves: a reservation newly waiting for a villa, or newly closed without one. */
function countInbox(run: SyncRun, previous: PmsReservation | null, next: PmsReservation): void {
  if (previous?.inboxStatus === next.inboxStatus) return;
  if (next.inboxStatus === 'PENDING') run.summary.newPending += 1;
  if (next.inboxStatus === 'DISMISSED') run.summary.dismissed += 1;
  run.changes.push({ scope: 'admin-only', topic: 'stay' });
}

function dedupe(changes: RealtimeChange[]): RealtimeChange[] {
  const byKey = new Map(changes.map((c) => [`${c.scope}:${c.stayId ?? ''}:${c.topic}`, c]));
  return [...byKey.values()];
}

/** One alert per write: a dates conflict outranks children waiting for their ages. */
function alertFor(plan: StaySyncPlan, stay: StayAggregate, reservation: PmsReservation, at: string) {
  if (plan.raiseConflictAlert) return () => conflictAlert(stay, reservation, at);
  if (plan.raisePartyAlert) return () => childrenToConfirmAlert(stay, reservation, at);
  return undefined;
}

function childrenToConfirmAlert(stay: StayAggregate, reservation: PmsReservation, at: string): OperationalAlert {
  return {
    ...conflictAlert(stay, reservation, at),
    severity: 'NORMAL',
    title: `${stay.villaName}: confirm the children's ages`,
    summary: `Cloudbeds #${reservation.reservationId} has ${reservation.children} children without ages; only under-3s are free`,
  };
}

function conflictAlert(stay: StayAggregate, reservation: PmsReservation, at: string): OperationalAlert {
  return {
    alertId: `alt_${crypto.randomUUID()}`,
    stayId: stay.stayId,
    villaId: stay.villaId,
    villaName: stay.villaName,
    guestNames: stay.guestProfile.name,
    category: 'RESERVATION',
    severity: 'HIGH',
    title: `${stay.villaName}: Cloudbeds dates overlap another stay`,
    summary: `Cloudbeds #${reservation.reservationId} moved to ${reservation.checkIn} – ${reservation.checkOut}; dates not applied`,
    sourceDocumentPath: `stays/${stay.stayId}`,
    assignedDepartment: null,
    isAcknowledged: false,
    acknowledgedByStaffId: null,
    acknowledgedAt: null,
    createdAt: at,
    targetRef: { type: 'STAY', id: stay.stayId },
    event: 'ITINERARY_CHANGE',
  };
}
