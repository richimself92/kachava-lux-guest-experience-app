import { resortWallTime } from './zoned-time';

/** Daily resort hours (`HH:mm`, `end` exclusive). Outside them staff are warned, never blocked. */
export interface OfficeHours {
  start: string;
  end: string;
}

export interface OfficeHoursView extends OfficeHours {
  open: boolean;
}

export const DEFAULT_OFFICE_HOURS: Readonly<OfficeHours> = { start: '09:00', end: '18:00' };

/** `null` while no resort time zone is configured. */
export function officeHoursView(
  settings: { officeHours: OfficeHours; timeZone: string | null },
  now: Date,
): OfficeHoursView | null {
  if (!settings.timeZone) return null;
  const { start, end } = settings.officeHours;
  const time = resortWallTime(now, settings.timeZone).slice(11);
  return { start, end, open: time >= start && time < end };
}
