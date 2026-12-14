import { ItemSpec } from './branding.types';

/**
 * Villa Pre-Stocking official catalog (owner, 2026-12-13): 126 products in 11 categories, no prices (the
 * Resort Host quotes the list and sends a secure payment link). Categories are "English | Español"; the
 * description holds brand / variety / pack size. Replaces the priced `doc/catalog/prestocking-2027.json`.
 */
type Row = [nameEn: string, nameEs: string, detailEn: string, detailEs?: string];

const CATEGORIES: Array<[string, Row[]]> = [
  ['Snacks & Sweet Treats | Snacks y dulces', [
    ['Chocolate chip cookies', 'Galletas con chispas de chocolate', 'Chips Ahoy! Original'],
    ['Chocolate sandwich cookies', 'Galletas sándwich de chocolate', 'Oreo Original'],
    ['Potato crisps', 'Papas fritas', 'Pringles Original'],
    ['Nacho cheese tortilla chips', 'Totopos sabor queso nacho', 'Doritos Nacho Cheese'],
    ['Tortilla chips', 'Totopos', 'Tostitos Original'],
    ['Pretzels', 'Pretzels', 'Snyder’s Mini Pretzels'],
    ['Crackers', 'Galletas saladas', 'Ritz Original'],
    ['Popcorn', 'Palomitas', 'ACT II Butter', 'ACT II mantequilla'],
    ['Mixed nuts', 'Nueces mixtas', 'Nature’s Heart'],
    ['Pistachios', 'Pistaches', 'Wonderful Pistachios'],
    ['Dark chocolate', 'Chocolate amargo', 'Lindt Excellence 70%'],
    ['Mexican peanut marzipan', 'Mazapán de cacahuate', 'De la Rosa'],
  ]],
  ['Bakery & Breakfast | Panadería y desayuno', [
    ['White bread', 'Pan blanco', 'Bimbo Artesano'],
    ['Whole wheat bread', 'Pan integral', 'Bimbo Integral'],
    ['Plain bagels', 'Bagels naturales', 'Bakery', 'Panadería'],
    ['Butter croissants', 'Croissants de mantequilla', 'Bakery', 'Panadería'],
    ['Baguette', 'Baguette', 'Artisan bakery', 'Panadería artesanal'],
    ['Sourdough bread', 'Pan de masa madre', 'Artisan bakery', 'Panadería artesanal'],
    ['Cereal', 'Cereal', 'Kellogg’s Corn Flakes'],
    ['Oat cereal', 'Cereal de avena', 'Cheerios Original'],
    ['Granola', 'Granola', 'Nature’s Heart'],
    ['Peanut butter', 'Crema de cacahuate', 'Skippy Creamy'],
    ['Hazelnut spread', 'Crema de avellana', 'Nutella'],
    ['Strawberry preserves', 'Mermelada de fresa', 'Bonne Maman'],
    ['Honey', 'Miel', 'Natural Yucatán honey', 'Miel natural de Yucatán'],
  ]],
  ['Dairy & Eggs | Lácteos y huevo', [
    ['Whole milk', 'Leche entera', 'Lala'],
    ['Lactose-free milk', 'Leche deslactosada', 'Lala'],
    ['Almond milk', 'Leche de almendra', 'Silk Unsweetened', 'Silk sin azúcar'],
    ['Oat milk', 'Leche de avena', 'Silk Oat', 'Silk avena'],
    ['Plain Greek yogurt', 'Yogur griego natural', 'Chobani'],
    ['Organic eggs', 'Huevo orgánico', 'Aires de Campo'],
    ['Butter', 'Mantequilla', 'Lurpak Unsalted', 'Lurpak sin sal'],
    ['Cream cheese', 'Queso crema', 'Philadelphia Original'],
    ['American cheese', 'Queso amarillo', 'Kraft Singles'],
    ['Brie cheese', 'Queso brie', 'Président'],
    ['Parmesan cheese', 'Queso parmesano', 'Parmigiano Reggiano'],
  ]],
  ['Fresh Fruits | Frutas frescas', [
    ['Strawberries', 'Fresas', '500 g'],
    ['Blueberries', 'Moras azules', '125 g'],
    ['Raspberries', 'Frambuesas', '125 g'],
    ['Seedless green grapes', 'Uvas verdes sin semilla', '500 g'],
    ['Honeycrisp apples', 'Manzanas Honeycrisp', '1 kg'],
    ['Bananas', 'Plátanos', '1 kg'],
    ['Mango', 'Mango', '1 kg'],
    ['Pineapple', 'Piña', '1 piece', '1 pieza'],
    ['Papaya', 'Papaya', '1 piece', '1 pieza'],
    ['Watermelon', 'Sandía', '1 piece', '1 pieza'],
    ['Fresh-cut tropical fruit selection', 'Selección de fruta tropical picada', '1 kg'],
  ]],
  ['Fresh Vegetables | Verduras frescas', [
    ['Hass avocados', 'Aguacates Hass', '4 pieces', '4 piezas'],
    ['Cherry tomatoes', 'Jitomates cherry', '250 g'],
    ['Roma tomatoes', 'Jitomates saladet', '500 g'],
    ['Cucumber', 'Pepino', '2 pieces', '2 piezas'],
    ['Romaine lettuce', 'Lechuga romana', '1 piece', '1 pieza'],
    ['Baby spinach', 'Espinaca baby', '250 g'],
    ['Baby carrots', 'Zanahorias baby', '1 pack', '1 paquete'],
    ['Asparagus', 'Espárragos', '1 bunch', '1 manojo'],
    ['Mixed bell peppers', 'Pimientos mixtos', '3 pieces', '3 piezas'],
    ['White onion', 'Cebolla blanca', '500 g'],
    ['Potatoes', 'Papas', '1 kg'],
    ['Seedless limes', 'Limones sin semilla', '500 g'],
  ]],
  ['Premium Meat, Fish & Deli | Carnes, pescados y deli premium', [
    ['Skirt steak (arrachera)', 'Arrachera', 'SuKarne'],
    ['Ribeye steak', 'Ribeye', 'USDA Choice or higher', 'USDA Choice o superior'],
    ['Beef tenderloin', 'Filete de res', 'Premium cut', 'Corte premium'],
    ['Ground beef', 'Carne molida de res', '90% lean', '90% magra'],
    ['Chicken breast', 'Pechuga de pollo', 'Aires de Campo'],
    ['Beef burger patties', 'Carne para hamburguesa', 'Angus'],
    ['Salmon fillet', 'Filete de salmón', 'Atlantic salmon', 'Salmón del Atlántico'],
    ['Tuna', 'Atún', 'Yellowfin tuna fillet', 'Filete de atún aleta amarilla'],
    ['Shrimp', 'Camarón', 'Jumbo, cleaned', 'Jumbo, limpio'],
    ['Bacon', 'Tocino', 'Oscar Mayer'],
    ['Turkey breast', 'Pechuga de pavo', 'Peñaranda'],
    ['Serrano ham', 'Jamón serrano', 'Campofrío'],
  ]],
  ['Pantry & Condiments | Despensa y condimentos', [
    ['Ketchup', 'Cátsup', 'Heinz Original'],
    ['Mayonnaise', 'Mayonesa', 'Hellmann’s Real Mayonnaise'],
    ['Mustard', 'Mostaza', 'French’s Classic Yellow'],
    ['BBQ sauce', 'Salsa BBQ', 'Sweet Baby Ray’s Original'],
    ['Hot sauce', 'Salsa picante', 'Tabasco Original'],
    ['Olive oil', 'Aceite de oliva', 'Colavita Extra Virgin', 'Colavita extra virgen'],
    ['Balsamic vinegar', 'Vinagre balsámico', 'Ponti'],
    ['Sea salt', 'Sal de mar', 'La Fina'],
    ['Black pepper', 'Pimienta negra', 'McCormick'],
    ['Pasta', 'Pasta', 'Barilla Spaghetti'],
    ['Rice', 'Arroz', 'Verde Valle'],
    ['Flour tortillas', 'Tortillas de harina', 'Mission'],
    ['Corn tortillas', 'Tortillas de maíz', 'Local tortilla maker', 'Tortillería local'],
  ]],
  ['Gourmet Appetizers | Aperitivos gourmet', [
    ['Hummus', 'Hummus', 'Plain', 'Natural'],
    ['Guacamole', 'Guacamole', 'Freshly prepared', 'Recién preparado'],
    ['Green olives', 'Aceitunas verdes', 'Fragata'],
    ['Italian salami', 'Salami italiano', 'Fud Cuida-t+ or gourmet alternative', 'Fud Cuida-t+ o alternativa gourmet'],
    ['Gourmet crackers', 'Galletas gourmet', 'Carr’s Table Water Crackers'],
  ]],
  ['Ice Cream | Helados', [
    ['Vanilla ice cream', 'Helado de vainilla', 'Häagen-Dazs Vanilla'],
    ['Chocolate ice cream', 'Helado de chocolate', 'Häagen-Dazs Belgian Chocolate'],
    ['Strawberry ice cream', 'Helado de fresa', 'Häagen-Dazs Strawberry'],
    ['Cookies & cream ice cream', 'Helado de galleta con crema', 'Häagen-Dazs Cookies & Cream'],
  ]],
  ['Water, Soft Drinks & Mixers | Agua, refrescos y mezcladores', [
    ['Still water', 'Agua natural', 'Evian'],
    ['Sparkling mineral water', 'Agua mineral', 'S.Pellegrino'],
    ['Sparkling mineral water', 'Agua mineral', 'Topo Chico'],
    ['Coca-Cola', 'Coca-Cola', 'Original'],
    ['Diet Coke', 'Coca-Cola Light', 'Coca-Cola Light'],
    ['Coca-Cola', 'Coca-Cola', 'Zero Sugar', 'Sin azúcar'],
    ['Sprite', 'Sprite', 'Original'],
    ['Dr Pepper', 'Dr Pepper', 'Original'],
    ['Grapefruit soda', 'Refresco de toronja', 'Squirt'],
    ['Ginger ale', 'Ginger ale', 'Canada Dry'],
    ['Tonic water', 'Agua tónica', 'Schweppes'],
    ['Cranberry juice', 'Jugo de arándano', 'Ocean Spray'],
    ['Apple juice', 'Jugo de manzana', 'Martinelli’s 100% Apple Juice', 'Martinelli’s 100% jugo de manzana'],
    ['Orange juice', 'Jugo de naranja', 'Freshly squeezed', 'Recién exprimido'],
    ['Pineapple juice', 'Jugo de piña', 'Freshly prepared', 'Recién preparado'],
    ['Tomato juice', 'Jugo de tomate', 'Campbell’s'],
    ['Coconut water', 'Agua de coco', 'Calahua'],
    ['Sports drink', 'Bebida deportiva', 'Gatorade Lemon-Lime', 'Gatorade lima-limón'],
    ['Energy drink', 'Bebida energética', 'Red Bull Original'],
  ]],
  ['Personal Care & Travel Essentials | Cuidado personal y esenciales de viaje', [
    ['Sunscreen', 'Protector solar', 'Neutrogena SPF 50'],
    ['Kids’ sunscreen', 'Protector solar para niños', 'Banana Boat Kids SPF 50'],
    ['Insect repellent', 'Repelente de insectos', 'OFF!'],
    ['After-sun gel', 'Gel para después del sol', 'Banana Boat Aloe Vera'],
    ['Toothpaste', 'Pasta de dientes', 'Colgate Total'],
    ['Toothbrush', 'Cepillo de dientes', 'Oral-B Soft', 'Oral-B suave'],
    ['Mouthwash', 'Enjuague bucal', 'Listerine Cool Mint'],
    ['Women’s deodorant', 'Desodorante para mujer', 'Dove'],
    ['Men’s deodorant', 'Desodorante para hombre', 'Old Spice'],
    ['Women’s razor', 'Rastrillo para mujer', 'Gillette Venus'],
    ['Men’s razor', 'Rastrillo para hombre', 'Gillette Mach3'],
    ['Tampons', 'Tampones', 'Tampax Regular'],
    ['Sanitary pads', 'Toallas femeninas', 'Always Ultra Thin', 'Always ultradelgadas'],
    ['Wet wipes', 'Toallitas húmedas', 'Huggies Pure Clean'],
  ]],
];

