import { CatalogService, PackageInclusion } from '../catalog/catalog.models';
import { ReservationSource } from './reservation-source';

export { RATE_PLANS, RatePlan } from '../catalog/catalog.models';

/**
 * What the stay's rate plan includes. Catalog services say which plan includes them
 * (`packageInclusions`, set by staff), so no service name lives in code. A unit is one booking;
 * transport counts one-way legs (a round trip is 2 legs, so "1 round trip" stores 2).
 * Entitlements sharing a `choiceGroup` are alternatives: once one `choiceOption` is used, the
 * others in the group have nothing left (e.g. 2 golf rounds OR 2 massages, any treatments).
 */
export interface PackageEntitlement {
  serviceId: string;
  /** Only this catalog item counts (e.g. the 60-min massage); null = any item of the service. */
  itemId: string | null;
  includedQuantity: number;
  usedQuantity: number;
  choiceGroup: string | null;
  choiceOption: string | null;
}

export type GuestEntitlementView = PackageEntitlement & { remainingQuantity: number };

export type PackageServiceInput = Pick<CatalogService, 'serviceId' | 'kind'> & {
  packageInclusions?: PackageInclusion[];
};

const LEGS_PER_ROUND_TRIP = 2;

function unitsOf(service: PackageServiceInput, inclusion: PackageInclusion, nights: number): number {
  const base = inclusion.perNight ? inclusion.quantity * Math.max(nights, 0) : inclusion.quantity;
  return service.kind === 'TRANSPORT' ? base * LEGS_PER_ROUND_TRIP : base;
}

/** The entitlements a stay from `source` with `nights` gets from the tagged catalog. */
export function buildPackageEntitlements(
  source: ReservationSource,
  services: PackageServiceInput[],
  nights: number,
): PackageEntitlement[] {
  return services.flatMap((service) =>
    (service.packageInclusions ?? [])
      .filter((inclusion) => inclusion.source === source)
      .map((inclusion) => ({
        serviceId: service.serviceId,
        itemId: inclusion.itemId ?? null,
        includedQuantity: unitsOf(service, inclusion, nights),
        usedQuantity: 0,
        choiceGroup: inclusion.choiceGroup ?? null,
        choiceOption: inclusion.choiceOption ?? null,
      })),
  );
}

function keyOf(e: Pick<PackageEntitlement, 'serviceId' | 'itemId'>): string {
  return `${e.serviceId}|${e.itemId ?? ''}`;
}

/** New plan or dates: fresh quantities, keeping what was already used on the same service. */
export function rebuildPackageEntitlements(
  previous: PackageEntitlement[],
  fresh: PackageEntitlement[],
): PackageEntitlement[] {
  const used = new Map(previous.map((e) => [keyOf(e), e.usedQuantity]));
  return fresh.map((e) => ({ ...e, usedQuantity: used.get(keyOf(e)) ?? 0 }));
}

function optionOf(e: PackageEntitlement): string {
  return e.choiceOption ?? e.serviceId;
}

/** Units left of `entitlement`, counting its choice group. */
export function remainingOf(list: PackageEntitlement[], entitlement: PackageEntitlement): number {
  if (!entitlement.choiceGroup) return Math.max(0, entitlement.includedQuantity - entitlement.usedQuantity);
  const group = list.filter((e) => e.choiceGroup === entitlement.choiceGroup);
  const chosen = group.find((e) => e.usedQuantity > 0);
  if (chosen && optionOf(chosen) !== optionOf(entitlement)) return 0;
  const used = group.filter((e) => optionOf(e) === optionOf(entitlement)).reduce((sum, e) => sum + e.usedQuantity, 0);
  return Math.max(0, entitlement.includedQuantity - used);
}

function covers(e: PackageEntitlement, serviceId: string, itemId: string | null): boolean {
  return e.serviceId === serviceId && (e.itemId === null || e.itemId === itemId);
}

/** Uses `units` of the entitlement covering the service/item when that many remain. */
export function consumeEntitlement(
  list: PackageEntitlement[],
  serviceId: string,
  itemId: string | null,
  units = 1,
): { entitlements: PackageEntitlement[]; consumed: boolean } {
  const target = list.find((e) => covers(e, serviceId, itemId) && remainingOf(list, e) >= units);
  if (!target) return { entitlements: list, consumed: false };
  const entitlements = list.map((e) => (e === target ? { ...e, usedQuantity: e.usedQuantity + units } : e));
  return { entitlements, consumed: true };
}

/** Gives back `units` of a cancelled complimentary booking or trip. */
export function releaseEntitlement(
  list: PackageEntitlement[],
  serviceId: string,
  itemId: string | null,
  units = 1,
): PackageEntitlement[] {
  const target = list.find((e) => covers(e, serviceId, itemId) && e.usedQuantity > 0);
  if (!target) return list;
  return list.map((e) => (e === target ? { ...e, usedQuantity: Math.max(0, e.usedQuantity - units) } : e));
}

export function toGuestEntitlementViews(list: PackageEntitlement[]): GuestEntitlementView[] {
  return list.map((e) => ({ ...e, remainingQuantity: remainingOf(list, e) }));
}
