import { LocalizedText } from '../../domain/catalog/catalog.models';
import { t } from './branding.types';

/** A photo of the bank (`Kachava_lux_photo_bank_organized/`), by its path there, with alt text. */
export interface PhotoSpec {
  file: string;
  alt: LocalizedText;
}

export interface PhotoSet {
  cover: PhotoSpec;
  gallery: PhotoSpec[];
}

const photo = (file: string, en: string, es: string): PhotoSpec => ({ file, alt: t(en, es) });
const set = (cover: PhotoSpec, ...gallery: PhotoSpec[]): PhotoSet => ({ cover, gallery });

/** Bank folder of Villa 101's photos (folder name on disk). */
const VILLA_101 = 'villas/kaan-vip-101';
const GENERAL = 'villas/general';
const YACHT = 'services/yacht';
const ROOF = 'services/fire-and-gather';
const DINNER = 'services/private-chef-dinner';
const FOOD = 'services/food';
const GYM = 'amenities/gym';
const RUINS = 'services/maya-ruins';
const GOLF = 'services/PGA_RIVIERAMAYA';
const MASSAGE = 'services/invilla_massage';
const AROMA = 'services/aromatherapy';

/**
 * The curated covers and galleries, by service provisioning key. Only services with photos of
 * their own are listed; the rest keep waiting for a cover (no stand-in photos).
 */
