import { ItemSpec } from './branding.types';

/**
 * Villa Pre-Stocking price list approved by the chef ("Kachava_Lux_Costeo_PreStock_Minibar_Cotizado
 * 14,dic.xlsx"): 93 Pre-Stock products in 9 categories plus the 12 Minibar drinks (and the owner's Personal Care items, unpriced), each with the approved
 * brand and presentation. Guests see the sale price ("Precio de venta", MXN = cost × 3) in USD at
 * PRESTOCKING_USD_RATE_MXN; the purchase cost stays admin-only (`netCostMXN`). The description is
 * "Brand · Presentation". Categories are "English | Español". Anything not on this list is disabled.
 */
type Row = [
  nameEn: string, nameEs: string, brandEn: string, brandEs: string,
  presentationEn: string, presentationEs: string, costMXN: number, saleMXN: number,
];

/** MXN per USD used to show the chef's MXN sale prices in USD (Google, 2026-12-21). */
export const PRESTOCKING_USD_RATE_MXN = 19.94;

const CATEGORIES: Array<[string, Row[]]> = [
  ['Snacks & Sweet Treats | Snacks y dulces', [
    ['Chocolate chip cookies', 'Galletas con chispas de chocolate', 'Chips Ahoy! Original', 'Chips Ahoy! Original', 'Pack 267 g', 'Paquete 267 g', 44.5, 133.5],
    ['Chocolate sandwich cookies', 'Galletas de chocolate', 'Oreo Original', 'Oreo Original', 'Pack 273 g', 'Paquete 273 g', 43, 129],
    ['Potato crisps', 'Papas fritas', 'Pringles Original', 'Pringles Original', 'Can 124 g', 'Bote 124 g', 52, 156],
    ['Nacho cheese tortilla chips', 'Nachos', 'Doritos Nacho Cheese', 'Doritos Nacho Cheese', 'Bag 146 g', 'Bolsa 146 g', 42, 126],
    ['Tortilla chips', 'Totopos', 'Tostitos Original', 'Tostitos Original', 'Bag 240 g', 'Bolsa 240 g', 54, 162],
    ['Pretzels', 'Pretzels', 'Snyder’s Mini Pretzels', 'Snyder’s Mini Pretzels', 'Bag 226 g (8 oz)', 'Bolsa 226 g (8 oz)', 79, 237],
    ['Crackers', 'Galletas saladas', 'Ritz Original', 'Ritz Original', 'Box 200 g', 'Caja 200 g', 36, 108],
    ['Popcorn', 'Palomitas', 'ACT II Butter', 'ACT II Butter', 'Box of 3 bags (240 g)', 'Caja 3 sobres (240 g)', 46, 138],
    ['Mixed nuts & dried fruit', 'Frutos secos mixtos', 'Nature’s Heart', 'Nature’s Heart', 'Bag 200 g (trail mix)', 'Bolsa 200 g (Trail Mix)', 89, 267],
    ['Pistachios', 'Pistachos', 'Wonderful Pistachios', 'Wonderful Pistachios', 'Bag 226 g (8 oz)', 'Bolsa 226 g (8 oz)', 185, 555],
    ['Dark chocolate', 'Chocolate negro', 'Lindt Excellence 70%', 'Lindt Excellence 70%', 'Bar 100 g', 'Barra 100 g', 95, 285],
    ['Mexican peanut marzipan', 'Mazapán', 'De la Rosa', 'De la Rosa', 'Box of 12 pieces (336 g)', 'Caja 12 piezas (336 g)', 58, 174],
  ]],
  ['Bakery & Breakfast | Panadería y desayuno', [
    ['White bread', 'Pan blanco', 'Bimbo Artesano', 'Bimbo Artesano', 'Loaf 500 g', 'Paquete 500 g', 56, 168],
    ['Whole wheat bread', 'Pan integral', 'Bimbo Integral', 'Bimbo Integral', 'Loaf 680 g', 'Paquete 680 g', 54, 162],
    ['Plain bagels', 'Bagels naturales', 'Bakery', 'Panadería', 'Pack of 4', 'Paquete 4 piezas', 68, 204],
    ['Butter croissants', 'Croissants de mantequilla', 'Bakery', 'Panadería', 'Tray of 4', 'Charola 4 piezas', 84, 252],
    ['Baguette', 'Baguette', 'Artisan bakery', 'Panadería artesanal', 'Piece 250 g', 'Pieza 250 g', 28, 84],
    ['Sourdough bread', 'Pan de masa madre', 'Artisan bakery', 'Panadería artesanal', 'Loaf 500 g', 'Hogaza 500 g', 75, 225],
    ['Cereal', 'Cereales', 'Kellogg’s Corn Flakes', 'Kellogg’s Corn Flakes', 'Box 500 g', 'Caja 500 g', 69, 207],
    ['Oat cereal', 'Cereales de avena', 'Cheerios Original', 'Cheerios Original', 'Box 340 g', 'Caja 340 g', 85, 255],
    ['Granola', 'Granola', 'Nature’s Heart', 'Nature’s Heart', 'Bag 400 g', 'Bolsa 400 g', 78, 234],
    ['Peanut butter', 'Crema de cacahuate', 'Skippy Creamy', 'Skippy Creamy', 'Jar 462 g', 'Frasco 462 g', 98, 294],
    ['Hazelnut spread', 'Crema de avellanas', 'Nutella', 'Nutella', 'Jar 350 g', 'Frasco 350 g', 92, 276],
    ['Strawberry preserves', 'Mermelada de fresa', 'Bonne Maman', 'Bonne Maman', 'Jar 370 g', 'Frasco 370 g', 115, 345],
    ['Honey', 'Miel', 'Natural Yucatán honey', 'Miel natural de Yucatán', 'Jar 350 g', 'Frasco 350 g', 110, 330],
  ]],
  ['Dairy & Eggs | Lácteos y huevo', [
    ['Whole milk', 'Leche entera', 'Lala', 'Lala', 'Carton 1 L', 'Cartón 1 L', 32, 96],
    ['Lactose-free milk', 'Leche deslactosada', 'Lala', 'Lala', 'Carton 1 L', 'Cartón 1 L', 34, 102],
    ['Almond milk', 'Bebida de almendras', 'Silk Unsweetened', 'Silk Unsweetened', 'Carton 946 ml', 'Cartón 946 ml', 54, 162],
    ['Oat milk', 'Bebida de avena', 'Silk Oat', 'Silk Oat', 'Carton 946 ml', 'Cartón 946 ml', 56, 168],
    ['Plain Greek yogurt', 'Yogur griego natural', 'Chobani', 'Chobani', 'Tub 907 g (32 oz)', 'Bote 907 g (32 oz)', 135, 405],
    ['Organic eggs', 'Huevos orgánicos', 'Aires de Campo', 'Aires de Campo', 'Box of 12', 'Caja 12 piezas', 88, 264],
    ['Butter', 'Mantequilla', 'Lurpak Unsalted', 'Lurpak Unsalted', 'Bar 200 g', 'Barra 200 g', 96, 288],
    ['Cream cheese', 'Queso crema', 'Philadelphia Original', 'Philadelphia Original', 'Bar 190 g', 'Barra 190 g', 46, 138],
    ['American cheese', 'Queso americano', 'Kraft Singles', 'Kraft Singles', 'Pack of 12 slices (216 g)', 'Paquete 12 rebanadas (216 g)', 58, 174],
    ['Brie cheese', 'Queso brie', 'Président', 'Président', 'Piece 200 g', 'Pieza 200 g', 139, 417],
    ['Parmesan cheese', 'Queso parmesano', 'Parmigiano Reggiano', 'Parmigiano Reggiano', 'Wedge 200 g', 'Cuña 200 g', 175, 525],
  ]],
  ['Fresh Fruits | Frutas frescas', [
    ['Strawberries', 'Fresas', 'Fresh fruit', 'Fruta fresca', '500 g', '500 g', 65, 195],
    ['Blueberries', 'Arándanos', 'Fresh fruit', 'Fruta fresca', '125 g', '125 g', 45, 135],
    ['Raspberries', 'Frambuesas', 'Fresh fruit', 'Fruta fresca', '125 g', '125 g', 48, 144],
    ['Seedless green grapes', 'Uvas verdes sin semillas', 'Fresh fruit', 'Fruta fresca', '500 g', '500 g', 55, 165],
    ['Honeycrisp apples', 'Manzanas Honeycrisp', 'Fresh fruit', 'Fruta fresca', '1 kg', '1 kg', 95, 285],
    ['Bananas', 'Plátanos', 'Fresh fruit', 'Fruta fresca', '1 kg', '1 kg', 28, 84],
    ['Mango', 'Mango', 'Fresh fruit', 'Fruta fresca', '1 kg', '1 kg', 48, 144],
    ['Pineapple', 'Piña', 'Fresh fruit', 'Fruta fresca', '1 piece', '1 pieza', 42, 126],
    ['Papaya', 'Papaya', 'Fresh fruit', 'Fruta fresca', '1 piece', '1 pieza', 55, 165],
    ['Watermelon', 'Sandía', 'Fresh fruit', 'Fruta fresca', '1 piece', '1 pieza', 85, 255],
    ['Cut tropical fruit selection', 'Selección de fruta tropical cortada', 'Freshly cut', 'Preparación fresca', '1 kg', '1 kg', 98, 294],
  ]],
  ['Fresh Vegetables | Verduras frescas', [
    ['Hass avocados', 'Aguacate Hass', 'Fresh fruit', 'Fruta fresca', '4 pieces', '4 piezas', 68, 204],
    ['Cherry tomatoes', 'Tomate cherry', 'Fresh produce', 'Verdura fresca', '250 g', '250 g', 38, 114],
    ['Roma tomatoes', 'Tomate saladet', 'Fresh produce', 'Verdura fresca', '500 g', '500 g', 22, 66],
    ['Cucumbers', 'Pepino', 'Fresh produce', 'Verdura fresca', '2 pieces', '2 piezas', 24, 72],
    ['Romaine lettuce', 'Lechuga romana', 'Fresh produce', 'Verdura fresca', '1 head', '1 pieza', 26, 78],
    ['Baby spinach', 'Espinaca baby', 'Fresh produce', 'Verdura fresca', '250 g', '250 g', 45, 135],
    ['Baby carrots', 'Zanahorias baby', 'Fresh produce', 'Verdura fresca', '1 pack', '1 paquete', 34, 102],
    ['Asparagus', 'Espárragos', 'Fresh produce', 'Verdura fresca', '1 bunch', '1 manojo', 75, 225],
    ['Bell peppers, mixed colors', 'Pimientos de colores', 'Fresh produce', 'Verdura fresca', '3 pieces', '3 piezas', 65, 195],
    ['White onion', 'Cebolla blanca', 'Fresh produce', 'Verdura fresca', '500 g', '500 g', 20, 60],
    ['Potatoes', 'Papa', 'Fresh produce', 'Verdura fresca', '1 kg', '1 kg', 38, 114],
    ['Seedless limes', 'Limón sin semilla', 'Fresh produce', 'Verdura fresca', '500 g', '500 g', 24, 72],
  ]],
  ['Premium Meat, Fish & Deli | Carnes, pescados y deli premium', [
    ['Flank steak (arrachera)', 'Arrachera', 'SuKarne', 'SuKarne', 'Pack 600 g', 'Paquete 600 g', 235, 705],
    ['Ribeye steak', 'Rib Eye', 'USDA Choice or higher', 'USDA Choice o superior', 'Cut 400 g (approx.)', 'Corte 400 g (aprox.)', 260, 780],
    ['Beef tenderloin', 'Filete de res', 'Premium cut', 'Corte premium', 'Cut 400 g (approx.)', 'Corte 400 g (aprox.)', 295, 885],
    ['Ground beef', 'Carne molida', '90% lean', '90 % magra', 'Tray 500 g', 'Charola 500 g', 115, 345],
    ['Chicken breast', 'Pechuga de pollo', 'Aires de Campo', 'Aires de Campo', 'Tray 500 g', 'Charola 500 g', 135, 405],
    ['Beef burger patties', 'Hamburguesas de res', 'Angus', 'Angus', 'Pack of 4 (600 g)', 'Paquete 4 piezas (600 g)', 189, 567],
    ['Salmon fillet', 'Filete de salmón', 'Atlantic salmon', 'Salmón atlántico', 'Tray 400 g', 'Charola 400 g', 230, 690],
    ['Tuna', 'Atún', 'Yellowfin tuna fillet', 'Filete de atún aleta amarilla', 'Pack 300 g (2 steaks)', 'Paquete 300 g (2 medallones)', 145, 435],
    ['Shrimp', 'Camarones', 'Jumbo, cleaned', 'Jumbo, limpios', 'Bag 454 g (1 lb)', 'Bolsa 454 g (1 lb)', 245, 735],
    ['Bacon', 'Tocino', 'Oscar Mayer', 'Oscar Mayer', 'Pack 250 g', 'Paquete 250 g', 92, 276],
    ['Turkey breast', 'Pechuga de pavo', 'Peñaranda', 'Peñaranda', 'Pack 250 g', 'Paquete 250 g', 88, 264],
    ['Serrano ham', 'Jamón serrano', 'Campofrío', 'Campofrío', 'Pack 100 g', 'Paquete 100 g', 115, 345],
  ]],
  ['Pantry & Condiments | Despensa y condimentos', [
    ['Ketchup', 'Ketchup', 'Heinz Original', 'Heinz Original', 'Bottle 397 g', 'Botella 397 g', 34, 102],
    ['Mayonnaise', 'Mayonesa', 'Hellmann’s Real Mayonnaise', 'Hellmann’s Real Mayonnaise', 'Jar 390 g', 'Frasco 390 g', 52, 156],
    ['Mustard', 'Mostaza', 'French’s Classic Yellow', 'French’s Classic Yellow', 'Bottle 226 g', 'Botella 226 g', 32, 96],
    ['Barbecue sauce', 'Salsa BBQ', 'Sweet Baby Ray’s Original', 'Sweet Baby Ray’s Original', 'Bottle 510 g (18 oz)', 'Botella 510 g (18 oz)', 78, 234],
    ['Hot sauce', 'Salsa picante', 'Tabasco Original', 'Tabasco Original', 'Bottle 60 ml', 'Botella 60 ml', 48, 144],
    ['Olive oil', 'Aceite de oliva', 'Colavita Extra Virgin', 'Colavita Extra Virgin', 'Bottle 500 ml', 'Botella 500 ml', 175, 525],
    ['Balsamic vinegar', 'Vinagre balsámico', 'Ponti', 'Ponti', 'Bottle 250 ml', 'Botella 250 ml', 79, 237],
    ['Sea salt', 'Sal de mar', 'La Fina', 'La Fina', 'Canister 750 g', 'Bote 750 g', 28, 84],
    ['Black pepper', 'Pimienta negra', 'McCormick', 'McCormick', 'Jar 75 g', 'Frasco 75 g', 68, 204],
    ['Pasta', 'Pasta', 'Barilla Spaghetti', 'Barilla Spaghetti', 'Pack 500 g', 'Paquete 500 g', 36, 108],
    ['Rice', 'Arroz', 'Verde Valle', 'Verde Valle', 'Bag 900 g', 'Bolsa 900 g', 35, 105],
    ['Flour tortillas', 'Tortillas de harina', 'Mission', 'Mission', 'Pack of 10 (320 g)', 'Paquete 10 piezas (320 g)', 32, 96],
    ['Corn tortillas', 'Tortillas de maíz', 'Local tortillería', 'Tortillería local', 'Pack 1 kg', 'Paquete 1 kg', 24, 72],
  ]],
  ['Gourmet Appetizers | Aperitivos gourmet', [
    ['Hummus', 'Hummus', 'Plain', 'Natural', 'Tub 250 g', 'Tarrina 250 g', 79, 237],
    ['Guacamole', 'Guacamole', 'Freshly made', 'Recién preparado', 'Tub 250 g', 'Tarrina 250 g', 65, 195],
    ['Green olives', 'Aceitunas verdes', 'Fragata', 'Fragata', 'Jar 235 g', 'Frasco 235 g', 46, 138],
    ['Italian salami', 'Salami italiano', 'FUD Cuida-t+ or gourmet alternative', 'FUD Cuida-t+ o alternativa gourmet', 'Pack 150 g', 'Paquete 150 g', 78, 234],
    ['Gourmet crackers', 'Crackers gourmet', 'Carr’s Table Water Crackers', 'Carr’s Table Water Crackers', 'Box 125 g', 'Caja 125 g', 74, 222],
  ]],
  ['Ice Cream | Helados', [
    ['Vanilla ice cream', 'Helado de vainilla', 'Häagen-Dazs Vanilla', 'Häagen-Dazs Vanilla', 'Pint 473 ml', 'Bote 473 ml (1 pinta)', 145, 435],
    ['Chocolate ice cream', 'Helado de chocolate', 'Häagen-Dazs Belgian Chocolate', 'Häagen-Dazs Belgian Chocolate', 'Pint 473 ml', 'Bote 473 ml (1 pinta)', 145, 435],
    ['Strawberry ice cream', 'Helado de fresa', 'Häagen-Dazs Strawberry', 'Häagen-Dazs Strawberry', 'Pint 473 ml', 'Bote 473 ml (1 pinta)', 145, 435],
    ['Cookies & cream ice cream', 'Helado de galleta', 'Häagen-Dazs Cookies & Cream', 'Häagen-Dazs Cookies & Cream', 'Pint 473 ml', 'Bote 473 ml (1 pinta)', 145, 435],
  ]],
  ['Minibar | Minibar', [
    ['Sparkling mineral water', 'Agua mineral', 'S.Pellegrino', 'S.Pellegrino', 'Glass bottle 250 ml', 'Botella vidrio 250 ml', 29, 87],
    ['Coca-Cola Original', 'Coca-Cola Original', 'Coca-Cola', 'Coca-Cola', 'Mini can 235 ml', 'Lata mini 235 ml', 13.5, 40.5],
    ['Coca-Cola Light', 'Coca-Cola Light', 'Coca-Cola', 'Coca-Cola', 'Mini can 235 ml', 'Lata mini 235 ml', 13.5, 40.5],
    ['Sprite', 'Sprite', 'Sprite', 'Sprite', 'Mini can 235 ml', 'Lata mini 235 ml', 13.5, 40.5],
    ['Ginger ale', 'Ginger Ale', 'Canada Dry / Schweppes', 'Canada Dry / Schweppes', 'Can 355 ml (or mini 235 ml)', 'Lata 355 ml (o mini 235 ml)', 16, 48],
    ['Tonic water', 'Agua tónica', 'Schweppes / Peñafiel', 'Schweppes / Peñafiel', 'Can 235–355 ml', 'Lata 235-355 ml', 17.5, 52.5],
    ['Cranberry juice', 'Jugo de arándano', 'Ocean Spray', 'Ocean Spray', 'Bottle / Tetra Pak 250 ml', 'Botella / Tetra Pak 250 ml', 16.5, 49.5],
    ['Orange juice', 'Jugo de naranja', 'Jumex / Del Valle', 'Jumex / Del Valle', 'Bottle / can 250 ml', 'Botella / Lata 250 ml', 14, 42],
    ['Tomato juice', 'Jugo de tomate', 'Kermato / Jumex', 'Kermato / Jumex', 'Can 235–335 ml', 'Lata 235-335 ml', 16, 48],
    ['Coconut water', 'Agua de coco', 'A de Coco / Calahua', 'A de Coco / Calahua', 'Tetra Pak 330 ml', 'Tetra Pak 330 ml', 26, 78],
    ['Gatorade', 'Gatorade', 'Gatorade', 'Gatorade', 'Bottle 350 ml', 'Botella 350 ml', 18, 54],
    ['Red Bull', 'Red Bull', 'Red Bull', 'Red Bull', 'Can 250 ml', 'Lata 250 ml', 44, 132],
  ]],
];

