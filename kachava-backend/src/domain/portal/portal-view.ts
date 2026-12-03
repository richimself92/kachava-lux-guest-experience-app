import { ImageUrlResolver } from '../catalog/catalog-rules';
import { ResortSettings } from '../models/resort-config.models';
import { FeaturedSlide, PortalContent } from './portal-content';

/** Full URLs and bundled `assets/…` images pass through; anything else is a catalog storage path. */
export function resolveImageRef(ref: string, urlOf: ImageUrlResolver): string | null {
  if (!ref) return null;
  if (/^https?:\/\//i.test(ref) || ref.startsWith('assets/')) return ref;
  return urlOf(ref.replace(/^\//, ''));
}

function toSlideView({ imageUrlOrPath, ...slide }: FeaturedSlide, urlOf: ImageUrlResolver) {
  return { ...structuredClone(slide), imageUrl: resolveImageRef(imageUrlOrPath, urlOf) };
}

/** Guest Home content plus the resort's check-in / check-out times (no staff-only settings). */
export function toGuestPortalView(
  settings: Pick<ResortSettings, 'portalContent' | 'checkInTime' | 'checkOutTime'>,
  urlOf: ImageUrlResolver,
) {
  const { heroImageUrlOrPath, featuredSlides, welcomeModal, ...content }: PortalContent = settings.portalContent;
  return {
    ...structuredClone(content),
    heroImageUrl: resolveImageRef(heroImageUrlOrPath, urlOf),
    featuredSlides: featuredSlides.map((slide) => toSlideView(slide, urlOf)),
    welcomeModal: { ...structuredClone(welcomeModal), slides: welcomeModal.slides.map((s) => toSlideView(s, urlOf)) },
    stayTimes: { checkInTime: settings.checkInTime, checkOutTime: settings.checkOutTime },
  };
}

export type GuestPortalView = ReturnType<typeof toGuestPortalView>;
