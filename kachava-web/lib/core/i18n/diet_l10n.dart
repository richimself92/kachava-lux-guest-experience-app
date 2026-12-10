import '../../domain/dietary.dart';
import 'l10n.dart';

/// Diet and allergen choices of 1.2 Preferences (EN/ES). Staff always read
/// the canonical English value stored by [Diet.stored] / [Allergen.stored].
extension DietL10n on L10n {
  String _d(String en, String esText) => es ? esText : en;

  String dietLabel(Diet d) => switch (d) {
        Diet.noRestrictions => _d('No restrictions', 'Sin restricciones'),
        Diet.vegetarian => _d('Vegetarian', 'Vegetariana'),
        Diet.vegan => _d('Vegan', 'Vegana'),
        Diet.pescatarian => _d('Pescatarian', 'Pescetariana'),
        Diet.flexitarian => _d('Flexitarian', 'Flexitariana'),
        Diet.keto => _d('Keto', 'Keto'),
        Diet.paleo => _d('Paleo', 'Paleo'),
        Diet.mediterranean => _d('Mediterranean', 'Mediterránea'),
        Diet.halal => _d('Halal', 'Halal'),
        Diet.kosher => _d('Kosher', 'Kosher'),
        Diet.carnivore => _d('Carnivore', 'Carnívora'),
        Diet.other => _d('Other', 'Otra'),
      };

  String allergenLabel(Allergen a) => switch (a) {
        Allergen.peanuts => _d('Peanuts', 'Cacahuate'),
        Allergen.treeNuts => _d('Tree nuts', 'Nueces'),
        Allergen.shellfish => _d('Shellfish', 'Mariscos'),
        Allergen.fish => _d('Fish', 'Pescado'),
        Allergen.dairy => _d('Dairy', 'Lácteos'),
        Allergen.eggs => _d('Eggs', 'Huevo'),
        Allergen.gluten => _d('Gluten', 'Gluten'),
        Allergen.soy => _d('Soy', 'Soya'),
        Allergen.sesame => _d('Sesame', 'Ajonjolí'),
      };

  String get otherAllergy => _d('Other', 'Otra');
  String get dietOtherHint => _d('Tell us your diet', 'Cuéntanos tu dieta');
  String get allergyOtherHint =>
      _d('Separate with commas', 'Sepáralas con comas');
  String get allergiesInfo => _d('Tap all that apply. Leave empty if none.',
      'Toca todas las que apliquen. Déjalo vacío si no hay.');
}
