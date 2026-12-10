import { PortalContentInput } from '../domain/portal/portal-content';
import { ServiceRefs } from './branding-catalog-step';

type SlideInput = NonNullable<PortalContentInput['featuredSlides']>[number];

/** Which welcome slides (by provisioning key) have a cover to show, and which stay hidden. */
export interface WelcomeSlidesReport {
  shown: string[];
  hidden: string[];
}

const keyOf = (slide: SlideInput) => String(slide.targetServiceId ?? '');

/**
 * Slides point at provisioned services by key: swap in their ids and covers. A Home slide keeps its
 * own image when the service has no cover; a welcome slide is hidden instead (no stand-in photos).
 */
export function withServiceRefs(
  content: PortalContentInput,
  refs: ServiceRefs,
): { content: PortalContentInput; welcome: WelcomeSlidesReport } {
  const featuredSlides = (content.featuredSlides ?? []).map((slide) => {
    const ref = refs.get(keyOf(slide));
    return { ...slide, targetServiceId: ref?.id ?? null, imageUrlOrPath: ref?.cover?.storagePath ?? slide.imageUrlOrPath };
  });
  const welcomeSlides = content.welcomeModal?.slides ?? [];
  const covered = welcomeSlides.filter((slide) => refs.get(keyOf(slide))?.cover);
  const welcome = {
    shown: covered.map(keyOf),
    hidden: welcomeSlides.filter((slide) => !covered.includes(slide)).map(keyOf),
  };
  const slides = covered.map((slide) => {
    const ref = refs.get(keyOf(slide))!;
    return { ...slide, targetServiceId: ref.id, imageUrlOrPath: ref.cover!.storagePath };
  });
  const welcomeModal = content.welcomeModal ? { ...content.welcomeModal, slides } : undefined;
  return { content: { ...content, featuredSlides, ...(welcomeModal ? { welcomeModal } : {}) }, welcome };
}
