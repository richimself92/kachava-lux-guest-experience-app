import { CatalogItem } from '../../src/domain/catalog/catalog.models';
import {
  PRESTOCKING_CATEGORIES,
  PRESTOCKING_CATEGORY_PHOTOS,
  PRESTOCKING_ITEMS,
} from '../../src/provisioning/branding/prestocking-official.data';
import { planPrestockingCovers } from '../../src/provisioning/prestocking-images';

const PREFIX = 'catalog/branding/services/prestocking/';
const pathOf = (photo: { file: string }) => `${PREFIX}${photo.file.split('/').pop()}`;
const image = (storagePath: string) => ({ storagePath, alt: { en: '', es: '' }, usageRightsConfirmed: true });
const item = (over: Partial<CatalogItem>): CatalogItem =>
  ({ itemId: 'i1', name: { en: 'Potato crisps', es: '' }, category: PRESTOCKING_CATEGORIES[0], image: null, status: 'ACTIVE', ...over }) as CatalogItem;

describe('pre-stocking category covers', () => {
  it('test_everyOfficialCategory_hasOnePhoto', () => {
    expect(Object.keys(PRESTOCKING_CATEGORY_PHOTOS)).toEqual(PRESTOCKING_CATEGORIES);
    expect(new Set(PRESTOCKING_ITEMS.map((i) => PRESTOCKING_CATEGORY_PHOTOS[i.category as string]?.file)).size).toBe(10);
  });

  it('test_eachCategory_getsItsCover_inCatalogOrder', () => {
    const plan = planPrestockingCovers([], PRESTOCKING_CATEGORY_PHOTOS, pathOf, PREFIX);

    expect(plan.covers).toHaveLength(10);
    expect(plan.covers[0]).toEqual({
      category: PRESTOCKING_CATEGORIES[0],
      image: { storagePath: `${PREFIX}snacks.jpg`, alt: PRESTOCKING_CATEGORY_PHOTOS[PRESTOCKING_CATEGORIES[0]].alt, usageRightsConfirmed: true },
    });
  });

  it('test_itemsShowingACategoryPhoto_loseIt_staffPhotosAreKept', () => {
    const plan = planPrestockingCovers([
      item({ itemId: 'cat', image: image(`${PREFIX}snacks.jpg`) as CatalogItem['image'] }),
      item({ itemId: 'own', name: { en: 'Own', es: '' }, image: image('catalog/services/items/own.jpg') as CatalogItem['image'] }),
      item({ itemId: 'off', status: 'DISABLED', image: image(`${PREFIX}dairy.jpg`) as CatalogItem['image'] }),
      item({ itemId: 'plain' }),
      item({ itemId: 'odd', name: { en: 'Odd', es: '' }, category: 'Unknown' }),
    ], PRESTOCKING_CATEGORY_PHOTOS, pathOf, PREFIX);

    expect(plan.clearItems).toEqual([{ itemId: 'cat', name: 'Potato crisps' }, { itemId: 'off', name: 'Potato crisps' }]);
    expect(plan.keptOwn).toEqual(['Own']);
    expect(plan.categoriesWithoutCover).toEqual(['Unknown']);
  });
});
