import { BREAKFAST_MENU } from './breakfast-menu.data';
import { ProvisionedService } from './branding.types';
import { bespokeChoice, bookingForm, byItem, included, inclusion, item, onRequest, service } from './service-builders';

const dining = (kind: 'BREAKFAST' | 'SPECIAL_MENU') => ({
  kind, section: 'DINING', usageType: 'BOOKING', guestForm: { ...bookingForm, dietary: true },
  availability: { offeredWhen: 'DURING_STAY', minLeadHours: 24 }, dining: { pairingAvailable: false },
}) as const;

export const DINING_SERVICES: ProvisionedService[] = [
  service({ key: 'breakfast', aliases: ['In-villa breakfast'], order: 10,
    name: ['Gourmet Chef In-Villa Breakfast', 'Desayuno gourmet del chef en tu villa'],
    short: ['Every morning in your villa', 'Cada mañana en tu villa'], items: BREAKFAST_MENU },
  // Daily breakfast is included for OTA, marketing-agency and VPO stays; direct Standard stays pay (ADR-015).
  { ...dining('BREAKFAST'), pricing: onRequest(),
    packageInclusions: (['OTA', 'MARKETING_AGENCY', 'DIRECT_VPO'] as const).map((s) => inclusion(s, 1, { perNight: true })) }),
  service({ key: 'fire-and-gather', aliases: ['Fire & Gather — Private Rooftop Grill'], order: 20,
    name: ['Fire & Gather Rooftop Grill', 'Fire & Gather: asador en la azotea'],
    short: ['A private grill dinner on your rooftop', 'Una cena privada al asador en tu azotea'] },
  // An EXPERIENCE (the kind of a service cannot change once created) listed under Dining.
  { kind: 'EXPERIENCE', section: 'DINING', usageType: 'BOOKING', guestForm: { ...bookingForm, dietary: true },
    availability: { offeredWhen: 'DURING_STAY', minLeadHours: 24 },
    experience: { itinerary: [] as never[], languages: ['en', 'es'] as string[], minAge: null },
    pricing: onRequest(), packageInclusions: [inclusion('DIRECT_VPO', 1)] }),
  service({ key: 'private-chef-dinner', aliases: ['Private chef dinner'], order: 30,
    name: ['Private-Chef Dinner', 'Cena con chef privado'], short: ['A tasting dinner in your villa', 'Una cena de degustación en tu villa'] },
  { ...dining('SPECIAL_MENU'), pricing: onRequest() }),
  service({ key: 'light-lunch', order: 40,
    name: ['Light In-Villa Lunch', 'Comida ligera en tu villa'], short: ['Fresh, light plates by the pool', 'Platos frescos y ligeros junto a la alberca'] },
  { ...dining('SPECIAL_MENU'), pricing: onRequest() }),
  service({ key: 'private-bartender', order: 50,
    name: ['Private Bartender', 'Bartender privado'], short: ['Signature cocktails mixed in your villa', 'Cócteles de autor preparados en tu villa'] },
  { kind: 'BAR', section: 'DINING', usageType: 'BOOKING', pricing: onRequest(), guestForm: bookingForm,
    availability: { offeredWhen: 'DURING_STAY', minLeadHours: 24 }, bar: { ageConfirmationRequired: true } }),
];

const MXN_NOTE: [string, string] = ['Prices in USD (1 USD = 18 MXN).', 'Precios en USD (1 USD = 18 MXN).'];
const wellness = {
  kind: 'WELLNESS', section: 'WELLNESS', usageType: 'BOOKING', guestForm: { ...bookingForm, health: true },
  availability: { offeredWhen: 'DURING_STAY', minLeadHours: 24 },
  wellness: { location: 'VILLA', healthQuestions: [] as never[] },
} as const;

