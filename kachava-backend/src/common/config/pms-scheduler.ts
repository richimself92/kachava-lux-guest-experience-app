type RuntimeEnv = Readonly<Record<string, string | undefined>>;

/** The Cloud Scheduler job calls `POST /internal/pms/sync` once a day by default. */
export const DEFAULT_PMS_SCHEDULER_EVERY_MINUTES = 1440;

/** `PMS_SCHEDULER_EVERY_MINUTES` as a positive integer; missing or invalid values mean daily. */
export function pmsSchedulerEveryMinutes(env: RuntimeEnv = process.env): number {
  const text = env.PMS_SCHEDULER_EVERY_MINUTES?.trim() ?? '';
  if (!/^\d+$/.test(text)) return DEFAULT_PMS_SCHEDULER_EVERY_MINUTES;
  const minutes = Number.parseInt(text, 10);
  return minutes > 0 ? minutes : DEFAULT_PMS_SCHEDULER_EVERY_MINUTES;
}
