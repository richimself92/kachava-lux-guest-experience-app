import { PmsReservation, PmsRoom } from './pms.models';

/** The part of a villa the suggestion reads. */
export interface SuggestableVilla {
  villaId: string;
  pmsRoom?: PmsRoom | null;
}

/**
 * Which villa a Cloudbeds reservation most likely belongs to: the villa mapped to its room;
 * else the only villa mapped to its room type; else null (staff picks the villa).
 */
export function suggestVillaId(
  reservation: Pick<PmsReservation, 'roomId' | 'roomTypeName'>,
  villas: readonly SuggestableVilla[],
): string | null {
  const mapped = villas.filter((v) => v.pmsRoom);
  const byRoom = reservation.roomId ? mapped.find((v) => v.pmsRoom?.roomId === reservation.roomId) : undefined;
  if (byRoom) return byRoom.villaId;
  const roomType = normalizeRoomType(reservation.roomTypeName);
  if (!roomType) return null;
  const byType = mapped.filter((v) => normalizeRoomType(v.pmsRoom?.roomTypeName) === roomType);
  return byType.length === 1 ? byType[0].villaId : null;
}

/** Trimmed, lower-case, accent-free, with typographic apostrophes as `'`. */
export function normalizeRoomType(value: string | null | undefined): string {
  return (value ?? '')
    .normalize('NFKD')
    .replace(/[\u0300-\u036f]/g, '')
    .replace(/[\u2018\u2019\u02bc]/g, "'")
    .trim()
    .toLowerCase();
}
