import { PRESTOCKING_ITEMS, PRESTOCKING_QUESTIONS, PRESTOCKING_QUOTE_NOTE } from './prestocking-official.data';
import { AROMA_BOTTLES, AROMA_ITEMS, LUX_BAR_ITEMS, LUX_BAR_MIXERS, PILLOW_ITEMS } from './in-villa-items.data';
import { ProvisionedService } from './branding.types';
import { bookingForm, included, inclusion, item, onRequest, service } from './service-builders';

const AIRPORTS = { airportCodes: ['CUN', 'TQO'] as string[], priceBasis: 'PER_TRIP', flightDetailsRequired: true } as const;
const transport = { kind: 'TRANSPORT', section: 'TRANSPORTATION' } as const;
const preference = (order: number) => ({
  kind: 'PREFERENCE', section: 'IN_VILLA', usageType: 'PREFERENCE', pricing: included(), order,
  availability: { offeredWhen: 'BOTH' }, preference: { selection: 'SINGLE', changeDeadlineHours: 24 },
}) as const;
const room = (n: number, en: string, es: string) => ({
  id: `room_${n}`, label: { en: `${en} (Room ${n})`, es: `${es} (Habitación ${n})` },
  minVillaBedrooms: n > 1 ? n : null,
});

/** The bedroom each pillow goes to (client round 2026-12-21); options follow the villa's bedrooms. */
export const PILLOW_BEDROOM_QUESTION = {
  id: 'bedroom', type: 'CHOICE' as const, perGuest: false, required: true, showIf: null,
  label: { en: 'Bedroom', es: 'Habitación' },
  options: [
    room(1, 'Master Bedroom', 'Recámara principal'),
    room(2, 'Guest Bedroom', 'Recámara de huéspedes'),
    room(3, 'Guest Bedroom 2', 'Recámara de huéspedes 2'),
  ],
};

const inVillaRequest = {
  kind: 'EXPERIENCE', section: 'IN_VILLA', usageType: 'BOOKING', guestForm: bookingForm,
  availability: { offeredWhen: 'DURING_STAY' },
  experience: { itinerary: [] as never[], languages: ['en', 'es'] as string[], minAge: null },
} as const;

export const TRANSPORTATION_SERVICES: ProvisionedService[] = [
  service({
    key: 'airport-standard', aliases: ['Airport transfer'], order: 10,
    name: ['Standard Round-Trip Airport Transportation', 'Transporte redondo estándar al aeropuerto'],
    short: ['A private round trip to and from the airport', 'Un viaje redondo privado al aeropuerto'],
  }, { ...transport, usageType: 'TRIP', pricing: onRequest(), availability: { offeredWhen: 'BOTH', minLeadHours: 24 },
    // Included for no source since ADR-015 (Standard stays pay; VPO gets the luxury one).
    transport: AIRPORTS, packageInclusions: [] }),
  service({
    key: 'airport-luxury', order: 20,
    name: ['Luxury Round-Trip Airport Transportation', 'Transporte redondo de lujo al aeropuerto'],
    short: ['Included with the VPO package; an upgrade on other stays', 'Incluido en el paquete VPO; mejora con cargo en otras estancias'],
  }, { ...transport, usageType: 'TRIP', pricing: onRequest(), availability: { offeredWhen: 'BOTH', minLeadHours: 24 },
    // VPO includes one transfer: this or a private vehicle the team lists in the same choice group.
    transport: AIRPORTS, packageInclusions: [inclusion('DIRECT_VPO', 1, { choiceGroup: 'VPO_TRANSFER', choiceOption: 'LUXURY' })] }),
  service({
    key: 'local-transportation', aliases: ['Private local transport'], order: 30,
    name: ['Local Transportation & Rentals', 'Transporte local y rentas'],
    short: ['Drivers, cars, ATVs, mopeds and bicycles on request', 'Choferes, autos, cuatrimotos, motonetas y bicicletas bajo solicitud'],
    items: [
      item('LOCAL-DRIVER', ['Private local driver', 'Chofer local privado'], null, 1),
      item('RENTAL-CAR', ['Car rental', 'Renta de auto'], null, 2),
      item('RENTAL-ATV', ['ATV rental', 'Renta de cuatrimoto'], null, 3),
      item('RENTAL-MOPED', ['Moped rental', 'Renta de motoneta'], null, 4),
      item('RENTAL-BICYCLE', ['Bicycle rental', 'Renta de bicicleta'], null, 5),
    ],
  }, { ...transport, usageType: 'BOOKING', pricing: onRequest(), guestForm: bookingForm,
    availability: { offeredWhen: 'DURING_STAY' },
    transport: { airportCodes: [] as string[], priceBasis: null, flightDetailsRequired: false } }),
];

