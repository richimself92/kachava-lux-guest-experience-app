/** The resort's check-in and check-out times (Settings, "HH:mm"; null = not configured). */
export interface StayHours {
  checkInTime: string | null;
  checkOutTime: string | null;
}

/**
 * A guest booking falls between check-in and check-out: on the arrival day not before the
 * check-in time (no 9:00 breakfast before a 15:00 check-in), on the departure day before the
 * check-out time. Early arrivals are booked by the Resort Host. Null when the slot fits.
 */
export function stayHoursProblem(
  date: string,
  slot: string | undefined,
  stay: { checkInDate?: string; checkOutDate?: string },
  hours: StayHours,
): string | null {
  if (!slot) return null;
  const { checkInTime: from, checkOutTime: until } = hours;
  if (from && date === stay.checkInDate && slot < from) {
    return `Your stay starts at ${from} on ${date}; please choose a later time or another day`;
  }
  if (until && date === stay.checkOutDate && slot >= until) {
    return `Your stay ends at ${until} on ${date}; please choose an earlier time or another day`;
  }
  return null;
}
