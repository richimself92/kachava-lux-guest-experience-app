import { Inject, Injectable } from '@nestjs/common';
import { STAY_REPOSITORY_PORT, StayRepositoryPort } from '../../domain/ports/repository.ports';
import { consumeEntitlement, releaseEntitlement } from '../../domain/stays/package-entitlements';
import { Trip } from '../../domain/trips/trip.models';

/** One-way legs a trip takes from a transport entitlement (a round trip takes both). */
function legsOf(trip: Pick<Trip, 'roundTrip'>): number {
  return trip.roundTrip ? 2 : 1;
}

/**
 * Package entitlements of transport services (e.g. the included airport round trip). Trips live
 * outside the stay document, so the unit is claimed in a stay transaction before the trip is
 * stored and given back when the trip is cancelled (or could not be stored).
 */
@Injectable()
export class TripPackageService {
  constructor(@Inject(STAY_REPOSITORY_PORT) private readonly stays: StayRepositoryPort) {}

  /** True when the stay's package covered the trip (its legs are now used). */
  async claim(trip: Trip): Promise<boolean> {
    const serviceId = trip.serviceId;
    if (!serviceId) return false;
    let consumed = false;
    await this.stays.updateStay(trip.stayId, (stay) => {
      const result = consumeEntitlement(stay.packageEntitlements ?? [], serviceId, trip.itemId, legsOf(trip));
      consumed = result.consumed;
      return consumed ? { ...stay, packageEntitlements: result.entitlements } : stay;
    });
    return consumed;
  }

  async release(trip: Trip): Promise<void> {
    const serviceId = trip.serviceId;
    if (!trip.isComplimentary || !serviceId) return;
    await this.stays.updateStay(trip.stayId, (stay) => ({
      ...stay,
      packageEntitlements: releaseEntitlement(stay.packageEntitlements ?? [], serviceId, trip.itemId, legsOf(trip)),
    }));
  }

  /** Claims the unit, stores the trip with it and gives the unit back when storing fails. */
  async createWith<T extends Trip>(trip: Trip, store: (priced: Trip) => Promise<T>): Promise<T> {
    const priced = { ...trip, isComplimentary: await this.claim(trip) };
    try {
      return await store(priced);
    } catch (error) {
      await this.release(priced);
      throw error;
    }
  }
}