export const IN_VILLA_SERVICES: ProvisionedService[] = [
  service({ key: 'pillow-menu', aliases: ['Pillow menu'], order: 10,
    name: ['Pillow Menu', 'Menú de almohadas'], short: ['Choose your pillow before arrival', 'Elige tu almohada antes de llegar'],
    items: PILLOW_ITEMS },
  { ...preference(10), questions: [PILLOW_BEDROOM_QUESTION] }),
  service({ key: 'sleep-aromatherapy', aliases: ['Aromatherapy'], order: 20,
    name: ['Nightly Sleep Well Aromatherapy', 'Aromaterapia nocturna Sleep Well'],
    short: ['A calming scent at turndown every night', 'Un aroma relajante en el servicio de cortesía cada noche'],
    items: AROMA_ITEMS },
  { ...preference(20), operation: { internalInstructions: AROMA_BOTTLES } }),
  service({ key: 'housekeeping-schedule', order: 30,
    name: ['Housekeeping & Turndown Schedule', 'Horario de limpieza y servicio de cortesía'],
    short: ['Tell us when to refresh your villa', 'Dinos cuándo arreglar tu villa'] },
  preference(30)),
  service({ key: 'fur-baby-kit', order: 40,
    name: ['Fur Baby Welcome Kit', 'Kit de bienvenida para mascotas'],
    short: ['A bed, bowls and treats waiting for your pet', 'Cama, platos y premios esperando a tu mascota'] },
  { ...inVillaRequest, pricing: included(), availability: { offeredWhen: 'BEFORE_ARRIVAL' } }),
  service({ key: 'villa-prestocking', aliases: ['Villa stocking'], order: 50,
    name: ['Villa Pre-Stocking', 'Surtido previo de la villa'],
    short: ['Groceries and drinks waiting in your villa', 'Despensa y bebidas esperándote en tu villa'],
    items: PRESTOCKING_ITEMS },
  { kind: 'VILLA_STOCKING', section: 'IN_VILLA', usageType: 'ORDER',
    pricing: { mode: 'FIXED', amount: null, chargeToFolio: false, note: PRESTOCKING_QUOTE_NOTE },
    availability: { offeredWhen: 'BEFORE_ARRIVAL' },
    stocking: { maxPerItem: null, orderDeadlineHoursBeforeCheckIn: null, askSubstitutions: false },
    questions: PRESTOCKING_QUESTIONS }),
  service({ key: 'lux-bar', aliases: ['Lux bar'], order: 60,
    name: ['Lux Bar', 'Lux Bar'],
    short: ['By the bottle, with 6 mixers and ice', 'Por botella, con 6 mezcladores y hielo'],
    description: ['Premium bottles delivered to your villa. Every order includes 6 mixers or soft drinks of your choice and ice.',
      'Botellas premium entregadas en tu villa. Cada pedido incluye 6 mezcladores o refrescos a elegir y hielo.'],
    items: [...LUX_BAR_ITEMS, ...LUX_BAR_MIXERS] },
  { kind: 'BAR', section: 'IN_VILLA', usageType: 'ORDER', pricing: onRequest(),
    availability: { offeredWhen: 'DURING_STAY' }, bar: { ageConfirmationRequired: true, mixersPerBottle: 6 } }),
  service({ key: 'laundry', order: 70,
    name: ['Laundry Service', 'Servicio de lavandería'], short: ['Pick-up and return to your villa', 'Recogida y entrega en tu villa'] },
  { ...inVillaRequest, pricing: onRequest() }),
  service({ key: 'babysitter', order: 80,
    name: ['Babysitter', 'Niñera'], short: ['Trusted childcare in your villa', 'Cuidado infantil de confianza en tu villa'] },
  { ...inVillaRequest, pricing: onRequest() }),
  service({ key: 'fur-baby-sitter', order: 90,
    name: ['Fur Baby Sitter', 'Cuidador de mascotas'], short: ['Care and walks for your pet', 'Cuidado y paseos para tu mascota'] },
  { ...inVillaRequest, pricing: onRequest() }),
];
