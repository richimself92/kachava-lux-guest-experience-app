import { ProvisionedService } from './branding.types';
import { bespokeChoice, bookingForm, included, inclusion, onRequest, service } from './service-builders';

const experience = (durationMinutes: number | null = null) => ({
  kind: 'EXPERIENCE', section: 'EXPERIENCES', usageType: 'BOOKING', guestForm: bookingForm,
  availability: { offeredWhen: 'DURING_STAY', minLeadHours: 24, durationMinutes },
  experience: { itinerary: [] as never[], languages: ['en', 'es'] as string[], minAge: null },
}) as const;

const tour = (key: string, order: number, name: [string, string], short: [string, string], aliases: string[] = []) =>
  service({ key, aliases, order, name, short }, { ...experience(), pricing: onRequest() });

export const EXPERIENCE_SERVICES: ProvisionedService[] = [
  service({ key: 'yacht', aliases: ['Kachava Caribe — Private Yacht Experience'], order: 10,
    name: ['Kachava Caribe Private Yacht', 'Yate privado Kachava Caribe'],
    short: ['Four hours aboard a Galeon 470 Sky', 'Cuatro horas a bordo de un Galeon 470 Sky'] },
  { ...experience(240), pricing: onRequest(), packageInclusions: [inclusion('DIRECT_VPO', 1)],
    // One yacht for every villa: a trip blocks its time (and overlapping starts) for other villas.
    availability: { ...experience(240).availability, maxBookingsPerSlot: 1 } }),
  service({ key: 'beach-club', order: 20,
    name: ['Kachava Lux Beach Club by Panamera', 'Kachava Lux Beach Club by Panamera'],
    short: ['Unlimited access during your stay', 'Acceso ilimitado durante tu estancia'] },
  { ...experience(), pricing: included() }),
  service({ key: 'golf', aliases: ['Golf at PGA Riviera Maya'], order: 30,
    name: ['PGA Riviera Maya Golf', 'Golf PGA Riviera Maya'],
    short: ['A Robert Trent Jones II course', 'Un campo diseñado por Robert Trent Jones II'] },
  { ...experience(), pricing: onRequest(), packageInclusions: [bespokeChoice('GOLF', 2)] }),
  tour('private-cenote', 40, ['Private Cenote', 'Cenote privado'], ['A swim in a secluded cenote', 'Un nado en un cenote apartado']),
  tour('maya-ruins', 50, ['Maya Ruins with a Certified Guide', 'Ruinas mayas con guía certificado'], ['History told by a certified guide', 'La historia contada por un guía certificado']),
  tour('sian-kaan-kayak', 60, ['Sian Ka’an Kayak', 'Kayak en Sian Ka’an'], ['Paddle the biosphere reserve', 'Rema en la reserva de la biosfera']),
  tour('temazcal', 70, ['Temazcal', 'Temazcal'], ['A traditional sweat-lodge ceremony', 'Una ceremonia tradicional de temazcal'], ['Temazcal ceremony']),
  tour('copal-cleansing', 80, ['Maya Copal Cleansing', 'Limpia maya con copal'], ['A purifying copal ritual', 'Un ritual de purificación con copal']),
  tour('cacao-ceremony', 90, ['Cacao Ceremony', 'Ceremonia de cacao'], ['A heart-opening cacao ritual', 'Un ritual de cacao para abrir el corazón']),
  tour('tulum-after-sunset', 100, ['Tulum After Sunset', 'Tulum después del atardecer'], ['Dinner and nightlife in Tulum', 'Cena y vida nocturna en Tulum']),
  service({ key: 'whale-shark', order: 110, forceDisabled: true,
    name: ['Whale Shark Encounter', 'Nado con tiburón ballena'], short: ['Seasonal; pending confirmation', 'De temporada; pendiente de confirmar'] },
  { ...experience(), pricing: onRequest() }),
];
