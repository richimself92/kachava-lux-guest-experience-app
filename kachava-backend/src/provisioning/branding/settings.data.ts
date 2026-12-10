import { UpdateSettingsDto } from '../../modules/settings/settings.dto';
import { t } from './branding.types';

const VILLA_INFORMATION = t(
  [
    'Every villa has a private pool, jacuzzi and a rooftop grill.',
    'Bose / Sonos sound, five 60" Smart TVs and a Nespresso coffee station.',
    'Washer and dryer in the villa and a boutique gym.',
  ].join('\n'),
  [
    'Cada villa cuenta con alberca privada, jacuzzi y asador en la azotea.',
    'Sonido Bose / Sonos, cinco Smart TV de 60" y estación de café Nespresso.',
    'Lavadora y secadora en la villa y gimnasio boutique.',
  ].join('\n'),
);

const HOUSE_RULES = t(
  [
    'Quiet hours: 11:00 PM – 7:00 AM.',
    'Up to 6 adults + 2 children under 3 per villa (4 adults + 2 children in Ka’an VIP).',
    'Up to 2 pets, 20 lbs combined.',
    'No smoking inside the villas.',
    'Events and visitors on request, with the approval of your Resort Host.',
    'Security deposit: $300 USD per night (up to 4 nights).',
    'A 5% service fee applies.',
  ].join('\n'),
  [
    'Horas de silencio: 11:00 PM – 7:00 AM.',
    'Hasta 6 adultos + 2 menores de 3 años por villa (4 adultos + 2 menores en Ka’an VIP).',
    'Hasta 2 mascotas, 20 lb en total.',
    'No se permite fumar dentro de las villas.',
    'Eventos y visitas bajo solicitud, con la aprobación de tu Resort Host.',
    'Depósito de garantía: $300 USD por noche (hasta 4 noches).',
    'Se aplica un cargo por servicio del 5%.',
  ].join('\n'),
);

const RELEASE_WAIVER = t(
  [
    'I acknowledge that my stay at Kachava Lux includes the use of private pools, jacuzzis, rooftops, a gym and',
    'optional activities that carry inherent risks. I agree to follow the house rules and the instructions of the',
    'resort staff, to supervise the minors and pets in my party, and to use the facilities at my own risk. I',
    'release Kachava Lux, its owners and staff from liability for injury, loss or damage that is not caused by',
    'their negligence. I accept responsibility for damage caused by my party to the villa and its contents.',
  ].join(' '),
  [
    'Reconozco que mi estancia en Kachava Lux incluye el uso de albercas privadas, jacuzzis, azoteas, gimnasio y',
    'actividades opcionales que conllevan riesgos inherentes. Me comprometo a seguir las reglas de la casa y las',
    'indicaciones del personal, a supervisar a los menores y mascotas de mi grupo y a usar las instalaciones bajo mi',
    'propio riesgo. Libero a Kachava Lux, a sus propietarios y a su personal de responsabilidad por lesiones,',
    'pérdidas o daños que no sean causados por su negligencia. Acepto la responsabilidad por los daños que mi grupo',
    'cause a la villa y a su contenido.',
  ].join(' '),
);

const slide = (key: string, title: [string, string], subtitle: [string, string]) => ({
  id: key,
  title: t(...title),
  subtitle: t(...subtitle),
  /** Replaced by the target service's cover when it has one. */
  imageUrlOrPath: 'assets/brand/kachava-composition.png',
  /** A provisioning key; the provisioner swaps it for the service id. */
  targetServiceId: key,
});

/** A welcome slide: the provisioner swaps the key for the service id and its cover (or hides it). */
const welcomeSlide = (key: string, title: [string, string], caption: [string, string]) => ({
  id: key,
  title: t(...title),
  subtitle: t(...caption),
  imageUrlOrPath: '',
  targetServiceId: key,
});

