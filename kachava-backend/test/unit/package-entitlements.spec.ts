import {
  buildPackageEntitlements,
  consumeEntitlement,
  PackageEntitlement,
  PackageServiceInput,
  rebuildPackageEntitlements,
  releaseEntitlement,
  toGuestEntitlementViews,
} from '../../src/domain/stays/package-entitlements';
import { ReservationSource } from '../../src/domain/stays/reservation-source';

const once = (source: ReservationSource, extra: object = {}) => ({
  source, quantity: 1, perNight: false, choiceGroup: null, choiceOption: null, itemId: null, ...extra,
});

/** A catalog tagged like the Kachava Lux commercial tiers. */
const CATALOG: PackageServiceInput[] = [
  { serviceId: 'svc-std-airport', kind: 'TRANSPORT', packageInclusions: [once('DIRECT_STANDARD')] },
  { serviceId: 'svc-lux-airport', kind: 'TRANSPORT', packageInclusions: [once('DIRECT_VPO')] },
  { serviceId: 'svc-local', kind: 'TRANSPORT', packageInclusions: [] },
  {
    serviceId: 'svc-breakfast', kind: 'BREAKFAST',
    packageInclusions: (['OTA', 'MARKETING_AGENCY', 'DIRECT_VPO'] as const).map((s) => ({ ...once(s), perNight: true })),
  },
  { serviceId: 'svc-yacht', kind: 'EXPERIENCE', packageInclusions: [once('DIRECT_VPO')] },
  { serviceId: 'svc-grill', kind: 'EXPERIENCE', packageInclusions: [once('DIRECT_VPO')] },
  {
    serviceId: 'svc-golf', kind: 'EXPERIENCE',
    packageInclusions: [once('DIRECT_VPO', { quantity: 2, choiceGroup: 'BESPOKE_CHOICE', choiceOption: 'GOLF' })],
  },
  {
    serviceId: 'svc-deep', kind: 'WELLNESS',
    packageInclusions: [once('DIRECT_VPO', { quantity: 2, choiceGroup: 'BESPOKE_CHOICE', choiceOption: 'MASSAGE', itemId: 'deep-60' })],
  },
  {
    serviceId: 'svc-thai', kind: 'WELLNESS',
    packageInclusions: [once('DIRECT_VPO', { quantity: 2, choiceGroup: 'BESPOKE_CHOICE', choiceOption: 'MASSAGE', itemId: 'thai-60' })],
  },
  { serviceId: 'svc-untagged', kind: 'EXPERIENCE' },
];

function remaining(list: PackageEntitlement[], serviceId: string): number[] {
  return toGuestEntitlementViews(list).filter((e) => e.serviceId === serviceId).map((e) => e.remainingQuantity);
}

describe('buildPackageEntitlements', () => {
  it('test_eachSource_getsOnlyItsOwnInclusions', () => {
    expect(buildPackageEntitlements('DIRECT_STANDARD', CATALOG, 4)).toEqual([
      { serviceId: 'svc-std-airport', itemId: null, includedQuantity: 2, usedQuantity: 0, choiceGroup: null, choiceOption: null },
    ]);
    for (const source of ['OTA', 'MARKETING_AGENCY'] as const) {
      expect(buildPackageEntitlements(source, CATALOG, 3).map((e) => [e.serviceId, e.includedQuantity])).toEqual([['svc-breakfast', 3]]);
    }
  });

  it('test_vpo_luxuryTransferDailyBreakfastYachtGrillAndBespokeChoice', () => {
    const vpo = buildPackageEntitlements('DIRECT_VPO', CATALOG, 4);
    expect(vpo.map((e) => [e.serviceId, e.includedQuantity, e.choiceGroup])).toEqual([
      ['svc-lux-airport', 2, null],
      ['svc-breakfast', 4, null],
      ['svc-yacht', 1, null],
      ['svc-grill', 1, null],
      ['svc-golf', 2, 'BESPOKE_CHOICE'],
      ['svc-deep', 2, 'BESPOKE_CHOICE'],
      ['svc-thai', 2, 'BESPOKE_CHOICE'],
    ]);
    expect(vpo.find((e) => e.serviceId === 'svc-local')).toBeUndefined();
    expect(vpo.find((e) => e.serviceId === 'svc-std-airport')).toBeUndefined();
  });
});

