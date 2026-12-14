import { CatalogImage, CatalogItem } from '../domain/catalog/catalog.models';
import { CategoryPhoto } from './branding/prestocking-official.data';

export interface PrestockingImagePlan {
  /** Items that get (or move to) their category photo. */
  assign: Array<{ itemId: string; name: string; image: CatalogImage }>;
  /** Items with a photo uploaded by staff: kept. */
  keptOwn: string[];
  /** Active items whose category has no photo. */
  noPhoto: string[];
}

/**
 * Which pre-stocking items show their category photo: every ACTIVE item without its own photo. A photo
 * outside `categoryPrefix` was uploaded by staff and always wins.
 */
export function planPrestockingImages(
  items: CatalogItem[],
  photos: Record<string, CategoryPhoto>,
  storagePathOf: (photo: CategoryPhoto) => string,
  categoryPrefix: string,
): PrestockingImagePlan {
  const plan: PrestockingImagePlan = { assign: [], keptOwn: [], noPhoto: [] };
  for (const item of items.filter((i) => i.status === 'ACTIVE')) {
    const current = item.image?.storagePath ?? null;
    if (current && !current.startsWith(categoryPrefix)) {
      plan.keptOwn.push(item.name.en);
      continue;
    }
    const photo = item.category ? photos[item.category] : undefined;
    if (!photo) {
      plan.noPhoto.push(item.name.en);
      continue;
    }
    const storagePath = storagePathOf(photo);
    if (current !== storagePath) {
      plan.assign.push({ itemId: item.itemId, name: item.name.en, image: { storagePath, alt: { ...photo.alt }, usageRightsConfirmed: true } });
    }
  }
  return plan;
}
