import { CatalogImage, LocalizedText } from '../catalog/catalog.models';
import { BusinessRuleError } from '../domain-errors';

/**
 * The three residence configurations of the 8 Kachava Lux villas: every villa has 3 bedrooms and hosts 6 adults
 * + 2 children under 3. Staff pick one in the admin to prefill a villa; the villa document then holds its own
 * values (presets never override it).
 */
export const VILLA_CATEGORIES = ['KAAN', 'KUHUL', 'NAAY'] as const;
export type VillaCategory = (typeof VILLA_CATEGORIES)[number];

export interface VillaCategoryPreset {
  category: VillaCategory;
  name: string;
  villaCount: number;
  bedrooms: number;
  bathrooms: number;
  areaSqFt: number;
  maxAdults: number;
  maxChildrenUnder3: number;
  /** maxAdults + maxChildrenUnder3. */
  capacity: number;
  highlights: LocalizedText;
}

const THREE_BEDROOMS: LocalizedText = {
  en: '3 bedrooms (King master + 2 Queen suites), 3.5 bathrooms, TV room, 2,560 sq ft.',
  es: '3 recámaras (principal King + 2 suites Queen), 3.5 baños, sala de TV, 2,560 ft².',
};

const MAX_ADULTS = 6;
const MAX_CHILDREN_UNDER_3 = 2;

function preset(category: VillaCategory, name: string, villaCount: number, highlights: LocalizedText): VillaCategoryPreset {
  return {
    category, name, villaCount, bedrooms: 3, bathrooms: 3.5, areaSqFt: 2560,
    maxAdults: MAX_ADULTS, maxChildrenUnder3: MAX_CHILDREN_UNDER_3, capacity: MAX_ADULTS + MAX_CHILDREN_UNDER_3,
    highlights,
  };
}

export const VILLA_CATEGORY_PRESETS: readonly VillaCategoryPreset[] = [
  preset('KAAN', 'Ka’an', 2, THREE_BEDROOMS),
  preset('KUHUL', 'K’uhul', 2, {
    en: `Divine: Santo Tomás marble floors, bespoke carpentry and natural stone. ${THREE_BEDROOMS.en}`,
    es: `Divina: pisos de mármol Santo Tomás, carpintería a la medida y piedra natural. ${THREE_BEDROOMS.es}`,
  }),
  preset('NAAY', 'Náay', 4, THREE_BEDROOMS),
];

export function villaCategoryPreset(category: string): VillaCategoryPreset | null {
  return VILLA_CATEGORY_PRESETS.find((p) => p.category === category) ?? null;
}

/** What a villa allows; villas without the adult/infant split only have `capacity`. */
export interface OccupancyPolicy {
  name: string;
  capacity: number;
  maxAdults?: number | null;
  maxChildrenUnder3?: number | null;
}

export interface Party {
  adults: number;
  childrenUnder3: number;
}

/** Why `party` cannot stay in the villa (empty when it fits). */
export function occupancyProblems(villa: OccupancyPolicy, party: Party): string[] {
  if (party.adults < 1) return ['A stay needs at least 1 adult'];
  const { maxAdults, maxChildrenUnder3 } = villa;
  if (maxAdults == null || maxChildrenUnder3 == null) {
    const total = party.adults + party.childrenUnder3;
    return total > villa.capacity ? [`${villa.name} hosts at most ${villa.capacity} guests`] : [];
  }
  return [
    ...(party.adults > maxAdults ? [`${villa.name} hosts at most ${maxAdults} adults`] : []),
    ...(party.childrenUnder3 > maxChildrenUnder3
      ? [`${villa.name} hosts at most ${maxChildrenUnder3} children under 3`]
      : []),
  ];
}

/** 422 when the party does not fit the villa. */
export function assertOccupancy(villa: OccupancyPolicy, party: Party): void {
  const problems = occupancyProblems(villa, party);
  if (problems.length > 0) throw new BusinessRuleError(problems.join('; '), problems);
}

type HeroInput = { storagePath: string; alt?: Partial<LocalizedText>; usageRightsConfirmed?: boolean } | string | null | undefined;

/** A stored or requested villa hero as an image (a bare storage path gets no alt text). */
export function heroImageOf(input: HeroInput): CatalogImage | null {
  if (!input) return null;
  if (typeof input === 'string') return { storagePath: input.trim(), alt: { en: '', es: '' }, usageRightsConfirmed: false };
  return {
    storagePath: input.storagePath.trim(),
    alt: { en: input.alt?.en?.trim() ?? '', es: input.alt?.es?.trim() ?? '' },
    usageRightsConfirmed: input.usageRightsConfirmed === true,
  };
}
