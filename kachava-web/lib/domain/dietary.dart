/// Main diets offered in 1.2 Preferences. [stored] is the canonical English
/// value the Command Center shows; [noRestrictions] keeps the legacy "None".
enum Diet {
  noRestrictions('None'),
  vegetarian('Vegetarian'),
  vegan('Vegan'),
  pescatarian('Pescatarian'),
  flexitarian('Flexitarian'),
  keto('Keto'),
  paleo('Paleo'),
  mediterranean('Mediterranean'),
  halal('Halal'),
  kosher('Kosher'),
  carnivore('Carnivore'),
  other('');

  const Diet(this.stored);
  final String stored;
}

/// Most common food allergens, offered as chips (stored in this order).
enum Allergen {
  peanuts('Peanuts'),
  treeNuts('Tree nuts'),
  shellfish('Shellfish'),
  fish('Fish'),
  dairy('Dairy'),
  eggs('Eggs'),
  gluten('Gluten'),
  soy('Soy'),
  sesame('Sesame');

  const Allergen(this.stored);
  final String stored;
}

String _key(String value) => value.trim().toLowerCase();

/// The guest's diet: one main option, or Other with a short text.
class DietAnswer {
  const DietAnswer(this.diet, {this.other = ''});

  /// Saved value -> option; unknown text (old free field) becomes Other.
  factory DietAnswer.fromStored(String stored) {
    final value = stored.trim();
    if (value.isEmpty) return const DietAnswer(null);
    for (final d in Diet.values) {
      if (d != Diet.other && _key(d.stored) == _key(value)) {
        return DietAnswer(d);
      }
    }
    return DietAnswer(Diet.other, other: value);
  }

  final Diet? diet;
  final String other;

  bool get isComplete =>
      diet != null && (diet != Diet.other || other.trim().isNotEmpty);

  String toStored() => diet == Diet.other ? other.trim() : diet?.stored ?? '';

  DietAnswer copyWith({Diet? diet, String? other}) =>
      DietAnswer(diet ?? this.diet, other: other ?? this.other);
}

/// The guest's allergies: common allergens plus an optional Other text.
class AllergyAnswer {
  const AllergyAnswer(this.allergens, {this.other = ''});

  factory AllergyAnswer.fromStored(List<String> stored) {
    final chosen = <Allergen>{};
    final rest = <String>[];
    for (final entry in stored.map((s) => s.trim()).where((s) => s.isNotEmpty)) {
      final match =
          Allergen.values.where((a) => _key(a.stored) == _key(entry));
      match.isEmpty ? rest.add(entry) : chosen.add(match.first);
    }
    return AllergyAnswer(chosen, other: rest.join(', '));
  }

  final Set<Allergen> allergens;
  final String other;

  AllergyAnswer toggle(Allergen a) => AllergyAnswer(
      allergens.contains(a) ? ({...allergens}..remove(a)) : {...allergens, a},
      other: other);

  AllergyAnswer withOther(String text) => AllergyAnswer(allergens, other: text);

  List<String> toStored() => [
        for (final a in Allergen.values)
          if (allergens.contains(a)) a.stored,
        ...other.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty),
      ];
}