const usd = (mxn: number) => Math.round((mxn / PRESTOCKING_USD_RATE_MXN) * 100) / 100;

/** `PSC-001`..`PSC-105` in the chef's order (new SKUs: the earlier `PS-` food and drinks are disabled by the import). */
const CHEF_ITEMS: ItemSpec[] = CATEGORIES.flatMap(([category, rows]) => rows.map((row) => ({ category, row })))
  .map(({ category, row: [nameEn, nameEs, brandEn, brandEs, presEn, presEs, costMXN, saleMXN] }, index) => ({
    sku: `PSC-${String(index + 1).padStart(3, '0')}`,
    order: index + 1,
    category,
    priceUSD: usd(saleMXN),
    netCostMXN: costMXN,
    pricingUnit: 'ITEM' as const,
    portionOzOptions: [],
    name: { en: nameEn, es: nameEs },
    description: { en: `${brandEn} · ${presEn}`, es: `${brandEs} · ${presEs}` },
  }));

const PERSONAL_CARE = 'Personal Care & Travel Essentials | Cuidado personal y esenciales de viaje';

/** Kept from the earlier list (owner, 2026-12-21): not on the chef's sheet, so unpriced; the Resort Host quotes them. */
const PERSONAL_CARE_ROWS: Array<[nameEn: string, nameEs: string, brandEn: string, brandEs?: string]> = [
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
];