export const SERVICE_PHOTOS: Record<string, PhotoSet> = {
  yacht: set(
    photo(`${YACHT}/KG_BOAT4.jpg`, 'The Kachava Caribe yacht leaving the marina on turquoise water', 'El yate Kachava Caribe saliendo de la marina sobre agua turquesa'),
    photo(`${YACHT}/KG_BOAT47.jpg`, 'Family lunch on the yacht deck', 'Comida en familia en la cubierta del yate'),
    photo(`${YACHT}/KG_BOAT72.jpg`, 'Family cheering on the bow before a swim', 'Familia celebrando en la proa antes de nadar'),
    photo(`${YACHT}/KG_BOAT81.jpg`, 'Snorkelling beside the anchored yacht', 'Snorkel junto al yate anclado'),
    photo(`${YACHT}/KG_BOAT103.jpg`, 'Couple toasting at sunset with roses on board', 'Pareja brindando al atardecer con rosas a bordo'),
    photo(`${YACHT}/KG_BOAT39.jpg`, 'The yacht cruising at sunset', 'El yate navegando al atardecer'),
    photo(`${YACHT}/KG_BOAT42.jpg`, 'The crew welcoming guests at the dock', 'La tripulación recibiendo a los huéspedes en el muelle'),
    photo(`${YACHT}/KG_BOAT25.jpg`, 'Aerial view of the yacht at sea', 'Vista aérea del yate en el mar'),
  ),
  'fire-and-gather': set(
    photo(`${ROOF}/KG_ROOF30.jpg`, 'Family dinner on the rooftop under the umbrella', 'Cena en familia en la azotea bajo la sombrilla'),
    photo(`${ROOF}/KG_ROOF25.jpg`, 'Steaks, chicken and vegetables on the rooftop grill', 'Cortes, pollo y verduras en el asador de la azotea'),
    photo(`${ROOF}/KG_ROOF46.jpg`, 'Grilled meats served on a wooden board', 'Carnes asadas servidas en tabla de madera'),
    photo(`${ROOF}/KG_ROOF2.jpg`, 'The chef preparing the grill on the rooftop', 'El chef preparando el asador en la azotea'),
    photo(`${ROOF}/KG_ROOF51.jpg`, 'The chef serving the family at the table', 'El chef atendiendo a la familia en la mesa'),
    photo(`${ROOF}/KG_ROOF54.jpg`, 'Sharing the grill dinner at the table', 'Compartiendo la cena al asador en la mesa'),
    photo(`${ROOF}/KG_ROOF61.jpg`, 'Kids jumping into the rooftop plunge pool', 'Niños saltando a la alberca de la azotea'),
  ),
  'private-chef-dinner': set(
    photo(`${DINNER}/KG_ROMANTICDINNER10.jpg`, 'A couple toasting with champagne at a candlelit dinner in the villa', 'Una pareja brindando con champaña en una cena a la luz de las velas en la villa'),
    photo(`${DINNER}/KG_ROMANTICDINNER2.jpg`, 'Candlelit table with rose petals and a chocolate cake', 'Mesa a la luz de las velas con pétalos de rosa y pastel de chocolate'),
    photo(`${DINNER}/KG_ROMANTICDINNER1.jpg`, 'Roses and champagne on ice', 'Rosas y champaña en hielo'),
    photo(`${DINNER}/KG_ROMANTICDINNER14.jpg`, 'Chocolate cake with berries', 'Pastel de chocolate con frutos rojos'),
    photo(`${DINNER}/KG_ROMANTICDINNER23.jpg`, 'Champagne being poured by candlelight', 'Servir champaña a la luz de las velas'),
    photo(`${DINNER}/KG_ROMANTICDINNER4.jpg`, 'A couple at the candlelit dinner table in the villa', 'Pareja en la mesa a la luz de las velas en la villa'),
    photo(`${DINNER}/KG_ROMANTICDINNER9.jpg`, 'A romantic dinner in the villa', 'Una cena romántica en la villa'),
  ),
  breakfast: set(
    photo(`${FOOD}/22092026-A7403985.jpg`, 'Breakfast spread on the villa dining table', 'Desayuno servido en la mesa del comedor de la villa'),
    photo(`${FOOD}/22092026-A7403886.jpg`, 'Eggs Benedict with fresh greens', 'Huevos Benedictinos con hojas frescas'),
    photo(`${FOOD}/22092026-A7403903.jpg`, 'Chilaquiles with fried eggs', 'Chilaquiles con huevos estrellados'),
    photo(`${FOOD}/22092026-A7403927.jpg`, 'Fresh pastries and muffins', 'Pan dulce y muffins recién hechos'),
    photo(`${FOOD}/22092026-A7403936.jpg`, 'Tropical fruit bowl', 'Tazón de fruta tropical'),
    photo(`${FOOD}/22092026-A7403951.jpg`, 'Cochinita Benedict eggs', 'Huevos Benedictinos con cochinita'),
    photo(`${FOOD}/22092026-A7403981.jpg`, 'Breakfast table set in the villa living area', 'Mesa de desayuno montada en la sala de la villa'),
  ),
  'airport-luxury': set(
    photo(`${GENERAL}/KG_VILLA5.jpg`, 'A family arriving at the villa in a luxury SUV', 'Una familia llegando a la villa en una camioneta de lujo'),
    photo(`${GENERAL}/KG_VILLA2.jpg`, 'The Resort Host greeting guests at the SUV', 'El Resort Host recibiendo a los huéspedes en la camioneta'),
    photo(`${GENERAL}/KG_VILLA3.jpg`, 'Guests walking to the villa entrance', 'Huéspedes caminando a la entrada de la villa'),
  ),
  'fur-baby-kit': set(
    photo(`${GENERAL}/KG_VILLA19.jpg`, 'Two dogs on their welcome bed with bowls and a welcome card', 'Dos perritos en su cama de bienvenida con platos y tarjeta'),
    photo(`${GENERAL}/KG_VILLA13.jpg`, 'The pet welcome bed and bowls', 'La cama y los platos de bienvenida para mascotas'),
    photo(`${GENERAL}/KG_VILLA22.jpg`, 'Kids feeding the dogs in the villa', 'Niños dando de comer a los perritos en la villa'),
  ),
  'lux-bar': set(
    photo(`${VILLA_101}/KG_101_44.jpg`, 'The villa bar with bottles and glassware', 'El bar de la villa con botellas y cristalería'),
    photo(`${VILLA_101}/KG_101_22.jpg`, 'Champagne rack in the villa', 'Cava de champaña en la villa'),
    photo(`${VILLA_101}/KG_101_26.jpg`, 'Cocktail tools on a wooden tray', 'Utensilios de coctelería en charola de madera'),
  ),
  'sleep-aromatherapy': set(
    photo(`${VILLA_101}/KG_101_29.jpg`, 'Reed diffuser and bath amenities', 'Difusor de varitas y amenidades de baño'),
  ),
  'villa-prestocking': set(
    photo(`${VILLA_101}/KG_101_56.jpg`, 'The Kachava Lux villa kitchen with its white island and wine cellar', 'La cocina de la villa Kachava Lux con su isla blanca y cava'),
  ),
  'pillow-menu': set(
    photo(`${VILLA_101}/KG_101_11.jpg`, 'King bed dressed with pillows by the terrace', 'Cama King con almohadas junto a la terraza'),
    photo(`${VILLA_101}/KG_101_18.jpg`, 'Bedroom with soft linens and pillows', 'Recámara con blancos suaves y almohadas'),
  ),
  'housekeeping-schedule': set(
    photo(`${VILLA_101}/KG_101_46.jpg`, 'A freshly made bedroom facing the jungle', 'Recámara recién arreglada frente a la selva'),
    photo(`${VILLA_101}/KG_101_15.jpg`, 'Bathroom with fresh towels and robes', 'Baño con toallas y batas limpias'),
    photo(`${VILLA_101}/KG_101_51.jpg`, 'Bedroom ready for the evening', 'Recámara lista para la noche'),
  ),
  'boutique-gym': set(
    photo(`${GYM}/KG_GYM10.jpg`, 'The boutique gym with floor-to-ceiling windows onto the jungle', 'El gimnasio boutique con ventanales hacia la selva'),
    photo(`${GYM}/KG_GYM17.jpg`, 'Guests training on the treadmill and elliptical', 'Huéspedes entrenando en la caminadora y la elíptica'),
    photo(`${GYM}/KG_GYM5.jpg`, 'Dumbbell training by the jungle windows', 'Entrenamiento con mancuernas junto a los ventanales'),
    photo(`${GYM}/KG_GYM8.jpg`, 'Strength machine in the boutique gym', 'Máquina de fuerza en el gimnasio boutique'),
    photo(`${GYM}/KG_GYM19.jpg`, 'A guest smiling during her workout', 'Una huésped sonriendo durante su entrenamiento'),
  ),
  'gym-opening': set(
    photo(`${GYM}/KG_GYM1.jpg`, 'A couple working out on the cardio machines', 'Una pareja entrenando en las máquinas de cardio'),
    photo(`${GYM}/KG_GYM12.jpg`, 'Cardio session facing the jungle', 'Sesión de cardio frente a la selva'),
    photo(`${GYM}/KG_GYM2.jpg`, 'The gym ready for your workout', 'El gimnasio listo para tu entrenamiento'),
  ),
  'beach-club': set(
    photo(`${YACHT}/KG_BOAT94.jpg`, 'A family walking on the beach under the palms at sunset', 'Una familia caminando en la playa bajo las palmeras al atardecer'),
    photo(`${YACHT}/KG_BOAT89.jpg`, 'A family strolling along the shore', 'Una familia paseando por la orilla'),
    photo(`${YACHT}/KG_BOAT93.jpg`, 'Kids splashing at the water’s edge', 'Niños chapoteando en la orilla'),
    photo(`${YACHT}/KG_BOAT97.jpg`, 'A couple embracing under the palms at sunset', 'Una pareja abrazada bajo las palmeras al atardecer'),
    photo(`${YACHT}/KG_BOAT64.jpg`, 'Kids running into the calm sea', 'Niños corriendo hacia el mar en calma'),
    photo(`${YACHT}/KG_BOAT65.jpg`, 'A couple silhouetted on the beach at sunset', 'Silueta de una pareja en la playa al atardecer'),
    photo(`${YACHT}/KG_BOAT91.jpg`, 'A child walking toward the sea at golden hour', 'Un niño caminando hacia el mar en la hora dorada'),
    photo(`${YACHT}/KG_BOAT92.jpg`, 'Palm-framed beach at sunset', 'Playa enmarcada por palmeras al atardecer'),
    photo(`${YACHT}/KG_BOAT95.jpg`, 'A girl running across the sand', 'Una niña corriendo por la arena'),
  ),
  'maya-ruins': set(
    photo(`${RUINS}/tulum-ruins-1.jpg`, 'The Tulum ruins on the cliff above the Caribbean', 'Las ruinas de Tulum sobre el acantilado frente al Caribe'),
    photo(`${RUINS}/tulum-ruins-2.jpg`, 'A Maya temple among palms over the sea in Tulum', 'Un templo maya entre palmeras frente al mar en Tulum'),
    photo(`${RUINS}/tulum-ruins-3.jpg`, 'The Tulum temple on the rocky coast', 'El templo de Tulum sobre la costa rocosa'),
    photo(`${RUINS}/tulum-ruins-4.jpg`, 'The Tulum ruins at dusk over turquoise water', 'Las ruinas de Tulum al anochecer sobre agua turquesa'),
    photo(`${RUINS}/tulum-ruins-5.jpg`, 'El Castillo of Tulum seen through the palms', 'El Castillo de Tulum visto entre palmeras'),
  ),
  golf: set(
    photo(`${GOLF}/fcjups140205a-0307-bearbeitet_54921340516_o (1).jpg`, 'Aerial view of the PGA Riviera Maya course by the sea at sunset', 'Vista aérea del campo PGA Riviera Maya junto al mar al atardecer'),
    photo(`${GOLF}/PHOTO-2026-10-15-11-02-54 3.jpg`, 'A golfer driving off the tee among the palms', 'Un golfista sale del tee entre palmeras'),
    photo(`${GOLF}/PHOTO-2026-10-15-11-02-54 2.jpg`, 'Two golfers on the tee by the jungle', 'Dos golfistas en el tee junto a la selva'),
    photo(`${GOLF}/PHOTO-2026-10-15-11-01-12.jpg`, 'A golfer lining up a shot on the fairway', 'Una golfista prepara su tiro en el fairway'),
    photo(`${GOLF}/PHOTO-2026-10-15-11-02-54.jpg`, 'A golfer at address on a sunny morning', 'Un golfista listo para su tiro en una mañana soleada'),
  ),
  'massage-relaxing': set(
    photo(`${MASSAGE}/12102026-Captura 2026-10-12 163025_1.192.2.jpg`, 'An in-villa massage in the private garden', 'Un masaje en el jardín privado de la villa'),
    photo(`${MASSAGE}/12102026-Captura 2026-10-12 163025_1.81.1.jpg`, 'Massage table set on the villa terrace', 'Mesa de masaje montada en la terraza de la villa'),
    photo(`${MASSAGE}/12102026-Captura 2026-10-12 163025_1.196.1.jpg`, 'A relaxing facial massage', 'Un relajante masaje facial'),
  ),
  laundry: set(
    photo(`${VILLA_101}/KG_101_62.jpg`, 'Washer and dryer in the villa', 'Lavadora y secadora en la villa'),
  ),
};