const MASSAGES: Array<[string, string, string, string]> = [
  ['deep-tissue', 'Deep Tissue', 'Deep Tissue', 'Firm pressure for deep muscle tension|Presión firme para la tensión muscular profunda'],
  ['holistic', 'Holistic', 'Holístico', 'Body and mind in balance|Cuerpo y mente en equilibrio'],
  ['relaxing', 'Relaxing', 'Relajante', 'Gentle strokes to unwind|Movimientos suaves para relajarte'],
  ['thai', 'Thai', 'Tailandés', 'Assisted stretches and pressure points|Estiramientos asistidos y puntos de presión'],
  ['maya', 'Maya', 'Maya', 'An ancestral Maya ritual|Un ritual maya ancestral'],
  ['lymphatic', 'Lymphatic', 'Linfático', 'Light drainage to restore and detox|Drenaje suave para restaurar y desintoxicar'],
];

const massage = ([key, en, es, short]: (typeof MASSAGES)[number], i: number): ProvisionedService => {
  const sku = `MASSAGE-${key.toUpperCase()}`;
  const [shortEn, shortEs] = short.split('|');
  return service({
    key: `massage-${key}`, aliases: [en], order: 10 + i, name: [en, es], short: [shortEn, shortEs],
    items: [item(`${sku}-60`, ['60 min', '60 min'], 145, 1), item(`${sku}-90`, ['90 min', '90 min'], 195, 2)],
    inclusionItemSku: `${sku}-60`,
  }, { ...wellness, pricing: byItem(MXN_NOTE), packageInclusions: [bespokeChoice('MASSAGE', 2)] });
};

const spa = (key: string, order: number, name: [string, string], short: [string, string], aliases: string[] = []) =>
  service({ key, aliases, order, name, short }, { ...wellness, pricing: onRequest(MXN_NOTE) });

export const WELLNESS_SERVICES: ProvisionedService[] = [
  ...MASSAGES.map(massage),
  spa('extended-spa', 30, ['Extended Spa Rituals', 'Rituales de spa extendidos'], ['Facials, scrubs and wraps', 'Faciales, exfoliaciones y envolturas']),
  spa('sound-healing', 40, ['Sound Healing', 'Sanación con sonido'], ['Crystal bowls and gongs in your villa', 'Cuencos de cuarzo y gongs en tu villa']),
  spa('yoga', 50, ['Private Yoga', 'Yoga privado'], ['A private class at sunrise or sunset', 'Una clase privada al amanecer o al atardecer'], ['Sunrise yoga']),
  spa('beauty', 60, ['Beauty Services', 'Servicios de belleza'], ['Hair, nails and makeup in your villa', 'Cabello, uñas y maquillaje en tu villa']),
  ...gymServices(),
];

/** The boutique gym (included with every stay) and the request to have it opened. */
function gymServices(): ProvisionedService[] {
  const gym = { kind: 'WELLNESS', section: 'WELLNESS', usageType: 'BOOKING', wellness: { location: null, healthQuestions: [] as never[] } } as const;
  const includedNote: [string, string] = ['Included with every stay', 'Incluido en todas las estancias'];
  return [
    service({ key: 'boutique-gym', order: 70,
      name: ['Boutique Gym', 'Gimnasio boutique'], short: includedNote,
      description: ['Cardio and strength equipment facing the jungle. Ask your Resort Host to open it for you.',
        'Equipo de cardio y fuerza frente a la selva. Pide a tu Resort Host que lo abra para ti.'] },
    { ...gym, pricing: included(includedNote), availability: { offeredWhen: 'DURING_STAY' } }),
    service({ key: 'gym-opening', order: 80,
      name: ['Gym Opening Request', 'Solicitar apertura del gimnasio'],
      short: ['Tell your Resort Host when to open the gym', 'Dile a tu Resort Host cuándo abrir el gimnasio'] },
    { ...gym, pricing: included(includedNote), guestForm: { date: true, time: true, guests: true, notes: true },
      availability: { offeredWhen: 'DURING_STAY', minLeadHours: 1 },
      operation: { responsibleDepartment: 'CONCIERGE', requiresConfirmation: true,
        internalInstructions: 'Resort Host: open the gym for the guest at the requested time.' } }),
  ];
}