/** Same SKUs as before (`PS-113`..`PS-126`) so the import keeps the existing items active. */
const PERSONAL_CARE_ITEMS: ItemSpec[] = PERSONAL_CARE_ROWS.map(([nameEn, nameEs, brandEn, brandEs], index) => ({
  sku: `PS-${113 + index}`,
  order: CHEF_ITEMS.length + index + 1,
  category: PERSONAL_CARE,
  priceUSD: null,
  pricingUnit: 'ITEM' as const,
  portionOzOptions: [],
  name: { en: nameEn, es: nameEs },
  description: { en: brandEn, es: brandEs ?? brandEn },
}));

export const PRESTOCKING_ITEMS: ItemSpec[] = [...CHEF_ITEMS, ...PERSONAL_CARE_ITEMS];

export const PRESTOCKING_CATEGORIES: string[] = [...CATEGORIES.map(([category]) => category), PERSONAL_CARE];

/** Shown with the order and on its review (pricing note): USD prices, then the payment link flow. */
export const PRESTOCKING_QUOTE_NOTE = {
  en: 'Prices in USD (1 USD = 19.94 MXN). No payment is charged now: your Resort Host will review your list, confirm the final total, and send you a secure payment link for your approval before stocking your villa.',
  es: 'Precios en USD (1 USD = 19.94 MXN). No se realiza ningún cargo en este momento: tu Resort Host revisará tu lista, te confirmará el total final y te enviará un enlace de pago seguro para tu aprobación antes de abastecer tu villa.',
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
