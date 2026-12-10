import { t, VillaSpec } from './branding.types';

/** Every villa: 3.5 bathrooms and 2,560 sq ft. */
const RESIDENCE = { bathrooms: 3.5, areaSqFt: 2560, maxChildrenUnder3: 2 } as const;
const READY = { operationalStatus: 'AVAILABLE', housekeepingStatus: 'CLEAN', maintenanceStatus: 'OK' } as const;

const THREE_BEDROOM = { ...RESIDENCE, ...READY, bedrooms: 3, maxAdults: 6, capacity: 8 } as const;

const KAAN = t(
  'Three-bedroom private villa with pool, jacuzzi and rooftop grill.',
  'Villa privada de tres recámaras con alberca, jacuzzi y asador en la azotea.',
);
const KUHUL = t(
  'Three-bedroom private villa with Santo Tomás marble floors and handcrafted carpentry and stone.',
  'Villa privada de tres recámaras con pisos de mármol Santo Tomás y carpintería y piedra artesanales.',
);
const NAAY = t(
  'Three-bedroom private villa with pool, jacuzzi and rooftop grill.',
  'Villa privada de tres recámaras con alberca, jacuzzi y asador en la azotea.',
);
const KAAN_VIP = t(
  'The only two-bedroom villa: an enhanced King master with a Roman-style bathroom and a Queen suite.',
  'La única villa de dos recámaras: suite principal King mejorada con baño estilo romano y una suite Queen.',
);

const series = (category: string, count: number, highlights: ReturnType<typeof t>): VillaSpec[] =>
  Array.from({ length: count }, (_, i) => ({ ...THREE_BEDROOM, name: `${category} ${i + 1}`, category, highlights }));

/**
 * The 8 authoritative villas: 2 Ka’an + the Ka’an VIP (Villa 101), 3 Kuhul and 2 Náay. Photos stay on the bundled villa facade (heroImage null) until staff
 * upload real ones; names only apply to villas the provisioner creates.
 */
export const BRANDING_VILLAS: VillaSpec[] = [
  ...series('Ka’an', 2, KAAN),
  {
    ...RESIDENCE, ...READY, name: 'Ka’an VIP', category: 'Ka’an VIP', bedrooms: 2, maxAdults: 4, capacity: 6,
    highlights: KAAN_VIP,
  },
  ...series('Kuhul', 3, KUHUL),
  ...series('Náay', 2, NAAY),
];

/**
 * Official guest Wi-Fi of each villa (from the in-villa cards), by villa name; exact case matters. Applied
 * to the existing villa with that name; open stays follow it (VillasService.update).
 */
export const BRANDING_VILLA_WIFI: Record<string, { ssid: string; password: string }> = Object.fromEntries(
  [101, 102, 103, 104, 105, 106, 107, 108].map((n) => [`Villa ${n}`, { ssid: `Villa_${n}`, password: `Kachavalux${n}` }]),
);
