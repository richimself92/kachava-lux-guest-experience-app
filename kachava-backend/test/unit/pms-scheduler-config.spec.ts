import { pmsSchedulerEveryMinutes } from '../../src/common/config/pms-scheduler';

describe('PMS_SCHEDULER_EVERY_MINUTES', () => {
  it('test_unset_defaultsToDaily', () => {
    expect(pmsSchedulerEveryMinutes({})).toBe(1440);
  });

  it('test_validInteger_isUsed', () => {
    expect(pmsSchedulerEveryMinutes({ PMS_SCHEDULER_EVERY_MINUTES: ' 15 ' })).toBe(15);
  });

  it.each(['', 'abc', '0', '-5', '1.5', '10x'])('test_invalid_%s_defaultsToDaily', (value) => {
    expect(pmsSchedulerEveryMinutes({ PMS_SCHEDULER_EVERY_MINUTES: value })).toBe(1440);
  });
});
