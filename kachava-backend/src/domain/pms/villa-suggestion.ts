import { inventoryKey, villaNumberOf } from '../villas/inventory-names';
import { PmsReservation, PmsRoom } from './pms.models';

/** The part of a villa the suggestion reads. */
export interface SuggestableVilla {
  villaId: string;
  /** `Villa 101`: its number matches the Cloudbeds room name (`K’uhul -101`). */
  name?: string;
  pmsRoom?: PmsRoom | null;
}

type RoomOfReservation = Pick<PmsReservation, 'roomId' | 'roomTypeName' | 'roomName'>;

const single = (villas: readonly SuggestableVilla[]) => (villas.length === 1 ? villas[0].villaId : null);

/**
 * Which villa a Cloudbeds reservation most likely belongs to, in this order: the villa linked to its
 * room id; the villa linked to a room of the same name (any spacing, apostrophe or accent); the only
 * villa whose number is in the room name (`Náay-103` -> `Villa 103`); the only villa linked to its
 * room type. Else null (staff picks the villa).
 */
export function suggestVillaId(reservation: RoomOfReservation, villas: readonly SuggestableVilla[]): string | null {
  const mapped = villas.filter((v) => v.pmsRoom);
  const byRoom = reservation.roomId ? mapped.find((v) => v.pmsRoom?.roomId === reservation.roomId) : undefined;
  if (byRoom) return byRoom.villaId;
  return byRoomName(reservation.roomName, villas) ?? byRoomType(reservation.roomTypeName, mapped);
}

function byRoomName(roomName: string | null | undefined, villas: readonly SuggestableVilla[]): string | null {
  const key = normalizeRoomName(roomName);
  if (!key) return null;
  const linked = villas.filter((v) => v.pmsRoom && normalizeRoomName(v.pmsRoom.roomName) === key);
  if (linked.length > 0) return single(linked);
  const number = villaNumberOf(roomName);
  return number === null ? null : single(villas.filter((v) => villaNumberOf(v.name) === number));
}

function byRoomType(roomTypeName: string | null | undefined, mapped: readonly SuggestableVilla[]): string | null {
  const roomType = normalizeRoomType(roomTypeName);
  if (!roomType) return null;
  return single(mapped.filter((v) => normalizeRoomType(v.pmsRoom?.roomTypeName) === roomType));
}

/** `K’uhul -101`, `K'uhul-101` and `K´uhul 101` all become `kuhul101`. */
export function normalizeRoomName(value: string | null | undefined): string {
  return inventoryKey(value);
}

/** Room types compare the same way (`Villa Ka’an — Heaven` = `villa kaan - heaven`). */
export function normalizeRoomType(value: string | null | undefined): string {
  return inventoryKey(value);
}
