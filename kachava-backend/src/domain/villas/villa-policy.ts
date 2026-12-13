import { CatalogImage, LocalizedText } from '../catalog/catalog.models';
import { BusinessRuleError } from '../domain-errors';
import { inventoryKey } from './inventory-names';

/**
 * The three official categories of the 8 Kachava Lux villas, as in Cloudbeds (2 K’uhul, 4 Náay,
 * 2 Ka’an). Staff pick one in the admin to prefill a villa; the villa document then holds its own
 * values (presets never override it). The old Ka’an VIP / Náay VIP categories are retired: villas
 * stored with them keep their own values and simply have no preset.
 */
export const VILLA_CATEGORIES = ['KUHUL', 'NAAY', 'KAAN'] as const;
export type VillaCategory = (typeof VILLA_CATEGORIES)[number];

export interface VillaCategoryPreset {
  category: VillaCategory;
  name: string;
  /** Short names staff or Cloudbeds may use for the category (`K’uhul`, `Kuhul`). */
  aliases: string[];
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

function preset(category: VillaCategory, name: string, aliases: string[], villaCount: number, highlights: LocalizedText) {
  const maxAdults = 6;
  const maxChildrenUnder3 = 2;
  return {
    category, name, aliases, villaCount, bedrooms: 3, bathrooms: 3.5, areaSqFt: 2560,
    maxAdults, maxChildrenUnder3, capacity: maxAdults + maxChildrenUnder3, highlights,
  } satisfies VillaCategoryPreset;
}

export const VILLA_CATEGORY_PRESETS: readonly VillaCategoryPreset[] = [
  preset('KUHUL', 'Villa K’uhul — Divine', ['K’uhul', 'Kuhul'], 2, {
    en: `Divine: Santo Tomás marble floors, bespoke carpentry and natural stone. ${THREE_BEDROOMS.en}`,
    es: `Divina: pisos de mármol Santo Tomás, carpintería a la medida y piedra natural. ${THREE_BEDROOMS.es}`,
  }),
  preset('NAAY', 'Villa Náay — Dream', ['Náay', 'Naay'], 4, {
    en: `Dream: private pool, jacuzzi and rooftop grill. ${THREE_BEDROOMS.en}`,
    es: `Sueño: alberca privada, jacuzzi y asador en la azotea. ${THREE_BEDROOMS.es}`,
  }),
  preset('KAAN', 'Villa Ka’an — Heaven', ['Ka’an', 'Kaan'], 2, {
    en: `Heaven: private pool, jacuzzi and rooftop grill. ${THREE_BEDROOMS.en}`,
    es: `Cielo: alberca privada, jacuzzi y asador en la azotea. ${THREE_BEDROOMS.es}`,
  }),
];

/** The preset of a category code (`KUHUL`) or name (`Villa K’uhul — Divine`, `Kuhul`), or null. */
export function villaCategoryPreset(category: string): VillaCategoryPreset | null {
  const key = inventoryKey(category);
  if (!key) return null;
  return VILLA_CATEGORY_PRESETS.find(
    (p) => [p.category, p.name, ...p.aliases].some((name) => inventoryKey(name) === key),
  ) ?? null;
}

export interface OfficialVilla {
  number: number;
  /** `Villa 101`: the villa name in Kachava (and its Wi-Fi network `Villa_101`). */
  name: string;
  category: VillaCategory;
  /** The physical room name in Cloudbeds, spelled as there. */
  cloudbedsRoomName: string;
}

const official = (number: number, category: VillaCategory, cloudbedsRoomName: string): OfficialVilla =>
  ({ number, name: `Villa ${number}`, category, cloudbedsRoomName });

/** The official inventory: 101–102 K’uhul, 103–106 Náay, 107–108 Ka’an (Cloudbeds, 2026-12). */
export const OFFICIAL_VILLAS: readonly OfficialVilla[] = [
  official(101, 'KUHUL', 'K’uhul -101'),
  official(102, 'KUHUL', 'K’uhul -102'),
  official(103, 'NAAY', 'Náay-103'),
  official(104, 'NAAY', 'Náay-104'),
  official(105, 'NAAY', 'Náay-105'),
  official(106, 'NAAY', 'Náay-106'),
  official(107, 'KAAN', 'Ka’an - 107'),
  official(108, 'KAAN', 'Ka’an - 108'),
];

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
