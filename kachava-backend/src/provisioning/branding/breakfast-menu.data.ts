import { ItemSpec } from './branding.types';
import { tx } from './service-builders';

type Text = [string, string];

interface Dish {
  sku: string;
  name: Text;
  description: Text;
  category: string;
}

const FRESH = 'Fresh & Bowls';
const BAKERY = 'Bakery';
const EGGS = 'Eggs & Yucatecan Signatures';
const SWEET = 'Sweet Griddle';

/** The official Kachava Lux Breakfast Menu, in menu order. Prices are set by staff in the Command Center. */
const DISHES: Dish[] = [
  { sku: 'BREAKFAST-TROPICAL-GARDEN', category: FRESH, name: ['Tropical Garden', 'Jardín Tropical'],
    description: ['Watermelon, papaya, mango, kiwi and dragon fruit with berries and edible flowers.',
      'Sandía, papaya, mango, kiwi y pitaya con frutos rojos y flores comestibles.'] },
  { sku: 'BREAKFAST-CHIA-COCONUT-CACAO', category: FRESH, name: ['Chia · Coconut & Cacao', 'Chía · Coco y Cacao'],
    description: ['Chia pudding set in coconut milk, with cacao nibs and fresh fruit.',
      'Pudín de chía en leche de coco, con nibs de cacao y fruta fresca.'] },
  { sku: 'BREAKFAST-JUNGLE-ACAI', category: FRESH, name: ['Jungle Açaí', 'Açaí de la Selva'],
    description: ['Açaí bowl with house granola, banana, berries and local honey.',
      'Bowl de açaí con granola de la casa, plátano, frutos rojos y miel local.'] },
  { sku: 'BREAKFAST-BAKERY-BASKET', category: BAKERY, name: ['Kachava Bakery Basket', 'Canasta de Panadería Kachava'],
    description: ['Croissants, muffins and pan dulce, baked every morning.',
      'Croissants, muffins y pan dulce, horneados cada mañana.'] },
  { sku: 'BREAKFAST-VANILLA-CROISSANT', category: BAKERY, name: ['Mexican Vanilla Croissant', 'Croissant de Vainilla Mexicana'],
    description: ['Flaky butter croissant filled with Mexican vanilla cream.',
      'Croissant de mantequilla relleno de crema de vainilla mexicana.'] },
  { sku: 'BREAKFAST-CHILAQUILES-HUEVO', category: EGGS, name: ['Kachava Chilaquiles · Huevo', 'Chilaquiles Kachava · Huevo'],
    description: ['Crisp tortillas in salsa verde with two fried eggs, crema, queso fresco and refried beans.',
      'Totopos en salsa verde con dos huevos estrellados, crema, queso fresco y frijoles refritos.'] },
  { sku: 'BREAKFAST-CHILAQUILES-POLLO', category: EGGS, name: ['Kachava Chilaquiles · Pollo', 'Chilaquiles Kachava · Pollo'],
    description: ['Crisp tortillas in salsa verde with pulled chicken, crema, queso fresco and refried beans.',
      'Totopos en salsa verde con pollo deshebrado, crema, queso fresco y frijoles refritos.'] },
  { sku: 'BREAKFAST-MOTULENOS', category: EGGS, name: ['Motuleños of the Peninsula', 'Motuleños de la Península'],
    description: ['Fried eggs on a crisp tortilla with black beans, tomato sauce, sweet plantain and peas.',
      'Huevos estrellados sobre tortilla dorada con frijol negro, salsa de jitomate, plátano macho y chícharos.'] },
  { sku: 'BREAKFAST-MAYA-OMELETTE', category: EGGS, name: ['Maya Garden Omelette', 'Omelette Jardín Maya'],
    description: ['A soft omelette with garden vegetables and herbs, served with a fresh salad.',
      'Omelette suave con verduras y hierbas del huerto, con ensalada fresca.'] },
  { sku: 'BREAKFAST-EGGS-YOUR-WAY', category: EGGS, name: ['Eggs Your Way', 'Huevos al Gusto'],
    description: ['Two eggs cooked just as you like them, with seasonal greens.',
      'Dos huevos preparados a tu gusto, con hojas de temporada.'] },
  { sku: 'BREAKFAST-AVOCADO-TOAST', category: EGGS, name: ['Avocado Toast · Pepita & Hoja Santa', 'Pan con Aguacate · Pepita y Hoja Santa'],
    description: ['Toasted bread with avocado, pumpkin seeds and hoja santa, crowned with an egg.',
      'Pan tostado con aguacate, pepita y hoja santa, coronado con un huevo.'] },
  { sku: 'BREAKFAST-YUCATAN-BENEDICT', category: EGGS, name: ['Yucatán Benedict', 'Benedictinos Yucatecos'],
    description: ['Poached eggs on English muffins with cochinita pibil, hollandaise and pickled red onion.',
      'Huevos pochados sobre muffin inglés con cochinita pibil, salsa holandesa y cebolla morada encurtida.'] },
  { sku: 'BREAKFAST-FRENCH-TOAST', category: SWEET, name: ['French Toast · Coconut & Vanilla', 'Pan Francés · Coco y Vainilla'],
    description: ['Golden French toast with coconut and vanilla, banana, berries and a chocolate drizzle.',
      'Pan francés dorado con coco y vainilla, plátano, frutos rojos y un toque de chocolate.'] },
  { sku: 'BREAKFAST-CACAO-WAFFLE', category: SWEET, name: ['Cacao Waffle', 'Waffle de Cacao'],
    description: ['Cacao waffles with fresh berries, cacao cream and a dusting of cocoa.',
      'Waffles de cacao con frutos rojos, crema de cacao y polvo de cacao.'] },
];

/** The menu as items: no `priceUSD`, so a re-run never overwrites a price staff set. */
export const BREAKFAST_MENU: ItemSpec[] = DISHES.map((dish, i) => ({
  sku: dish.sku, name: tx(dish.name), description: tx(dish.description), category: dish.category, order: i + 1,
}));
