import { ServiceAvailability, TimeSlot } from './catalog.models';

type Window = { from: number; to: number };

const minutesOf = (hhmm: string): number => {
  const [h, m] = hhmm.split(':').map(Number);
  return h * 60 + m;
};

/** A slot runs to its `end`; without one, for the service's duration; else it is a single start. */
function windowOf(start: string, end: string | undefined, durationMinutes: number | null | undefined): Window {
  const from = minutesOf(start);
  const until = end ? minutesOf(end) : NaN;
  if (until > from) return { from, to: until };
  return { from, to: from + Math.max(durationMinutes ?? 0, 1) };
}

/**
 * The configured slot starts that share time with a booking starting at [start] (always including
 * [start] itself): with one yacht, a 09:00–13:00 trip also takes the 11:00 start.
 */
export function overlappingSlotStarts(
  availability: Pick<ServiceAvailability, 'timeSlots' | 'durationMinutes'>,
  start: string,
): string[] {
  const slots: TimeSlot[] = availability.timeSlots;
  const own = slots.find((s) => s.start === start);
  const asked = windowOf(start, own?.end, availability.durationMinutes);
  const starts = new Set([start]);
  for (const slot of slots) {
    const other = windowOf(slot.start, slot.end, availability.durationMinutes);
    if (other.from < asked.to && asked.from < other.to) starts.add(slot.start);
  }
  return Array.from(starts);
}