/**
 * Menu item photos, by service provisioning key and item SKU (checked dish by dish against the food
 * session). Dishes without a photo of their own are left out: no stand-in photos.
 */
export const ITEM_PHOTOS: Record<string, Record<string, PhotoSpec>> = {
  'sleep-aromatherapy': {
    'AROMA-MOON-RITUAL': photo(`${AROMA}/golden-amber-spa-ritual.jpg`, 'Amber, rose, pink pepper and incense by candlelight', 'Ámbar, rosa, pimienta rosa e incienso a la luz de las velas'),
    'AROMA-SILENT-JUNGLE': photo(`${AROMA}/moonlit-spa-ritual-still-life.jpg`, 'Reed diffuser and botanical woods facing the jungle at dusk', 'Difusor de varitas y maderas botánicas frente a la selva al anochecer'),
    'AROMA-SOFT-DREAMS': photo(`${AROMA}/warm-spa-botanicals-by-the-bedside.jpg`, 'Lavender, eucalyptus, chamomile and sandalwood by the bed', 'Lavanda, eucalipto, manzanilla y sándalo junto a la cama'),
    'AROMA-STILL-WATERS': photo(`${AROMA}/luxury-villa-incense-still-life.jpg`, 'White florals and rose by the lit pool', 'Flores blancas y rosa junto a la alberca iluminada'),
    'AROMA-SACRED-NIGHT': photo(`${AROMA}/twilight-spa-ritual-still-life.jpg`, 'Dark stone, amber candlelight and incense at night', 'Piedra oscura, luz de vela ámbar e incienso de noche'),
  },
  breakfast: {
    'BREAKFAST-TROPICAL-GARDEN': photo(`${FOOD}/22092026-A7403868.jpg`, 'Tropical fruit plate with dragon fruit, kiwi and berries', 'Plato de fruta tropical con pitaya, kiwi y frutos rojos'),
    'BREAKFAST-BAKERY-BASKET': photo(`${FOOD}/22092026-A7403927.jpg`, 'Croissants and a chocolate muffin on a wooden stand', 'Croissants y muffin de chocolate en base de madera'),
    'BREAKFAST-VANILLA-CROISSANT': photo(`${FOOD}/22092026-A7403930.jpg`, 'Freshly baked filled croissants', 'Croissants rellenos recién horneados'),
    'BREAKFAST-CHILAQUILES-HUEVO': photo(`${FOOD}/22092026-A7403903.jpg`, 'Green chilaquiles with two fried eggs', 'Chilaquiles verdes con dos huevos estrellados'),
    'BREAKFAST-CHILAQUILES-POLLO': photo(`${FOOD}/22092026-A7403900.jpg`, 'Green chilaquiles with refried beans and crema', 'Chilaquiles verdes con frijoles refritos y crema'),
    'BREAKFAST-MOTULENOS': photo(`${FOOD}/22092026-A7403907.jpg`, 'Huevos motuleños in tomato sauce with sweet plantain', 'Huevos motuleños en salsa de jitomate con plátano macho'),
    'BREAKFAST-MAYA-OMELETTE': photo(`${FOOD}/22092026-A7403862.jpg`, 'Omelette with a fresh garden salad and edible flowers', 'Omelette con ensalada fresca y flores comestibles'),
    'BREAKFAST-EGGS-YOUR-WAY': photo(`${FOOD}/22092026-A7403886.jpg`, 'Poached eggs with fresh greens and chiles', 'Huevos pochados con hojas frescas y chiles'),
    'BREAKFAST-AVOCADO-TOAST': photo(`${FOOD}/22092026-A7403889.jpg`, 'Toast topped with an egg, avocado and microgreens', 'Pan tostado con huevo, aguacate y germinados'),
    'BREAKFAST-YUCATAN-BENEDICT': photo(`${FOOD}/22092026-A7403882.jpg`, 'Cochinita Benedict eggs with hollandaise', 'Huevos benedictinos con cochinita y salsa holandesa'),
    'BREAKFAST-FRENCH-TOAST': photo(`${FOOD}/22092026-A7403923.jpg`, 'French toast with banana, berries and chocolate', 'Pan francés con plátano, frutos rojos y chocolate'),
    'BREAKFAST-CACAO-WAFFLE': photo(`${FOOD}/22092026-A7403914.jpg`, 'Cacao waffles with berries and cocoa', 'Waffles de cacao con frutos rojos y cacao'),
  },
};

/**
 * Every villa shows the Kachava Lux villa facade (the 8 villas share the architecture) until staff
 * upload photos of their own.
 */
export const VILLA_PHOTO: PhotoSpec = photo(
  `${VILLA_101}/KG_101_70.jpg`,
  'Kachava Lux villa facade with a stone path through the jungle',
  'Fachada de villa Kachava Lux con sendero de piedra entre la selva',
);
