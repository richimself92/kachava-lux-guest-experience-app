import { CatalogItem } from '../../src/domain/catalog/catalog.models';
import {
  PRESTOCKING_CATEGORIES,
  PRESTOCKING_CATEGORY_PHOTOS,
  PRESTOCKING_ITEMS,
} from '../../src/provisioning/branding/prestocking-official.data';
import { planPrestockingImages } from '../../src/provisioning/prestocking-images';

const PREFIX = 'catalog/branding/services/prestocking/';
const pathOf = (photo: { file: string }) => `${PREFIX}${photo.file.split('/').pop()}`;
const item = (over: Partial<CatalogItem>): CatalogItem =>
  ({ itemId: 'i1', name: { en: 'Potato crisps', es: '' }, category: PRESTOCKING_CATEGORIES[0], image: null, status: 'ACTIVE', ...over }) as CatalogItem;

describe('pre-stocking category photos', () => {
  it('test_everyOfficialCategory_hasOnePhoto', () => {
    expect(Object.keys(PRESTOCKING_CATEGORY_PHOTOS)).toEqual(PRESTOCKING_CATEGORIES);
    expect(new Set(PRESTOCKING_ITEMS.map((i) => PRESTOCKING_CATEGORY_PHOTOS[i.category as string]?.file)).size).toBe(11);
  });

  it('test_itemsWithoutAPhoto_getTheirCategoryPhoto', () => {
    const plan = planPrestockingImages([item({})], PRESTOCKING_CATEGORY_PHOTOS, pathOf, PREFIX);
    expect(plan.assign).toEqual([{
      itemId: 'i1', name: 'Potato crisps',
      image: { storagePath: `${PREFIX}snacks.jpg`, alt: PRESTOCKING_CATEGORY_PHOTOS[PRESTOCKING_CATEGORIES[0]].alt, usageRightsConfirmed: true },
    }]);
  });

  it('test_aStaffPhoto_isKept_andUpToDateOrInactiveItemsAreSkipped', () => {
    const plan = planPrestockingImages([
      item({ itemId: 'own', image: { storagePath: 'catalog/services/items/own.jpg', alt: { en: '', es: '' } } as CatalogItem['image'] }),
      item({ itemId: 'done', image: { storagePath: `${PREFIX}snacks.jpg`, alt: { en: '', es: '' } } as CatalogItem['image'] }),
      item({ itemId: 'off', status: 'DISABLED' }),
      item({ itemId: 'odd', category: 'Unknown' }),
    ], PRESTOCKING_CATEGORY_PHOTOS, pathOf, PREFIX);
    expect(plan).toEqual({ assign: [], keptOwn: ['Potato crisps'], noPhoto: ['Potato crisps'] });
  });
});
