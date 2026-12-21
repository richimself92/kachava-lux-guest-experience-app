import { ItemSpec } from './branding.types';

/**
 * Official in-villa menus (owner, 2026-12-13): Pillow Menu, Nightly Sleep Well Aromatherapy and the Lux Bar.
 * Item categories are bilingual as "English | Español" (the guest app shows the part of its language).
 * `LEGACY_NAMES` lists older item names that become these items (matched before creating new ones).
 */
type T = [string, string];

const spec = (sku: string, order: number, name: T, description: T, priceUSD: number | null = null,
  category: string | null = null): ItemSpec => ({
  sku, order, priceUSD, category, pricingUnit: 'ITEM',
  name: { en: name[0], es: name[1] },
  description: { en: description[0], es: description[1] },
});

export const PILLOW_ITEMS: ItemSpec[] = [
  spec('PILLOW-SOFT-EMBRACE', 1, ['Soft Embrace', 'Soft Embrace'], [
    'Down alternative pillow. Light and delicately plush, with an enveloping softness for a beautifully restful night.',
    'Almohada alternativa a la pluma. Ligera y delicadamente mullida, con una suavidad envolvente para una noche de descanso profundo.',
  ]),
  spec('PILLOW-CONTOUR-MEMORY', 2, ['Kachava Contour Memory Foam Pillow', 'Almohada Kachava Contour de espuma viscoelástica'], [
    'Adaptive comfort that follows the natural contours of the head and neck, providing more structured support.',
    'Confort adaptable que sigue los contornos naturales de la cabeza y el cuello, con un soporte más estructurado.',
  ]),
];

/** The 5 official scents (owner, 2026-12-14); the provider bottle of each is in the service's staff notes. */
export const AROMA_ITEMS: ItemSpec[] = [
  spec('AROMA-MOON-RITUAL', 1, ['Moon Ritual', 'Moon Ritual'], [
    'Warm amber and pink pepper layered over rose, jasmine, cardamom, vanilla, and incense—an enveloping, sensual evening ritual.',
    'Ámbar cálido y pimienta rosa sobre notas de rosa, jazmín, cardamomo, vainilla e incienso; un ritual nocturno envolvente y sensual.',
  ]),
  spec('AROMA-SILENT-JUNGLE', 2, ['Silent Jungle', 'Silent Jungle'], [
    'Crisp misty forest foliage and subtle botanical woods inspired by the quiet Mayan jungle at dusk—fresh, grounding, and deeply restorative.',
    'Follaje fresco de bosque húmedo y maderas botánicas inspiradas en la quietud de la selva maya al anochecer; una esencia pura, serena y restauradora.',
  ]),
  spec('AROMA-SOFT-DREAMS', 3, ['Soft Dreams', 'Soft Dreams'], [
    'Gentle lavender, eucalyptus, and cool mint softened by chamomile, geranium, and warm sandalwood—crafted to quiet the mind for deep, restorative sleep.',
    'Suave lavanda, eucalipto y menta fresca suavizados con manzanilla, geranio y sándalo cálido; creada para calmar la mente y favorecer un descanso profundo.',
  ]),
  spec('AROMA-STILL-WATERS', 4, ['Still Waters', 'Still Waters'], [
    'Pure aquatic florals blending muguet, neroli, and ylang-ylang with fresh melon, rose, sandalwood, and soft musk for a serene, airy sanctuary.',
    'Esencia floral acuática con muguet, neroli e ylang-ylang, equilibrada con melón fresco, rosa, sándalo y almizcle suave para un ambiente puro y sereno.',
  ]),
  spec('AROMA-SACRED-NIGHT', 5, ['Sacred Night', 'Sacred Night'], [
    'Artisanal mezcal and rich oud wood balanced with bergamot, amber, jasmine, birch, leather, and moss—a bold, grounding signature for tranquil nights.',
    'Mezcal artesanal y madera de oud equilibrados con bergamota, ámbar, jazmín, abedul, cuero y musgo; una fragancia nocturna sofisticada y de gran carácter.',
  ]),
];

/** Housekeeping: the provider bottle behind each scent (staff-only). */
export const AROMA_BOTTLES =
  'Bottle to use: Moon Ritual = Red Bird · Silent Jungle = Mist Forest · Soft Dreams = Noctua · Still Waters = Waterfalls · Sacred Night = Titán.';