/** `PS-001`..`PS-126` in the official order; `CATEGORY_KEYS` gives each category's photo folder slug. */
export const PRESTOCKING_ITEMS: ItemSpec[] = CATEGORIES.flatMap(([category, rows]) => rows.map((row) => ({ category, row })))
  .map(({ category, row: [nameEn, nameEs, detailEn, detailEs] }, index) => ({
    sku: `PS-${String(index + 1).padStart(3, '0')}`,
    order: index + 1,
    category,
    priceUSD: null,
    pricingUnit: 'ITEM' as const,
    portionOzOptions: [],
    name: { en: nameEn, es: nameEs },
    description: { en: detailEn, es: detailEs ?? detailEn },
  }));

export const PRESTOCKING_CATEGORIES: string[] = CATEGORIES.map(([category]) => category);

/** Shown with the order and on its review (pricing note): the quote + payment link flow. */
export const PRESTOCKING_QUOTE_NOTE = {
  en: 'No payment is charged now. Your Resort Host will review your list, confirm the final total, and send you a secure payment link for your approval before stocking your villa.',
  es: 'No se realiza ningún cargo en este momento. Tu Resort Host revisará tu lista, te confirmará el total final y te enviará un enlace de pago seguro para tu aprobación antes de abastecer tu villa.',
};

