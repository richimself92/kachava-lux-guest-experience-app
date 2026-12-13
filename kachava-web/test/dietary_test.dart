import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_guest_portal/domain/dietary.dart';

void main() {
  group('DietAnswer', () {
    test('nothing saved yet: no diet chosen', () {
      final a = DietAnswer.fromStored('');
      expect(a.diet, isNull);
      expect(a.other, '');
    });

    test('a saved main diet maps back to its option', () {
      expect(DietAnswer.fromStored('Vegan').diet, Diet.vegan);
      expect(DietAnswer.fromStored('pescatarian').diet, Diet.pescatarian);
    });

    test('"None" is the no-restrictions option (legacy value kept)', () {
      expect(DietAnswer.fromStored('None').diet, Diet.noRestrictions);
      expect(const DietAnswer(Diet.noRestrictions).toStored(), 'None');
    });

    test('free text from the old field becomes Other with that text', () {
      final a = DietAnswer.fromStored('Low FODMAP');
      expect(a.diet, Diet.other);
      expect(a.other, 'Low FODMAP');
      expect(a.toStored(), 'Low FODMAP');
    });

    test('offers only the diets the resort serves', () {
      expect(Diet.values.map((d) => d.stored), [
        'None', 'Vegetarian', 'Vegan', 'Pescatarian', 'Flexitarian',
        'Carnivore', '',
      ]);
    });

    test('a retired diet saved earlier is kept as Other', () {
      final a = DietAnswer.fromStored('Keto');
      expect(a.diet, Diet.other);
      expect(a.toStored(), 'Keto');
    });

    test('stores the canonical English name staff read', () {
      expect(const DietAnswer(Diet.vegetarian).toStored(), 'Vegetarian');
      expect(const DietAnswer(Diet.carnivore).toStored(), 'Carnivore');
    });

    test('Other needs its text to be complete', () {
      expect(const DietAnswer(Diet.other).isComplete, isFalse);
      expect(const DietAnswer(Diet.other, other: ' Raw ').toStored(), 'Raw');
      expect(const DietAnswer(null).isComplete, isFalse);
      expect(const DietAnswer(Diet.vegan).isComplete, isTrue);
    });
  });

  group('AllergyAnswer', () {
    test('known allergens map to chips; the rest goes to Other', () {
      final a = AllergyAnswer.fromStored(['Peanuts', 'shellfish', 'Kiwi']);
      expect(a.allergens, {Allergen.peanuts, Allergen.shellfish});
      expect(a.other, 'Kiwi');
    });

    test('stores canonical names then the Other entries, comma-split', () {
      const a = AllergyAnswer({Allergen.dairy, Allergen.gluten},
          other: 'Kiwi, mango ,');
      expect(a.toStored(), ['Dairy', 'Gluten', 'Kiwi', 'mango']);
    });

    test('stored order follows the chip order, not the tap order', () {
      const a = AllergyAnswer({Allergen.sesame, Allergen.peanuts});
      expect(a.toStored(), ['Peanuts', 'Sesame']);
    });

    test('toggle adds and removes one allergen', () {
      final a = const AllergyAnswer({}).toggle(Allergen.eggs);
      expect(a.allergens, {Allergen.eggs});
      expect(a.toggle(Allergen.eggs).allergens, isEmpty);
    });
  });
}
