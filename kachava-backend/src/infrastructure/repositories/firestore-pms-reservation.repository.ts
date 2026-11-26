import type { CollectionReference, DocumentData, Firestore, Query } from 'firebase-admin/firestore';
import { normalizeSearchText, PaginatedResult } from '../../common/listing/list-query';
import { PmsReservation } from '../../domain/pms/pms.models';
import { PmsReservationPageQuery, PmsReservationRepositoryPort } from '../../domain/ports/pms.ports';
import { toFirestoreDocument } from './firestore-document.mapper';
import { guestSearchKeywords, MAX_SEARCH_KEYWORD_LENGTH } from './firestore-stay.repository';

export const PMS_RESERVATIONS_COLLECTION = 'pms_reservations';
/** Derived, storage-only field: guest-name prefixes plus the reservation id (`array-contains`). */
const SEARCH_FIELD = 'searchKeywords';

/** `pms_reservations/{reservationId}`: filters, search, order and count run in Firestore. */
export class FirestorePmsReservationRepository implements PmsReservationRepositoryPort {
  constructor(private readonly db: Firestore) {}

  async findById(reservationId: string): Promise<PmsReservation | null> {
    const snapshot = await this.collection().doc(reservationId).get();
    return snapshot.exists ? fromDocument(snapshot.data()) : null;
  }

  async save(reservation: PmsReservation): Promise<void> {
    await this.collection().doc(reservation.reservationId).set({
      ...toFirestoreDocument(reservation),
      [SEARCH_FIELD]: searchKeywords(reservation),
    });
  }

  async page(query: PmsReservationPageQuery): Promise<PaginatedResult<PmsReservation>> {
    let filtered: Query = this.collection();
    if (query.inboxStatus) filtered = filtered.where('inboxStatus', '==', query.inboxStatus);
    if (query.q) {
      const keyword = normalizeSearchText(query.q).slice(0, MAX_SEARCH_KEYWORD_LENGTH);
      filtered = filtered.where(SEARCH_FIELD, 'array-contains', keyword);
    }
    const ordered = filtered.orderBy('checkIn', query.direction);
    const [countSnapshot, pageSnapshot] = await Promise.all([
      ordered.count().get(),
      ordered.offset((query.page - 1) * query.pageSize).limit(query.pageSize).get(),
    ]);
    return new PaginatedResult(
      pageSnapshot.docs.map((doc) => fromDocument(doc.data())),
      { page: query.page, pageSize: query.pageSize, total: countSnapshot.data().count },
    );
  }

  private collection(): CollectionReference {
    return this.db.collection(PMS_RESERVATIONS_COLLECTION);
  }
}

function searchKeywords(reservation: PmsReservation): string[] {
  const id = normalizeSearchText(reservation.reservationId).slice(0, MAX_SEARCH_KEYWORD_LENGTH);
  return Array.from(new Set([...guestSearchKeywords(reservation.guestName), id]));
}

/** Documents saved before `roomId` existed read it as null. */
function fromDocument(data: DocumentData | undefined): PmsReservation {
  const stored: DocumentData = { roomId: null, ...(data ?? {}) };
  delete stored[SEARCH_FIELD];
  return stored as PmsReservation;
}