const t = (en: string, es: string) => ({ en, es });

/** Asked with every pre-stocking order (service questions, ADR-009 + 2026-12-11 round). */
export const PRESTOCKING_QUESTIONS = [
  {
    id: 'substitution', type: 'CHOICE' as const, perGuest: false, required: true, showIf: null,
    label: t('Substitution preference', 'Preferencia de sustitución'),
    options: [
      { id: 'exact', label: t('Exact products only', 'Solo productos exactos'),
        help: t('Omit the item if it is unavailable.', 'Omitir el artículo si no está disponible.') },
      { id: 'similar', label: t('Similar alternatives accepted', 'Acepto alternativas similares'),
        help: t('Accept an equivalent product.', 'Aceptar un producto equivalente.') },
      { id: 'contact', label: t('Contact me first', 'Contáctame primero'),
        help: t('Contact the guest before making a substitution.', 'Contactar al huésped antes de sustituir.') },
    ],
  },
  {
    id: 'special_requests', type: 'TEXT' as const, perGuest: false, required: false, showIf: null, options: [],
    label: t('Special requests', 'Solicitudes especiales'),
    help: t(
      'Request products outside the catalog, specifying preferred brand, pack size, and quantity. Price confirmation is required. All medications are excluded.',
      'Solicita productos fuera del catálogo indicando marca, presentación y cantidad. Se requiere confirmación de precio. Todos los medicamentos están excluidos.',
    ),
  },
];

