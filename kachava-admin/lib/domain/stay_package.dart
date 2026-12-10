import 'json_read.dart';

/// Stay rate plans (backend `RATE_PLANS`): STANDARD rate or the VPO package.
enum RatePlan {
  standard('STANDARD'),
  vpo('VPO');

  const RatePlan(this.wire);

  final String wire;

  /// Unknown or missing values read as [standard] (older stays).
  static RatePlan parse(Object? value) =>
      values.firstWhere((p) => p.wire == value, orElse: () => standard);
}

/// Staff-set on a catalog service: stays of [ratePlan] include it
/// [quantity] times (per night when [perNight]; transport counts round
/// trips), optionally only [itemId], optionally as one [choiceOption] of a
/// [choiceGroup] (alternatives such as golf OR massages).
class PackageInclusion {
  const PackageInclusion({
    required this.ratePlan,
    this.quantity = 1,
    this.perNight = false,
    this.choiceGroup,
    this.choiceOption,
    this.itemId,
  });

  factory PackageInclusion.fromJson(Map<String, dynamic> json) =>
      PackageInclusion(
        ratePlan: RatePlan.parse(json['ratePlan']),
        quantity: JsonRead.intOrNull(json, 'quantity') ?? 1,
        perNight: JsonRead.flag(json, 'perNight'),
        choiceGroup: JsonRead.textOrNull(json, 'choiceGroup'),
        choiceOption: JsonRead.textOrNull(json, 'choiceOption'),
        itemId: JsonRead.textOrNull(json, 'itemId'),
      );

  static const int maxQuantity = 30;

  final RatePlan ratePlan;
  final int quantity;
  final bool perNight;
  final String? choiceGroup;
  final String? choiceOption;
  final String? itemId;

  static List<PackageInclusion> listFrom(Map<String, dynamic> json) => [
        for (final raw in JsonRead.objects(json, 'packageInclusions'))
          PackageInclusion.fromJson(raw),
      ];

  Map<String, dynamic> toJson() => {
        'ratePlan': ratePlan.wire,
        'quantity': quantity,
        'perNight': perNight,
        'choiceGroup': _codeOrNull(choiceGroup),
        'choiceOption': _codeOrNull(choiceOption),
        'itemId': itemId,
      };

  static String? _codeOrNull(String? code) {
    final value = code?.trim().toUpperCase() ?? '';
    return value.isEmpty ? null : value;
  }
}

/// What a stay's rate plan includes and how much is used
/// (`StayDetail.packageEntitlements`; transport counts one-way legs).
class PackageEntitlement {
  const PackageEntitlement({
    required this.serviceId,
    required this.includedQuantity,
    required this.usedQuantity,
    required this.remainingQuantity,
    this.itemId,
    this.choiceGroup,
  });

  factory PackageEntitlement.fromJson(Map<String, dynamic> json) {
    final included = JsonRead.intOrNull(json, 'includedQuantity') ?? 0;
    final used = JsonRead.intOrNull(json, 'usedQuantity') ?? 0;
    return PackageEntitlement(
      serviceId: JsonRead.text(json, 'serviceId'),
      itemId: JsonRead.textOrNull(json, 'itemId'),
      includedQuantity: included,
      usedQuantity: used,
      // A shortened stay may have used more than it now includes: never < 0.
      remainingQuantity: JsonRead.intOrNull(json, 'remainingQuantity') ??
          (included - used).clamp(0, included),
      choiceGroup: JsonRead.textOrNull(json, 'choiceGroup'),
    );
  }

  final String serviceId;
  final String? itemId;
  final int includedQuantity;
  final int usedQuantity;

  /// Server-computed (a used choice-group option empties the others).
  final int remainingQuantity;
  final String? choiceGroup;

  static List<PackageEntitlement> listFrom(Map<String, dynamic> json) => [
        for (final raw in JsonRead.objects(json, 'packageEntitlements'))
          PackageEntitlement.fromJson(raw),
      ];
}
