import 'admin_villa.dart';
import 'catalog_values.dart';

/// One of the three official categories of the 8 Kachava Lux villas, as in
/// Cloudbeds (backend `VILLA_CATEGORY_PRESETS`): 2 K’uhul, 4 Náay, 2 Ka’an.
/// Picking one in the villa form fills its fields and stores the category
/// name; the villa then keeps its own values. The old Ka’an VIP / Náay VIP
/// categories are retired: villas stored with them simply have no preset.
class VillaCategoryPreset {
  const VillaCategoryPreset({
    required this.code,
    required this.name,
    required this.aliases,
    required this.villaCount,
    required this.highlights,
  });

  final String code;

  /// The category name staff and guests see (`Villa K’uhul — Divine`).
  final String name;

  /// Short names also recognized (`K’uhul`, `Kuhul`).
  final List<String> aliases;
  final int villaCount;
  final LocalizedText highlights;

  int get bedrooms => 3;
  int get maxAdults => 6;
  double get bathrooms => 3.5;
  int get areaSqFt => 2560;
  int get maxChildrenUnder3 => 2;
  int get capacity => maxAdults + maxChildrenUnder3;

  static const String _threeEn = '3 bedrooms (King master + 2 Queen suites), '
      '3.5 bathrooms, TV room, 2,560 sq ft.';
  static const String _threeEs = '3 recámaras (principal King + 2 suites '
      'Queen), 3.5 baños, sala de TV, 2,560 ft².';

  static const List<VillaCategoryPreset> all = [
    VillaCategoryPreset(
      code: 'KUHUL',
      name: 'Villa K’uhul — Divine',
      aliases: ['K’uhul', 'Kuhul'],
      villaCount: 2,
      highlights: LocalizedText(
        en: 'Divine: Santo Tomás marble floors, bespoke carpentry and natural '
            'stone. $_threeEn',
        es: 'Divina: pisos de mármol Santo Tomás, carpintería a la medida y '
            'piedra natural. $_threeEs',
      ),
    ),
    VillaCategoryPreset(
      code: 'NAAY',
      name: 'Villa Náay — Dream',
      aliases: ['Náay', 'Naay'],
      villaCount: 4,
      highlights: LocalizedText(
        en: 'Dream: private pool, jacuzzi and rooftop grill. $_threeEn',
        es: 'Sueño: alberca privada, jacuzzi y asador en la azotea. $_threeEs',
      ),
    ),
    VillaCategoryPreset(
      code: 'KAAN',
      name: 'Villa Ka’an — Heaven',
      aliases: ['Ka’an', 'Kaan'],
      villaCount: 2,
      highlights: LocalizedText(
        en: 'Heaven: private pool, jacuzzi and rooftop grill. $_threeEn',
        es: 'Cielo: alberca privada, jacuzzi y asador en la azotea. $_threeEs',
      ),
    ),
  ];

  /// Accents, apostrophes (' ’ ‘ ´ ` ʼ), dashes and spaces ignored.
  static String key(String value) {
    const accents = {
      'á': 'a',
      'à': 'a',
      'ä': 'a',
      'â': 'a',
      'é': 'e',
      'è': 'e',
      'ë': 'e',
      'ê': 'e',
      'í': 'i',
      'ì': 'i',
      'ï': 'i',
      'î': 'i',
      'ó': 'o',
      'ò': 'o',
      'ö': 'o',
      'ô': 'o',
      'ú': 'u',
      'ù': 'u',
      'ü': 'u',
      'û': 'u',
      'ñ': 'n',
    };
    final lower = value.toLowerCase();
    final plain = StringBuffer();
    for (final ch in lower.split('')) {
      plain.write(accents[ch] ?? ch);
    }
    return plain.toString().replaceAll(RegExp(r'[^a-z0-9]'), '');
  }

  /// The preset of a category code (`KUHUL`) or name, or null.
  static VillaCategoryPreset? of(String category) {
    final k = key(category);
    if (k.isEmpty) return null;
    return all
        .where((p) => [p.code, p.name, ...p.aliases].any((n) => key(n) == k))
        .firstOrNull;
  }
}

/// Which limit a party breaks ([max] is that limit).
enum OccupancyLimit { noAdult, adults, childrenUnder3, total }

typedef OccupancyIssue = ({OccupancyLimit kind, int max});

/// Mirrors the backend `occupancyProblems`: the adult / infant split when the
/// villa has it, otherwise its total capacity; `null` when the party fits.
OccupancyIssue? occupancyIssue(AdminVilla villa,
    {required int adults, required int childrenUnder3}) {
  if (adults < 1) return (kind: OccupancyLimit.noAdult, max: 1);
  final maxAdults = villa.maxAdults;
  final maxInfants = villa.maxChildrenUnder3;
  if (maxAdults == null || maxInfants == null) {
    final capacity = villa.capacity;
    return capacity != null && adults + childrenUnder3 > capacity
        ? (kind: OccupancyLimit.total, max: capacity)
        : null;
  }
  if (adults > maxAdults) return (kind: OccupancyLimit.adults, max: maxAdults);
  return childrenUnder3 > maxInfants
      ? (kind: OccupancyLimit.childrenUnder3, max: maxInfants)
      : null;
}
