import { CatalogItem, CategoryCover } from '../domain/catalog/catalog.models';
import { CategoryPhoto } from './branding/prestocking-official.data';

export interface PrestockingCoverPlan {
  /** The service's category covers, in catalog order. */
  covers: CategoryCover[];
  /** Items still showing a category photo: their image is removed (items go without photo). */
  clearItems: Array<{ itemId: string; name: string }>;
  /** Items with a photo uploaded by staff: kept. */
  keptOwn: string[];
  /** Categories of active items that have no cover. */
  categoriesWithoutCover: string[];
}

/**
 * Villa Pre-Stocking photos live on the service, one cover per category, and items carry none. A photo
 * outside `categoryPrefix` was uploaded by staff and is kept.
 */
export function planPrestockingCovers(
  items: CatalogItem[],
  photos: Record<string, CategoryPhoto>,
  storagePathOf: (photo: CategoryPhoto) => string,
  categoryPrefix: string,
): PrestockingCoverPlan {
  const covers = Object.entries(photos).map(([category, photo]) => ({
    category, image: { storagePath: storagePathOf(photo), alt: { ...photo.alt }, usageRightsConfirmed: true },
  }));
  const path = (i: CatalogItem) => i.image?.storagePath ?? '';
  const active = items.filter((i) => i.status === 'ACTIVE');
  return {
    covers,
    clearItems: items.filter((i) => path(i).startsWith(categoryPrefix)).map((i) => ({ itemId: i.itemId, name: i.name.en })),
    keptOwn: items.filter((i) => path(i) && !path(i).startsWith(categoryPrefix)).map((i) => i.name.en),
    categoriesWithoutCover: [...new Set(active.map((i) => i.category ?? '').filter((c) => c && !photos[c]))],
  };
}
