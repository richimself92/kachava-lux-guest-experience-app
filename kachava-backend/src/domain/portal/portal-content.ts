import { LocalizedText } from '../catalog/catalog.models';
import { BusinessRuleError } from '../domain-errors';

/** Editorial card of the guest Home carousel: opens a catalog service or an external page. */
export interface FeaturedSlide {
  id: string;
  title: LocalizedText;
  subtitle: LocalizedText;
  /** `https://…` URL, a bundled `assets/…` image, or a catalog upload storage path. */
  imageUrlOrPath: string;
  targetServiceId: string | null;
  externalUrl: string | null;
}

/** A question guests often ask, answered by the resort. */
export interface FaqEntry {
  question: LocalizedText;
  answer: LocalizedText;
}

/** A number guests may need in an emergency (Red Cross, clinic, police...). */
export interface EmergencyContact {
  label: LocalizedText;
  phone: string;
}

export const FAQ_MAX = 30;
export const EMERGENCY_CONTACTS_MAX = 10;

export interface MapDirections {
  address: LocalizedText;
  coordinatesLabel: string;
  mapUrl: string;
}

export interface ContactAndSocials {
  messagingPhone: string;
  reservationsEmail: string;
  instagram: string;
  tiktok: string;
  facebook: string;
  youtube: string;
  spotify: string;
  footerFinePrint: LocalizedText;
  /** A number guests call when something cannot wait; '' hides the button. */
  urgentPhone: string;
  /** How soon the Resort Host answers, in the resort's words ("Usually within 15 minutes"). */
  responseTime: LocalizedText;
}

/**
 * One-time welcome on the guest's first visit: a short story and a carousel of the services beyond
 * lodging. Slides reuse [FeaturedSlide]; [headline] may contain `{firstName}`.
 */
export interface WelcomeModal extends WelcomeCopy {
  enabled: boolean;
  slides: FeaturedSlide[];
  /** ADR-015: the copy PACKAGE (VPO) stays read; an empty field falls back to the general copy. */
  packageCopy: WelcomeCopy;
}

/** The words of the welcome: eyebrow, headline (may contain `{firstName}`) and story. */
export interface WelcomeCopy {
  eyebrow: LocalizedText;
  headline: LocalizedText;
  story: LocalizedText;
}

/** Guest Home content set by HOST_ADMIN (ResortSettings.portalContent). Empty = not configured. */
export interface PortalContent {
  welcomeTitle: LocalizedText;
  welcomeSubtitle: LocalizedText;
  /** Overrides the villa photo on the Home hero; '' = the villa's photo (or the bundled facade). */
  heroImageUrlOrPath: string;
  checkInInstructions: LocalizedText;
  villaInformation: LocalizedText;
  houseRules: LocalizedText;
  mapDirections: MapDirections;
  featuredSlides: FeaturedSlide[];
  contactAndSocials: ContactAndSocials;
  welcomeModal: WelcomeModal;
  /** Guest information: frequent questions and emergency numbers; empty until set. */
  faq: FaqEntry[];
  emergencyContacts: EmergencyContact[];
}

export const FEATURED_SLIDES_MAX = 12;

const emptyText = (): LocalizedText => ({ en: '', es: '' });

export function emptyWelcomeCopy(): WelcomeCopy {
  return { eyebrow: emptyText(), headline: emptyText(), story: emptyText() };
}

export function emptyPortalContent(): PortalContent {
  return {
    welcomeTitle: emptyText(),
    welcomeSubtitle: emptyText(),
    heroImageUrlOrPath: '',
    checkInInstructions: emptyText(),
    villaInformation: emptyText(),
    houseRules: emptyText(),
    mapDirections: { address: emptyText(), coordinatesLabel: '', mapUrl: '' },
    featuredSlides: [],
    contactAndSocials: {
      urgentPhone: '', responseTime: emptyText(),
      messagingPhone: '', reservationsEmail: '', instagram: '', tiktok: '', facebook: '', youtube: '',
      spotify: '', footerFinePrint: emptyText(),
    },
    welcomeModal: { enabled: false, ...emptyWelcomeCopy(), slides: [], packageCopy: emptyWelcomeCopy() },
    faq: [],
    emergencyContacts: [],
  };
}

type TextInput = { en?: string; es?: string } | undefined;
type Input<T> = { [K in keyof T]?: T[K] extends LocalizedText ? TextInput : T[K] extends string ? string : unknown };

type SlideInput = Input<FeaturedSlide> & { targetServiceId?: string | null; externalUrl?: string | null };