export interface CategoryPhoto {
  /** Bank file (`Kachava_lux_photo_bank_organized/`, licence and credits in its CREDITS.md), uploaded to `catalog/branding/services/prestocking/`. */
  file: string;
  alt: { en: string; es: string };
}

const photo = (slug: string, en: string, es: string): CategoryPhoto => ({
  file: `services/prestocking/${slug}.jpg`, alt: { en, es },
});

/** One photo per category, shown on every item of it until staff upload a product photo. */
export const PRESTOCKING_CATEGORY_PHOTOS: Record<string, CategoryPhoto> = {
  [PRESTOCKING_CATEGORIES[0]]: photo('snacks', 'A glass bowl of popcorn', 'Un tazón de vidrio con palomitas'),
  [PRESTOCKING_CATEGORIES[1]]: photo('bakery', 'Fresh croissants on white plates', 'Croissants recién horneados en platos blancos'),
  [PRESTOCKING_CATEGORIES[2]]: photo('dairy', 'A glass of milk and two eggs', 'Un vaso de leche y dos huevos'),
  [PRESTOCKING_CATEGORIES[3]]: photo('fruits', 'Baskets of fresh produce at a market', 'Canastas de productos frescos en un mercado'),
  [PRESTOCKING_CATEGORIES[4]]: photo('vegetables', 'Fresh vegetables on a market stall', 'Verduras frescas en un puesto de mercado'),
  [PRESTOCKING_CATEGORIES[5]]: photo('meat', 'A chef slicing a premium cut', 'Un chef cortando un corte premium'),
  [PRESTOCKING_CATEGORIES[6]]: photo('pantry', 'Spices and a sauce in ceramic dishes', 'Especias y salsa en platos de cerámica'),
  [PRESTOCKING_CATEGORIES[7]]: photo('appetizers', 'A charcuterie board with olives and cheese', 'Una tabla de carnes frías con aceitunas y quesos'),
  [PRESTOCKING_CATEGORIES[8]]: photo('icecream', 'Two scoops of ice cream in a cup', 'Dos bolas de helado en una taza'),
  [PRESTOCKING_CATEGORIES[9]]: photo('drinks', 'Water poured into glasses', 'Agua servida en vasos'),
  [PRESTOCKING_CATEGORIES[10]]: photo('personal', 'Bath amenities by the tub', 'Amenidades de baño junto a la tina'),
};
