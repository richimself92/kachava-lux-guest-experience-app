import { defaultPmsSettings } from '../../src/domain/pms/pms.models';
import { isDue } from '../../src/modules/pms/pms-sync.service';

const LAST = '2026-11-24T12:00:00.000Z';
const at = (iso: string) => new Date(iso);

describe('isDue (scheduler interval, 5 min tolerance)', () => {
  const daily = { ...defaultPmsSettings(), intervalMinutes: 1440 as const, lastSyncAt: LAST, lastScheduledSyncAt: LAST };

  it('test_isDue_neverSynced_isDue', () => {
    expect(isDue({ ...daily, lastSyncAt: null, lastScheduledSyncAt: null }, at(LAST))).toBe(true);
  });

  it('test_isDue_aManualSyncInBetween_doesNotPostponeTheScheduledRun', () => {
    expect(isDue({ ...daily, lastSyncAt: '2026-11-24T22:00:00.000Z' }, at('2026-11-25T12:00:00.000Z'))).toBe(true);
  });

  it('test_isDue_neverRunByTheScheduler_isDue', () => {
    expect(isDue({ ...daily, lastScheduledSyncAt: undefined }, at(LAST))).toBe(true);
  });

  it('test_isDue_dailyTriggerSecondsEarly_isDue', () => {
    expect(isDue(daily, at('2026-11-25T11:59:30.000Z'))).toBe(true);
  });

  it('test_isDue_exactlyFiveMinutesEarly_isDue', () => {
    expect(isDue(daily, at('2026-11-25T11:55:00.000Z'))).toBe(true);
  });

  it('test_isDue_moreThanFiveMinutesEarly_isNotDue', () => {
    expect(isDue(daily, at('2026-11-25T11:54:59.000Z'))).toBe(false);
  });
});
