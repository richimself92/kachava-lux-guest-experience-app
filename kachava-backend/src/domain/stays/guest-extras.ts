import { BusinessRuleError } from '../domain-errors';
import { StayPolicies } from '../models/resort-config.models';

/**
 * What the guest tells the resort about a celebration and their pets (1.2 Preferences, owner
 * decision 2026-12-11). Stored on the stay's personalization; staff read one line of each.
 */
export const CELEBRATION_TYPES = ['NONE', 'BIRTHDAY', 'ANNIVERSARY', 'HONEYMOON', 'PROPOSAL', 'OTHER'] as const;
export type CelebrationType = (typeof CELEBRATION_TYPES)[number];

export const PET_SPECIES = ['DOG', 'CAT', 'OTHER'] as const;
export type PetSpecies = (typeof PET_SPECIES)[number];
/** What a guest can declare: the resort accepts dogs only (CAT/OTHER stay readable on older stays). */
export const GUEST_PET_SPECIES: readonly PetSpecies[] = ['DOG'];

export interface GuestCelebration {
  type: CelebrationType;
  /** YYYY-MM-DD, or null when not given. */
  date: string | null;
  /** Who is celebrated. */
  honoree: string;
  note: string;
}

export interface GuestPet {
  species: PetSpecies;
  name: string;
  weightLbs: number;
}

export interface GuestPets {
  travelling: boolean;
  pets: GuestPet[];
  note: string;
}

const DAY = /^\d{4}-\d{2}-\d{2}$/;
const clean = (value: string | undefined) => (value ?? '').trim();

function realDay(value: string): boolean {
  const parsed = new Date(`${value}T00:00:00Z`);
  return DAY.test(value) && !Number.isNaN(parsed.getTime()) && parsed.toISOString().startsWith(value);
}

export function normalizeCelebration(input: Partial<GuestCelebration> & { type: CelebrationType }): GuestCelebration {
  if (input.type === 'NONE') return { type: 'NONE', date: null, honoree: '', note: '' };
  const date = clean(input.date ?? undefined);
  if (date && !realDay(date)) throw new BusinessRuleError(`Invalid celebration date: ${date}`);
  return { type: input.type, date: date || null, honoree: clean(input.honoree), note: clean(input.note) };
}

export function normalizePets(input: { travelling: boolean; pets?: GuestPet[]; note?: string }): GuestPets {
  if (!input.travelling) return { travelling: false, pets: [], note: '' };
  const pets = (input.pets ?? []).map((pet) => ({ species: pet.species, name: clean(pet.name), weightLbs: pet.weightLbs }));
  if (pets.length === 0) throw new BusinessRuleError('Add at least one pet, or say you travel without pets');
  return { travelling: true, pets, note: clean(input.note) };
}

/** The resort's pet policy (Settings › Stay policies). */
export function assertPetsFitPolicy(pets: GuestPets, policy: Pick<StayPolicies, 'maxPets' | 'petsMaxCombinedLbs'>): void {
  if (pets.pets.length > policy.maxPets) throw new BusinessRuleError(`At most ${policy.maxPets} pets per stay`);
  const total = pets.pets.reduce((sum, pet) => sum + pet.weightLbs, 0);
  if (total > policy.petsMaxCombinedLbs) {
    throw new BusinessRuleError(`Pets may weigh at most ${policy.petsMaxCombinedLbs} lb combined (${total} lb)`);
  }
}

/** What the guest app shows before pets are sent (null = the resort set no limit). */
export function toGuestPetPolicy(policy: Pick<StayPolicies, 'maxPets' | 'petsMaxCombinedLbs'> | null) {
  return policy ? { maxPets: policy.maxPets, maxCombinedLbs: policy.petsMaxCombinedLbs } : null;
}

const words = (code: string) => code.charAt(0) + code.slice(1).toLowerCase();

/** Staff line: "Birthday · 2026-12-20 · for Ana · Chocolate cake" ('' when none). */
export function celebrationLine(c: GuestCelebration | null | undefined): string {
  if (!c || c.type === 'NONE') return '';
  return [words(c.type), c.date ?? '', c.honoree ? `for ${c.honoree}` : '', c.note].filter(Boolean).join(' · ');
}

/** Staff line: "2 pets: Dog Luna (12 lb), Cat Mia (6 lb) · Shy" ('' when not answered). */
export function petsLine(p: GuestPets | null | undefined): string {
  if (!p) return '';
  if (!p.travelling) return 'No pets';
  const list = p.pets.map((pet) => `${words(pet.species)} ${pet.name} (${pet.weightLbs} lb)`.replace('  ', ' ')).join(', ');
  return [`${p.pets.length} pet${p.pets.length === 1 ? '' : 's'}: ${list}`, p.note].filter(Boolean).join(' · ');
}
