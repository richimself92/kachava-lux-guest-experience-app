import { ImageUrlResolver } from '../catalog/catalog-rules';
import { ResortSettings } from '../models/resort-config.models';
import { emptyWelcomeCopy, FeaturedSlide, PortalContent, WelcomeModal } from './portal-content';

/** Full URLs and bundled `assets/…` images pass through; anything else is a catalog storage path. */
export function resolveImageRef(ref: string, urlOf: ImageUrlResolver): string | null {
  if (!ref) return null;
  if (/^https?:\/\//i.test(ref) || ref.startsWith('assets/')) return ref;
  return urlOf(ref.replace(/^\//, ''));
}

function toSlideView({ imageUrlOrPath, ...slide }: FeaturedSlide, urlOf: ImageUrlResolver) {
  return { ...structuredClone(slide), imageUrl: resolveImageRef(imageUrlOrPath, urlOf) };
}

/** Guest Home content, the resort's check-in / check-out times and the Resort Host's hours (no staff-only settings). */
export function toGuestPortalView(
  settings: Pick<ResortSettings, 'portalContent' | 'checkInTime' | 'checkOutTime' | 'officeHours'>,
  urlOf: ImageUrlResolver,
) {
  const { heroImageUrlOrPath, featuredSlides, welcomeModal, ...content }: PortalContent = settings.portalContent;
  return {
    ...structuredClone(content),
    heroImageUrl: resolveImageRef(heroImageUrlOrPath, urlOf),
    featuredSlides: featuredSlides.map((slide) => toSlideView(slide, urlOf)),
    welcomeModal: toWelcomeView(welcomeModal, urlOf),
    stayTimes: { checkInTime: settings.checkInTime, checkOutTime: settings.checkOutTime },
    /** When the Resort Host answers (Settings › office hours, resort time). */
    hostHours: { ...settings.officeHours },
  };
}

/** Modals stored before ADR-015 have no package copy: it reads empty (the general copy shows). */
function toWelcomeView(modal: WelcomeModal, urlOf: ImageUrlResolver) {
  return {
    ...structuredClone(modal),
    packageCopy: structuredClone(modal.packageCopy ?? emptyWelcomeCopy()),
    slides: modal.slides.map((s) => toSlideView(s, urlOf)),
  };
}

export type GuestPortalView = ReturnType<typeof toGuestPortalView>;
