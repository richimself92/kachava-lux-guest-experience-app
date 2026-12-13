import { CatalogService } from '../domain/catalog/catalog.models';
import { Villa } from '../domain/models/resort-config.models';
import { ProvisionedService, VillaSpec } from './branding/branding.types';

/** Comparable text: no accents, straight apostrophes, single spaces, lower case. */
export function normalizeName(value: string): string {
  return value
    .normalize('NFKD')
    .replace(/[̀-ͯ]/g, '')
    .replace(/[’‘`]/g, "'")
    .replace(/\s+/g, ' ')
    .trim()
    .toLowerCase();
}

const nameKey = (name: string) => normalizeName(name).replace(/[^a-z0-9]/g, '');

/** Fields the provisioner owns; names, Wi-Fi, statuses and the Cloudbeds room stay as staff set them. */
export const VILLA_POLICY_FIELDS = [
  'category', 'bedrooms', 'bathrooms', 'areaSqFt', 'maxAdults', 'maxChildrenUnder3', 'capacity', 'highlights',
] as const satisfies ReadonlyArray<keyof Villa & keyof VillaSpec>;

export interface VillaPlan {
  creates: VillaSpec[];
  updates: Array<{ villa: Villa; spec: VillaSpec; fields: string[] }>;
  unchanged: Villa[];
  /** Existing villas that are none of the official villas (unknown name); left untouched. */
  conflicts: Villa[];
  /** Slots with no villa yet. */
  missing: VillaSpec[];
}

/** JSON with object keys sorted: Firestore returns map keys (`en` / `es`) in any order. */
function stable(value: unknown): string {
  if (value === null || typeof value !== 'object' || Array.isArray(value)) return JSON.stringify(value ?? null);
  const entries = Object.entries(value as Record<string, unknown>).sort(([a], [b]) => a.localeCompare(b));
  return `{${entries.map(([k, v]) => `${JSON.stringify(k)}:${stable(v)}`).join(',')}}`;
}

function changedFields(villa: Villa, spec: VillaSpec): string[] {
  return VILLA_POLICY_FIELDS.filter((field) => stable(villa[field]) !== stable(spec[field]));
}

const byName = (a: Villa, b: Villa) => a.name.localeCompare(b.name, undefined, { numeric: true });

/**
 * Matches the official villas to the existing ones by name (`Villa 101`, any spacing or case) and
 * brings their category and policy to the official values; older stays keep their own copies.
 * Missing villas are created only when no existing villa is left over: a left-over villa may be the
 * missing one under another name, so staff decide first (nothing is guessed).
 */
export function planVillas(existing: Villa[], specs: VillaSpec[]): VillaPlan {
  const plan: VillaPlan = { creates: [], updates: [], unchanged: [], conflicts: [], missing: [] };
  const pool = [...existing].sort(byName);
  for (const spec of specs) {
    const index = pool.findIndex((villa) => nameKey(villa.name) === nameKey(spec.name));
    if (index < 0) {
      plan.missing.push(spec);
      continue;
    }
    const [villa] = pool.splice(index, 1);
    const fields = changedFields(villa, spec);
    if (fields.length > 0) plan.updates.push({ villa, spec, fields });
    else plan.unchanged.push(villa);
  }
  plan.conflicts = pool;
  plan.creates = plan.conflicts.length === 0 ? [...plan.missing] : [];
  return plan;
}

export interface VillaWifiUpdate {
  villa: Villa;
  wifi: Villa['wifi'];
}

/** Villas named in [table] (any spacing or case) whose Wi-Fi differs from the official one. */
export function planVillaWifi(existing: Villa[], table: Record<string, Villa['wifi']>): VillaWifiUpdate[] {
  const official = new Map(Object.entries(table).map(([name, wifi]) => [normalizeName(name), wifi]));
  return existing.flatMap((villa) => {
    const wifi = official.get(normalizeName(villa.name));
    const same = wifi && villa.wifi?.ssid === wifi.ssid && villa.wifi?.password === wifi.password;
    return wifi && !same ? [{ villa, wifi: { ...wifi } }] : [];
  });
}

/** The existing service with the canonical English name or one of its aliases. */
export function matchService(existing: CatalogService[], entry: ProvisionedService): CatalogService | null {
  const names = new Set([entry.service.name.en, ...entry.aliases].map(normalizeName));
  return existing.find((s) => names.has(normalizeName(s.name.en))) ?? null;
}

export interface ProvisionArgs {
  /** Writes only with `--apply`; the default is a dry run. */
  apply: boolean;
  project: string;
  allowProduction: boolean;
  prestockingFile: string | null;
  /** Photo bank folder; null = the default bank when present, false = no photos (`--no-photos`). */
  photosDir: string | null | false;
  /** Local villa Wi-Fi file (never in git); null = the default `.local-data/villa-wifi.json` when present. */
  wifiFile: string | null;
}

const USAGE =
  'Use --project <id> [--dry-run | --apply] [--prestocking <json>] [--photos <dir> | --no-photos] [--wifi <json>] '
  + '[--allow-production].';

/** Unknown arguments fail, so a typo can never run a real write. */
export function parseProvisionArgs(argv: string[]): ProvisionArgs {
  const args: ProvisionArgs = {
    apply: false, project: '', allowProduction: false, prestockingFile: null, photosDir: null, wifiFile: null,
  };
  let dryRun = false;
  for (let i = 0; i < argv.length; i += 1) {
    const arg = argv[i];
    const value = argv[i + 1] && !argv[i + 1].startsWith('--') ? argv[i + 1] : null;
    if (arg === '--dry-run') dryRun = true;
    else if (arg === '--apply') args.apply = true;
    else if (arg === '--allow-production') args.allowProduction = true;
    else if (arg === '--project' && value) (args.project = value), (i += 1);
    else if (arg === '--prestocking' && value) (args.prestockingFile = value), (i += 1);
    else if (arg === '--photos' && value) (args.photosDir = value), (i += 1);
    else if (arg === '--no-photos') args.photosDir = false;
    else if (arg === '--wifi' && value) (args.wifiFile = value), (i += 1);
    else throw new Error(`Invalid argument ${arg}. ${USAGE}`);
  }
  if (dryRun && args.apply) throw new Error(`Use either --dry-run or --apply. ${USAGE}`);
  if (!args.project) throw new Error(`--project <id> is required (refusing to guess the target project). ${USAGE}`);
  return args;
}