export interface PortalContentInput
  extends Omit<
    Input<PortalContent>,
    'mapDirections' | 'featuredSlides' | 'contactAndSocials' | 'welcomeModal' | 'faq' | 'emergencyContacts'
  > {
  faq?: Input<FaqEntry>[];
  emergencyContacts?: Input<EmergencyContact>[];
  mapDirections?: Input<MapDirections>;
  featuredSlides?: SlideInput[];
  contactAndSocials?: Input<ContactAndSocials>;
  welcomeModal?: Omit<Input<WelcomeModal>, 'slides' | 'enabled' | 'packageCopy'> & {
    enabled?: boolean;
    slides?: SlideInput[];
    packageCopy?: Input<WelcomeCopy>;
  };
}

const trimText = (value: TextInput): LocalizedText => ({ en: value?.en?.trim() ?? '', es: value?.es?.trim() ?? '' });
const trim = (value: unknown): string => (typeof value === 'string' ? value.trim() : '');
const orNull = (value: unknown): string | null => trim(value) || null;

/** The full block from a validated PATCH: text trimmed, absent fields empty (422 on repeated slide ids). */
export function normalizePortalContent(input: PortalContentInput): PortalContent {
  const slides = (input.featuredSlides ?? []).map(normalizeSlide);
  assertUniqueSlideIds(slides);
  return {
    welcomeTitle: trimText(input.welcomeTitle),
    welcomeSubtitle: trimText(input.welcomeSubtitle),
    heroImageUrlOrPath: trim(input.heroImageUrlOrPath),
    checkInInstructions: trimText(input.checkInInstructions),
    villaInformation: trimText(input.villaInformation),
    houseRules: trimText(input.houseRules),
    mapDirections: normalizeMap(input.mapDirections),
    featuredSlides: slides,
    contactAndSocials: normalizeContacts(input.contactAndSocials),
    welcomeModal: normalizeWelcome(input.welcomeModal),
    faq: (input.faq ?? [])
      .map((e) => ({ question: trimText(e.question), answer: trimText(e.answer) }))
      .filter((e) => hasText(e.question) || hasText(e.answer)),
    emergencyContacts: (input.emergencyContacts ?? [])
      .map((c) => ({ label: trimText(c.label), phone: trim(c.phone) }))
      .filter((c) => c.phone !== ''),
  };
}

const hasText = (text: LocalizedText): boolean => text.en !== '' || text.es !== '';

/** Absent = disabled and empty (a PATCH replaces the whole portal block). */
function normalizeWelcome(modal: PortalContentInput['welcomeModal']): WelcomeModal {
  const slides = (modal?.slides ?? []).map(normalizeSlide);
  assertUniqueSlideIds(slides);
  return { enabled: modal?.enabled === true, ...normalizeCopy(modal), slides, packageCopy: normalizeCopy(modal?.packageCopy) };
}

function normalizeCopy(copy: Input<WelcomeCopy> | undefined): WelcomeCopy {
  return { eyebrow: trimText(copy?.eyebrow), headline: trimText(copy?.headline), story: trimText(copy?.story) };
}

function normalizeSlide(slide: SlideInput): FeaturedSlide {
  return {
    id: trim(slide.id),
    title: trimText(slide.title),
    subtitle: trimText(slide.subtitle),
    imageUrlOrPath: trim(slide.imageUrlOrPath),
    targetServiceId: orNull(slide.targetServiceId),
    externalUrl: orNull(slide.externalUrl),
  };
}

function normalizeMap(map: Input<MapDirections> | undefined): MapDirections {
  return { address: trimText(map?.address), coordinatesLabel: trim(map?.coordinatesLabel), mapUrl: trim(map?.mapUrl) };
}

function normalizeContacts(c: Input<ContactAndSocials> | undefined): ContactAndSocials {
  return {
    messagingPhone: trim(c?.messagingPhone),
    reservationsEmail: trim(c?.reservationsEmail),
    instagram: trim(c?.instagram),
    tiktok: trim(c?.tiktok),
    facebook: trim(c?.facebook),
    youtube: trim(c?.youtube),
    spotify: trim(c?.spotify),
    footerFinePrint: trimText(c?.footerFinePrint),
    urgentPhone: trim(c?.urgentPhone),
    responseTime: trimText(c?.responseTime),
  };
}

function assertUniqueSlideIds(slides: FeaturedSlide[]): void {
  const ids = slides.map((s) => s.id);
  const repeated = ids.filter((id, index) => ids.indexOf(id) !== index);
  if (repeated.length > 0) {
    throw new BusinessRuleError('Featured slide ids must be unique', repeated.map((id) => `${id} is repeated`));
  }
}
