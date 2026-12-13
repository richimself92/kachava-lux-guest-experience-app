import 'admin_villa.dart';
import 'catalog_values.dart';

/// One of the three residence configurations of the 8 Kachava Lux villas
/// (backend `VILLA_CATEGORY_PRESETS`): every villa has 3 bedrooms and hosts
/// 6 adults + 2 children under 3. Picking one in the villa form fills its
/// fields; the villa then keeps its own values.
class VillaCategoryPreset {
  const VillaCategoryPreset({
    required this.code,
    required this.name,
    required this.villaCount,
    required this.highlights,
  });

  final String code;
  final String name;
  final int villaCount;
  final LocalizedText highlights;

  int get bedrooms => 3;
  double get bathrooms => 3.5;
  int get areaSqFt => 2560;
  int get maxAdults => 6;
  int get maxChildrenUnder3 => 2;
  int get capacity => maxAdults + maxChildrenUnder3;

  static const LocalizedText _threeBedrooms = LocalizedText(
    en: '3 bedrooms (King master + 2 Queen suites), 3.5 bathrooms, '
        'TV room, 2,560 sq ft.',
    es: '3 recámaras (principal King + 2 suites Queen), 3.5 baños, '
        'sala de TV, 2,560 ft².',
  );

  static const List<VillaCategoryPreset> all = [
    VillaCategoryPreset(
        code: 'KAAN', name: 'Ka’an', villaCount: 2, highlights: _threeBedrooms),
    VillaCategoryPreset(
      code: 'KUHUL',
      name: 'K’uhul',
      villaCount: 2,
      highlights: LocalizedText(
        en: 'Divine: Santo Tomás marble floors, bespoke carpentry and natural '
            'stone. 3 bedrooms (King master + 2 Queen suites), 3.5 bathrooms, '
            'TV room, 2,560 sq ft.',
        es: 'Divina: pisos de mármol Santo Tomás, carpintería a la medida y '
            'piedra natural. 3 recámaras (principal King + 2 suites Queen), '
            '3.5 baños, sala de TV, 2,560 ft².',
      ),
    ),
    VillaCategoryPreset(
        code: 'NAAY', name: 'Náay', villaCount: 4, highlights: _threeBedrooms),
  ];

  static VillaCategoryPreset? of(String code) =>
      all.where((p) => p.code == code).firstOrNull;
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
