import { CATALOG_SERVICES_COLLECTION } from '../../src/infrastructure/firebase/firebase-admin.module';
import { STAYS_COLLECTION } from '../../src/infrastructure/repositories/firestore-stay.repository';
import { BRANDING_SERVICES } from '../../src/provisioning/branding/services.data';
import {
  migrateServiceInclusions,
  migrateStaySources,
  rebuildStayEntitlements,
} from '../../src/scripts/migrate-reservation-sources';
import { FakeFirestore } from '../support/fake-firestore';
import { stayFixture } from '../support/stay-fixtures';

const PMS = { provider: 'CLOUDBEDS', reservationId: 'CB-1', syncedAt: 'x', conflict: null };
const plain = (value: unknown) => JSON.parse(JSON.stringify(value));
const legacy = (ratePlan: 'STANDARD' | 'VPO', extra: object = {}) =>
  ({ ratePlan, quantity: 1, perNight: false, choiceGroup: null, choiceOption: null, itemId: null, ...extra });

describe('ADR-015 migration: reservation sources', () => {
  describe('stays', () => {
    function store(): FakeFirestore {
      const fake = new FakeFirestore();
      const stays = fake.store(STAYS_COLLECTION);
      stays.set('vpo', plain(stayFixture({ stayId: 'vpo', ratePlan: 'VPO' })));
      stays.set('ota', plain(stayFixture({ stayId: 'ota', pms: { ...PMS, origin: { channel: 'OTA', label: 'Expedia' } } as never })));
      stays.set('unknown', plain(stayFixture({ stayId: 'unknown', pms: { ...PMS } as never })));
      stays.set('manual', plain(stayFixture({ stayId: 'manual' })));
      stays.set('done', plain(stayFixture({ stayId: 'done', source: { source: 'OTA', otaChannel: 'AIRBNB', agencyName: null, needsReview: false, setByStaff: true } })));
      return fake;
    }

    it('test_dryRun_reportsEachStaysSource_withoutWriting', async () => {
      const fake = store();
      const before = plain(fake.store(STAYS_COLLECTION).get('vpo'));

      const report = await migrateStaySources(fake as never, { apply: false });

      expect(report).toMatchObject({ apply: false, scanned: 5 });
      expect(report.written).toEqual(expect.arrayContaining([
        { stayId: 'vpo', source: 'DIRECT_VPO', needsReview: false },
        { stayId: 'ota', source: 'OTA', needsReview: false },
        { stayId: 'unknown', source: 'DIRECT_STANDARD', needsReview: true },
        { stayId: 'manual', source: 'DIRECT_STANDARD', needsReview: false },
      ]));
      expect(report.written).toHaveLength(4);
      expect(fake.store(STAYS_COLLECTION).get('vpo')).toEqual(before);
    });

    it('test_apply_writesTheSourceAndItsFilterField_keepingTheEntitlements', async () => {
      const fake = store();
      const entitlements = plain(fake.store(STAYS_COLLECTION).get('ota')?.packageEntitlements);

      await migrateStaySources(fake as never, { apply: true });

      const ota = fake.store(STAYS_COLLECTION).get('ota');
      expect(ota).toMatchObject({ source: { source: 'OTA', otaChannel: 'EXPEDIA', setByStaff: false }, reservationSource: 'OTA' });
      expect(ota?.packageEntitlements).toEqual(entitlements);
      expect((await migrateStaySources(fake as never, { apply: false })).written).toEqual([]);
    });
  });

  describe('catalog inclusions', () => {
    function store(): FakeFirestore {
      const fake = new FakeFirestore();
      const services = fake.store(CATALOG_SERVICES_COLLECTION);
      const svc = (id: string, nameEn: string, packageInclusions: object[]) =>
        services.set(id, { serviceId: id, name: { en: nameEn, es: nameEn }, packageInclusions });
      svc('breakfast', 'In-villa breakfast', [legacy('VPO', { perNight: true })]);
      svc('std-airport', 'Standard Round-Trip Airport Transportation', [legacy('STANDARD')]);
      svc('deep', 'Deep Tissue', [legacy('VPO', { quantity: 2, choiceGroup: 'BESPOKE_CHOICE', choiceOption: 'MASSAGE', itemId: 'deep-60' })]);
      svc('custom', 'Sunset Sail', [legacy('STANDARD'), legacy('VPO', { quantity: 2 })]);
      svc('done', 'Yacht', [{ ...legacy('VPO'), ratePlan: undefined, source: 'DIRECT_VPO' }]);
      svc('none', 'Lux Bar', []);
      return fake;
    }

    it('test_knownServices_takeTheApprovedMatrix_othersAreConvertedOneToOne', async () => {
      const fake = store();

      const report = await migrateServiceInclusions(fake as never, BRANDING_SERVICES, { apply: true });

      const inclusions = (id: string) => fake.store(CATALOG_SERVICES_COLLECTION).get(id)?.packageInclusions as Array<Record<string, unknown>>;
      expect(inclusions('breakfast').map((i) => [i.source, i.perNight])).toEqual([['OTA', true], ['MARKETING_AGENCY', true], ['DIRECT_VPO', true]]);
      expect(inclusions('std-airport')).toEqual([]);
      expect(inclusions('deep')).toEqual([expect.objectContaining({ source: 'DIRECT_VPO', quantity: 2, itemId: 'deep-60', choiceOption: 'MASSAGE' })]);
      expect(inclusions('custom').map((i) => [i.source, i.quantity])).toEqual([
        ['OTA', 1], ['MARKETING_AGENCY', 1], ['DIRECT_STANDARD', 1], ['DIRECT_VPO', 2],
      ]);
      expect(inclusions('breakfast').every((i) => !('ratePlan' in i))).toBe(true);
      expect(report.changed.map((c) => c.serviceId).sort()).toEqual(['breakfast', 'custom', 'deep', 'std-airport']);
    });

    it('test_dryRun_writesNothing_andAMigratedCatalogIsLeftAlone', async () => {
      const fake = store();
      const before = plain(fake.store(CATALOG_SERVICES_COLLECTION).get('breakfast'));

      expect((await migrateServiceInclusions(fake as never, BRANDING_SERVICES, { apply: false })).changed).toHaveLength(4);
      expect(fake.store(CATALOG_SERVICES_COLLECTION).get('breakfast')).toEqual(before);

      await migrateServiceInclusions(fake as never, BRANDING_SERVICES, { apply: true });
      expect((await migrateServiceInclusions(fake as never, BRANDING_SERVICES, { apply: false })).changed).toEqual([]);
    });
  });

  describe('entitlements of open stays (--rebuild-entitlements)', () => {
    const used = (serviceId: string, usedQuantity: number) =>
      ({ serviceId, itemId: null, includedQuantity: 4, usedQuantity, choiceGroup: null, choiceOption: null });

    function store(): FakeFirestore {
      const fake = new FakeFirestore();
      const services = fake.store(CATALOG_SERVICES_COLLECTION);
      // Not migrated yet: the rebuild reads the catalog as the migration leaves it.
      services.set('breakfast', { serviceId: 'breakfast', kind: 'DINING', name: { en: 'In-villa breakfast', es: 'Desayuno' },
        packageInclusions: [legacy('VPO', { perNight: true })] });
      services.set('yacht', { serviceId: 'yacht', kind: 'EXPERIENCE', name: { en: 'Sunset Sail', es: 'Vela' },
        packageInclusions: [legacy('VPO')] });
      const stays = fake.store(STAYS_COLLECTION);
      const ota = { pms: { ...PMS, origin: { channel: 'OTA', label: 'Booking.com' } } as never };
      stays.set('ota', plain(stayFixture({ stayId: 'ota', nights: 3, packageEntitlements: [], ...ota })));
      stays.set('vpo', plain(stayFixture({ stayId: 'vpo', nights: 4, ratePlan: 'VPO', status: 'ACTIVE_STAY',
        packageEntitlements: [used('breakfast', 2)] })));
      stays.set('gone', plain(stayFixture({ stayId: 'gone', nights: 3, status: 'CHECKED_OUT', packageEntitlements: [], ...ota })));
      stays.set('direct', plain(stayFixture({ stayId: 'direct', nights: 3, packageEntitlements: [] })));
      return fake;
    }
    const pairs = (list: Array<{ serviceId: string; includedQuantity: number; usedQuantity: number }>) =>
      list.map((e) => [e.serviceId, e.includedQuantity, e.usedQuantity]);

    it('test_dryRun_reportsTheNewInclusionsOfOpenStays_withoutWriting', async () => {
      const fake = store();

      const report = await rebuildStayEntitlements(fake as never, BRANDING_SERVICES, { apply: false });

      expect(report.apply).toBe(false);
      expect(report.changed.map((c) => c.stayId).sort()).toEqual(['ota', 'vpo']);
      const ota = report.changed.find((c) => c.stayId === 'ota');
      expect(ota).toMatchObject({ source: 'OTA', before: [], after: [['breakfast', 3]] });
      expect(fake.store(STAYS_COLLECTION).get('ota')?.packageEntitlements).toEqual([]);
    });

    it('test_apply_keepsWhatWasUsed_andSkipsDepartedAndUnchangedStays', async () => {
      const fake = store();

      await rebuildStayEntitlements(fake as never, BRANDING_SERVICES, { apply: true });

      const stays = fake.store(STAYS_COLLECTION);
      expect(pairs(stays.get('ota')?.packageEntitlements as never)).toEqual([['breakfast', 3, 0]]);
      expect(pairs(stays.get('vpo')?.packageEntitlements as never)).toEqual(expect.arrayContaining([['breakfast', 4, 2]]));
      expect(stays.get('gone')?.packageEntitlements).toEqual([]);
      expect(stays.get('direct')?.packageEntitlements).toEqual([]);
      expect((await rebuildStayEntitlements(fake as never, BRANDING_SERVICES, { apply: false })).changed).toEqual([]);
    });
  });
});