/** First-visit story and the services beyond lodging (the guest app only renders this data). */
const WELCOME_MODAL = {
  enabled: true,
  eyebrow: t('MORE THAN A STAY', 'MÁS QUE UNA ESTANCIA'),
  headline: t('Welcome to Kachava Lux, {firstName}', 'Te damos la bienvenida a Kachava Lux, {firstName}'),
  story: t(
    'Your private villa in the Riviera Maya jungle is only the beginning. From the moment you land until your last sunset, our team curates every detail around you.',
    'Tu villa privada en la selva de la Riviera Maya es solo el comienzo. Desde que aterrizas hasta tu último atardecer, nuestro equipo cuida cada detalle a tu medida.',
  ),
  slides: [
    welcomeSlide('airport-luxury', ['Private Transportation', 'Transportación Privada'],
      ['A private chauffeur awaits you from landing to villa.', 'Un chofer privado te espera desde tu llegada.']),
    welcomeSlide('yacht', ['Kachava Caribe Private Yacht', 'Yate Privado Kachava Caribe'],
      ['Four hours on the Caribbean aboard our Galeon.', 'Cuatro horas en el Caribe a bordo del Galeon.']),
    welcomeSlide('golf', ['PGA Riviera Maya Golf', 'Golf en PGA Riviera Maya'],
      ['Tee off on a Robert Trent Jones II course.', 'Juega en un campo de Robert Trent Jones II.']),
    welcomeSlide('massage-relaxing', ['In-Villa Massage', 'Masaje en tu Villa'],
      ['Unwind with a signature massage without leaving your villa.', 'Un masaje de autor sin salir de tu villa.']),
    welcomeSlide('breakfast', ['Gourmet In-Villa Breakfast', 'Desayuno Gourmet en tu Villa'],
      ['Wake up to a chef-prepared breakfast in your villa.', 'Despierta con un desayuno de chef en tu villa.']),
    welcomeSlide('fire-and-gather', ['Fire & Gather Rooftop Grill', 'Fire & Gather: asador en la azotea'],
      ['A private rooftop grill dinner under the stars.', 'Una cena privada al asador bajo las estrellas.']),
  ],
};

/** Settings and guest Home content of the master branding (EN + ES). */
export const BRANDING_SETTINGS: UpdateSettingsDto = {
  checkInTime: '15:00',
  checkOutTime: '11:00',
  timeZone: 'America/Cancun',
  checkInDaysBeforeArrival: 2,
  autoCheckInRequiresCleanVilla: true,
  allowGuestIdUpload: true,
  requireReleaseWaiver: true,
  releaseWaiverText: RELEASE_WAIVER,
  airports: [
    { code: 'CUN', name: 'Cancún International Airport', departureBufferHours: 3 },
    { code: 'TQO', name: 'Tulum International Airport', departureBufferHours: 3 },
  ],
  stayPolicies: {
    quietHoursStart: '23:00',
    quietHoursEnd: '07:00',
    maxPets: 2,
    petsMaxCombinedLbs: 20,
    smokingAllowed: false,
    eventsOnRequest: true,
    securityDepositUsdPerNight: 300,
    securityDepositMaxNights: 4,
    serviceFeePercent: 5,
    vatPercent: 16,
    lodgingTaxPercent: 3,
    sanitationFeeUsdPerPerson: 4,
  },
  portalContent: {
    // Same greeting as the welcome modal headline; the guest app fills {firstName}.
    welcomeTitle: WELCOME_MODAL.headline,
    welcomeSubtitle: t('Expedite your Villa Check-In', 'Agiliza el check-in de tu Villa'),
    heroImageUrlOrPath: '',
    checkInInstructions: t(
      'Check-in is at 3:00 PM. Your Resort Host welcomes you personally in your villa: announce yourself at the gate and we will guide you in.',
      'El check-in es a las 3:00 PM. Tu Resort Host te da la bienvenida personalmente en tu villa: anúnciate en el acceso y te guiaremos.',
    ),
    villaInformation: VILLA_INFORMATION,
    houseRules: HOUSE_RULES,
    mapDirections: {
      address: t('Bosque Tulum, Tulum, Quintana Roo, Mexico', 'Bosque Tulum, Tulum, Quintana Roo, México'),
      coordinatesLabel: 'Bosque Tulum · 20° N / 87° W',
      mapUrl: 'https://www.google.com/maps/search/?api=1&query=Bosque+Tulum',
    },
    featuredSlides: [
      slide('yacht', ['Kachava Caribe Yacht', 'Yate Kachava Caribe'], ['Four hours on the Caribbean', 'Cuatro horas en el Caribe']),
      slide('fire-and-gather', ['Fire & Gather', 'Fire & Gather'], ['Rooftop grill under the stars', 'Asador en la azotea bajo las estrellas']),
      slide('massage-relaxing', ['Lux Spa In-Villa Massages', 'Masajes Lux Spa en tu villa'], ['Unwind without leaving your villa', 'Relájate sin salir de tu villa']),
      slide('beach-club', ['Panamera Beach Club', 'Panamera Beach Club'], ['Unlimited access during your stay', 'Acceso ilimitado durante tu estancia']),
      slide('golf', ['PGA Riviera Maya Golf', 'Golf PGA Riviera Maya'], ['A Robert Trent Jones II course', 'Un campo de Robert Trent Jones II']),
    ],
    contactAndSocials: {
      messagingPhone: '+1 (786) 398-6900',
      reservationsEmail: 'reservations@kachavalux.com',
      instagram: 'https://www.instagram.com/kachavalux_/',
      facebook: 'https://www.facebook.com/kachavalux/',
      // Not confirmed by the owner yet: staff set them in Settings → Guest portal.
      tiktok: '',
      youtube: '',
      spotify: '',
      footerFinePrint: t('', ''),
    },
    welcomeModal: WELCOME_MODAL,
  },
};
