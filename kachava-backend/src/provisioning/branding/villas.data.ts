import { OFFICIAL_VILLAS, villaCategoryPreset } from '../../domain/villas/villa-policy';
import { Villa } from '../../domain/models/resort-config.models';
import { VillaSpec } from './branding.types';

const READY = { operationalStatus: 'AVAILABLE', housekeepingStatus: 'CLEAN', maintenanceStatus: 'OK' } as const;

/**
 * The 8 official villas (Cloudbeds, 2026-12): Villa 101–102 K’uhul — Divine, 103–106 Náay — Dream and
 * 107–108 Ka’an — Heaven, each with its category preset. Photos stay on the bundled villa facade
 * (heroImage null) until staff upload real ones; the provisioner matches existing villas by name.
 */
export const BRANDING_VILLAS: VillaSpec[] = OFFICIAL_VILLAS.map((official) => {
  const preset = villaCategoryPreset(official.category)!;
  return {
    ...READY,
    name: official.name,
    category: preset.name,
    bedrooms: preset.bedrooms,
    bathrooms: preset.bathrooms,
    areaSqFt: preset.areaSqFt,
    maxAdults: preset.maxAdults,
    maxChildrenUnder3: preset.maxChildrenUnder3,
    capacity: preset.capacity,
    highlights: preset.highlights,
  };
});

export type VillaWifiTable = Record<string, NonNullable<Villa['wifi']>>;

const OFFICIAL_NAMES = new Set(OFFICIAL_VILLAS.map((v) => v.name));
const text = (value: unknown): value is string => typeof value === 'string' && value.trim().length > 0;

/**
 * The guest Wi-Fi of each villa, read from a local file that never enters git (passwords are not
 * kept in the source): `{ "Villa 101": { "ssid": "...", "password": "..." }, ... }`.
 */
export function parseVillaWifi(raw: unknown): VillaWifiTable {
  if (!raw || typeof raw !== 'object' || Array.isArray(raw)) throw new Error('The villa Wi-Fi file must be an object');
  const table: VillaWifiTable = {};
  for (const [name, wifi] of Object.entries(raw as Record<string, unknown>)) {
    const entry = (wifi ?? {}) as Record<string, unknown>;
    if (!OFFICIAL_NAMES.has(name)) throw new Error(`Unknown villa in the villa Wi-Fi file: ${name}`);
    if (!text(entry.ssid) || !text(entry.password)) throw new Error(`The villa Wi-Fi of ${name} needs an ssid and a password`);
    table[name] = { ssid: entry.ssid.trim(), password: entry.password };
  }
  return table;
}
