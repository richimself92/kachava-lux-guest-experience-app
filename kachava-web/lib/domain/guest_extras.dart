import 'json_read.dart';
import 'resort_clock.dart';

/// 1.2 Preferences: what the guest is celebrating and whether they travel
/// with pets (`PATCH /stays/:uuid/personalization`). The server enforces the
/// resort's pet policy.
enum CelebrationType {
  none('NONE'),
  birthday('BIRTHDAY'),
  anniversary('ANNIVERSARY'),
  honeymoon('HONEYMOON'),
  proposal('PROPOSAL'),
  other('OTHER');

  const CelebrationType(this.wire);
  final String wire;

  static CelebrationType? parse(Object? raw) =>
      values.where((t) => t.wire == raw).firstOrNull;
}

class CelebrationDraft {
  CelebrationType? type;
  DateTime? date;
  String honoree = '';
  String note = '';

  bool get isComplete => type != null;

  static CelebrationDraft fromJson(Object? raw) {
    final json = asJson(raw);
    final date = DateTime.tryParse(asString(json['date']));
    return CelebrationDraft()
      ..type = CelebrationType.parse(json['type'])
      ..date =
          date == null ? null : DateTime.utc(date.year, date.month, date.day)
      ..honoree = asString(json['honoree'])
      ..note = asString(json['note']);
  }

  Json toJson() => {
        'celebration': {
          'type': type!.wire,
          if (type != CelebrationType.none) ...{
            'date': date == null ? null : ResortClock.isoDay(date!),
            'honoree': honoree.trim(),
            'note': note.trim(),
          },
        }
      };
}

enum PetSpecies {
  dog('DOG'),
  cat('CAT'),
  other('OTHER');

  const PetSpecies(this.wire);
  final String wire;

  static PetSpecies parse(Object? raw) =>
      values.firstWhere((s) => s.wire == raw, orElse: () => dog);

  /// What guests can pick: dogs and other pets (cats are not accepted);
  /// [cat] stays only to read older answers.
  static const List<PetSpecies> offered = [dog, other];
}

class PetDraft {
  PetSpecies species = PetSpecies.dog;
  String name = '';
  double? weightLbs;

  bool get isComplete =>
      name.trim().isNotEmpty && weightLbs != null && weightLbs! > 0;
}

/// The resort's pet limit, as published to the guest (null = no limit set).
class PetPolicy {
  const PetPolicy({required this.maxPets, required this.maxCombinedLbs});

  static PetPolicy? fromJson(Object? raw) {
    final json = asJson(raw);
    final max = asInt(json['maxPets']);
    final lbs = (json['maxCombinedLbs'] as num?)?.toDouble();
    if (max == null || lbs == null) return null;
    return PetPolicy(maxPets: max, maxCombinedLbs: lbs);
  }

  final int maxPets;
  final double maxCombinedLbs;

  @override
  bool operator ==(Object other) =>
      other is PetPolicy &&
      other.maxPets == maxPets &&
      other.maxCombinedLbs == maxCombinedLbs;

  @override
  int get hashCode => Object.hash(maxPets, maxCombinedLbs);
}

class PetsDraft {
  /// null until the guest answers "Traveling with pets?".
  bool? travelling;
  List<PetDraft> pets = [];
  String note = '';

  double get combinedLbs =>
      pets.fold(0, (sum, p) => sum + (p.weightLbs ?? 0));

  /// Within the resort's limit (always true without a policy).
  bool fits(PetPolicy? policy) =>
      policy == null ||
      travelling != true ||
      (pets.length <= policy.maxPets &&
          combinedLbs <= policy.maxCombinedLbs);

  bool get isComplete =>
      travelling == false ||
      (travelling == true &&
          pets.isNotEmpty &&
          pets.every((p) => p.isComplete));

  static PetsDraft fromJson(Object? raw) {
    final json = asJson(raw);
    return PetsDraft()
      ..travelling =
          json['travelling'] is bool ? json['travelling'] as bool : null
      ..pets = [
        for (final p in asJsonList(json['pets']))
          PetDraft()
            ..species = PetSpecies.parse(p['species'])
            ..name = asString(p['name'])
            ..weightLbs = (p['weightLbs'] as num?)?.toDouble()
      ]
      ..note = asString(json['note']);
  }

  Json toJson() => {
        'pets': {
          'travelling': travelling == true,
          if (travelling == true) ...{
            'pets': [
              for (final p in pets)
                {
                  'species': p.species.wire,
                  'name': p.name.trim(),
                  'weightLbs': p.weightLbs,
                }
            ],
            'note': note.trim(),
          },
        }
      };
}