const BAR = {
  sparkling: 'Champagne & Sparkling | Champaña y espumosos',
  wine: 'Wine | Vinos',
  agave: 'Tequila & Mezcal | Tequila y mezcal',
  whisky: 'Whisky & Cognac | Whisky y coñac',
  spirits: 'Gin, Vodka & Rum | Ginebra, vodka y ron',
  mixers: 'Mixers | Mezcladores',
};
const bottle = (n: number, name: string, priceUSD: number, category: string, es = name): ItemSpec =>
  spec(`BAR-${String(n).padStart(2, '0')}`, n, [name, es], [
    'One bottle, served with 6 mixers of your choice and ice.',
    'Una botella, servida con 6 mezcladores a elegir y hielo.',
  ], priceUSD, category);

/** The 25 official bottles; prices are the "Markup 200% USD" column (extra charge per bottle). */
export const LUX_BAR_ITEMS: ItemSpec[] = [
  bottle(1, 'Moët Brut Impérial 750 ml', 260.01, BAR.sparkling),
  bottle(2, 'Veuve Clicquot 750 ml', 270.5, BAR.sparkling),
  bottle(3, 'Freixenet 750 ml', 72.83, BAR.sparkling),
  bottle(4, 'Casa Madero Merlot', 79.83, BAR.wine),
  bottle(5, 'Casa Madero Cabernet', 82.66, BAR.wine),
  bottle(6, 'Casa Madero Shiraz', 82.66, BAR.wine),
  bottle(7, 'Baja California Rosé', 82.0, BAR.wine, 'Rosado Baja California'),
  bottle(8, 'Casa Dragones Joven 750 ml', 785.96, BAR.agave),
  bottle(9, 'José Cuervo Añejo 750 ml', 519.47, BAR.agave),
  bottle(10, 'Clase Azul 375 ml', 364.93, BAR.agave),
  bottle(11, 'Del Maguey Vida 750 ml', 123.75, BAR.agave),
  bottle(12, 'Don Julio 700 ml', 104.82, BAR.agave),
  bottle(13, 'Patrón Silver 700 ml', 75.87, BAR.agave),
  bottle(14, 'Macallan 12 700 ml', 282.23, BAR.whisky),
  bottle(15, 'Hennessy 700 ml', 243.13, BAR.whisky),
  bottle(16, 'Johnnie Walker Black Label 1 L', 200.31, BAR.whisky),
  bottle(17, 'Chivas Regal XV', 150.11, BAR.whisky),
  bottle(18, 'Buchanan’s 12 750 ml', 112.06, BAR.whisky),
  bottle(19, 'Johnnie Walker 1 L', 74.76, BAR.whisky),
  bottle(20, 'Zacapa XO Rum 750 ml', 552.8, BAR.spirits, 'Ron Zacapa XO 750 ml'),
  bottle(21, 'Monkey 47 Dry Gin 750 ml', 389.52, BAR.spirits, 'Ginebra Monkey 47 Dry 750 ml'),
  bottle(22, 'Hendrick’s Gin 750 ml', 157.09, BAR.spirits, 'Ginebra Hendrick’s 750 ml'),
  bottle(23, 'Grey Goose 700 ml', 98.83, BAR.spirits),
  bottle(24, 'Tito’s Vodka 750 ml', 92.71, BAR.spirits, 'Vodka Tito’s 750 ml'),
  bottle(25, 'Bombay Sapphire 700 ml', 69.03, BAR.spirits),
];

/** Older item names (any case/accents) that are these items: renamed in place, keeping their photo. */
export const LEGACY_NAMES: Record<string, string[]> = {
  'PILLOW-SOFT-EMBRACE': ['Goose down'],
  'PILLOW-CONTOUR-MEMORY': ['Memory foam'],
  'BAR-07': ['Rosé, Baja California'],
  'BAR-17': ['Chivas 700 ml'],
};

const mixer = (n: number, en: string, es: string): ItemSpec =>
  spec(`BAR-MIXER-${String(n).padStart(2, '0')}`, 100 + n, [en, es],
    ['Included with every bottle.', 'Incluido con cada botella.'], 0, BAR.mixers);

/** The free mixers (priced at 0): each bottle includes `bar.mixersPerBottle` of the guest's choice. */
export const LUX_BAR_MIXERS: ItemSpec[] = [
  mixer(1, 'Tonic water', 'Agua tónica'),
  mixer(2, 'Mineral water', 'Agua mineral'),
  mixer(3, 'Coca-Cola', 'Coca-Cola'),
  mixer(4, 'Coca-Cola Zero', 'Coca-Cola Zero'),
];