describe('consume / release', () => {
  const vpo = () => buildPackageEntitlements('DIRECT_VPO', CATALOG, 4);

  it('test_consume_usesOneUnit_untilNoneRemain', () => {
    let list = vpo();
    for (let i = 0; i < 4; i += 1) {
      const result = consumeEntitlement(list, 'svc-breakfast', null);
      expect(result.consumed).toBe(true);
      list = result.entitlements;
    }
    expect(consumeEntitlement(list, 'svc-breakfast', null).consumed).toBe(false);
    expect(remaining(list, 'svc-breakfast')).toEqual([0]);
  });

  it('test_consume_respectsTheItemRestriction', () => {
    expect(consumeEntitlement(vpo(), 'svc-deep', 'deep-90').consumed).toBe(false);
    expect(consumeEntitlement(vpo(), 'svc-deep', 'deep-60').consumed).toBe(true);
  });

  it('test_bespokeChoice_golfOrMassages_neverBoth', () => {
    const golf = consumeEntitlement(vpo(), 'svc-golf', null).entitlements;
    expect(remaining(golf, 'svc-golf')).toEqual([1]);
    expect(remaining(golf, 'svc-deep')).toEqual([0]);
    expect(consumeEntitlement(golf, 'svc-thai', 'thai-60').consumed).toBe(false);
  });

  it('test_bespokeChoice_twoMassagesMayBeDifferentTreatments', () => {
    const first = consumeEntitlement(vpo(), 'svc-deep', 'deep-60').entitlements;
    expect(remaining(first, 'svc-thai')).toEqual([1]);
    const second = consumeEntitlement(first, 'svc-thai', 'thai-60');
    expect(second.consumed).toBe(true);
    expect(remaining(second.entitlements, 'svc-deep')).toEqual([0]);
    expect(remaining(second.entitlements, 'svc-golf')).toEqual([0]);
  });

  it('test_transportRoundTrip_takesBothLegs', () => {
    const roundTrip = consumeEntitlement(vpo(), 'svc-lux-airport', null, 2);
    expect(roundTrip.consumed).toBe(true);
    expect(remaining(roundTrip.entitlements, 'svc-lux-airport')).toEqual([0]);
    const oneLeg = consumeEntitlement(roundTrip.entitlements, 'svc-lux-airport', null);
    expect(oneLeg.consumed).toBe(false);
  });

  it('test_vpoTransferChoice_luxuryOrAPrivateVehicle_onlyOneRoundTrip', () => {
    const transfers: PackageServiceInput[] = [
      { serviceId: 'svc-lux-airport', kind: 'TRANSPORT',
        packageInclusions: [once('DIRECT_VPO', { choiceGroup: 'VPO_TRANSFER', choiceOption: 'LUXURY' })] },
      { serviceId: 'svc-private', kind: 'TRANSPORT', packageInclusions: [
        once('DIRECT_VPO', { choiceGroup: 'VPO_TRANSFER', choiceOption: 'SUV', itemId: 'suv' }),
        once('DIRECT_VPO', { choiceGroup: 'VPO_TRANSFER', choiceOption: 'HIACE', itemId: 'hiace' }),
      ] },
    ];
    const list = buildPackageEntitlements('DIRECT_VPO', transfers, 4);
    expect(remaining(list, 'svc-lux-airport')).toEqual([2]);
    const suv = consumeEntitlement(list, 'svc-private', 'suv', 2).entitlements;
    expect(remaining(suv, 'svc-lux-airport')).toEqual([0]);
    expect(remaining(suv, 'svc-private')).toEqual([0, 0]);
    expect(consumeEntitlement(suv, 'svc-lux-airport', null).consumed).toBe(false);
  });

  it('test_release_returnsTheUnit_andFreesTheChoice', () => {
    const golf = consumeEntitlement(vpo(), 'svc-golf', null).entitlements;
    const released = releaseEntitlement(golf, 'svc-golf', null);
    expect(remaining(released, 'svc-golf')).toEqual([2]);
    expect(remaining(released, 'svc-deep')).toEqual([2]);
    expect(releaseEntitlement(released, 'svc-golf', null)).toEqual(released);
  });

  it('test_noEntitlement_isNeverConsumed', () => {
    expect(consumeEntitlement([], 'svc-yacht', null)).toEqual({ entitlements: [], consumed: false });
    expect(consumeEntitlement(vpo(), 'svc-local', null).consumed).toBe(false);
  });
});

describe('rebuildPackageEntitlements', () => {
  it('test_rebuild_keepsUsageOfServicesStillIncluded', () => {
    const used = consumeEntitlement(buildPackageEntitlements('DIRECT_VPO', CATALOG, 4), 'svc-yacht', null).entitlements;
    const rebuilt = rebuildPackageEntitlements(used, buildPackageEntitlements('DIRECT_VPO', CATALOG, 5));
    expect(rebuilt.find((e) => e.serviceId === 'svc-yacht')?.usedQuantity).toBe(1);
    expect(rebuilt.find((e) => e.serviceId === 'svc-breakfast')?.includedQuantity).toBe(5);
    const standard = rebuildPackageEntitlements(used, buildPackageEntitlements('DIRECT_STANDARD', CATALOG, 5));
    expect(standard.map((e) => e.serviceId)).toEqual(['svc-std-airport']);
  });

  it('test_rebuild_afterShorteningTheStay_keepsUsage_andNeverShowsNegativeRemaining', () => {
    let list = buildPackageEntitlements('DIRECT_VPO', CATALOG, 4);
    for (let i = 0; i < 3; i += 1) list = consumeEntitlement(list, 'svc-breakfast', null).entitlements;

    const shorter = rebuildPackageEntitlements(list, buildPackageEntitlements('DIRECT_VPO', CATALOG, 2));

    expect(shorter.find((e) => e.serviceId === 'svc-breakfast')).toMatchObject({ includedQuantity: 2, usedQuantity: 3 });
    expect(remaining(shorter, 'svc-breakfast')).toEqual([0]);
    expect(consumeEntitlement(shorter, 'svc-breakfast', null).consumed).toBe(false);
  });

  it('test_zeroNights_includesNoPerNightUnits', () => {
    expect(buildPackageEntitlements('DIRECT_VPO', CATALOG, 0).find((e) => e.serviceId === 'svc-breakfast')?.includedQuantity)
      .toBe(0);
  });

  it('test_release_withNothingUsed_orAnUnknownService_isANoOp', () => {
    const list = buildPackageEntitlements('DIRECT_VPO', CATALOG, 4);
    expect(releaseEntitlement(list, 'svc-yacht', null)).toEqual(list);
    expect(releaseEntitlement(list, 'svc-unknown', null)).toEqual(list);
  });

  it('test_consume_moreUnitsThanRemain_isNotConsumed', () => {
    const list = buildPackageEntitlements('DIRECT_VPO', CATALOG, 4);
    expect(consumeEntitlement(list, 'svc-lux-airport', null, 3).consumed).toBe(false); // a round trip is 2 legs
    expect(consumeEntitlement(list, 'svc-golf', null, 3).consumed).toBe(false);
  });
});
