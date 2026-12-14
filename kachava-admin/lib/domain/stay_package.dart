import 'catalog_values.dart';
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

/// Where a stay's reservation came from (backend `RESERVATION_SOURCES`,
/// ADR-015): it decides what the stay includes.
enum ReservationSource {
  ota('OTA'),
  marketingAgency('MARKETING_AGENCY'),
  directStandard('DIRECT_STANDARD'),
  directVpo('DIRECT_VPO');

  const ReservationSource(this.wire);

  final String wire;

  /// Unknown or missing values read as [directStandard] (older stays).
  static ReservationSource parse(Object? value) =>
      values.firstWhere((s) => s.wire == value, orElse: () => directStandard);
}

/// The OTA of an [ReservationSource.ota] stay.
enum OtaChannel {
  airbnb('AIRBNB'),
  bookingCom('BOOKING_COM'),
  expedia('EXPEDIA'),
  otherOta('OTHER_OTA');

  const OtaChannel(this.wire);

  final String wire;

  static OtaChannel? tryParse(Object? value) =>
      values.where((c) => c.wire == value).firstOrNull;
}

/// A stay's source; [needsReview] flags a Cloudbeds source that could not
/// be mapped, [setByStaff] that the sync no longer changes it.
class StaySource {
  const StaySource({
    this.source = ReservationSource.directStandard,
    this.otaChannel,
    this.agencyName,
    this.needsReview = false,
    this.setByStaff = false,
  });

  factory StaySource.fromJson(Object? json) {
    if (json is! Map) return const StaySource();
    final map = Map<String, dynamic>.from(json);
    return StaySource(
      source: ReservationSource.parse(map['source']),
      otaChannel: OtaChannel.tryParse(map['otaChannel']),
      agencyName: JsonRead.textOrNull(map, 'agencyName'),
      needsReview: JsonRead.flag(map, 'needsReview'),
      setByStaff: JsonRead.flag(map, 'setByStaff'),
    );
  }

  final ReservationSource source;
  final OtaChannel? otaChannel;
  final String? agencyName;
  final bool needsReview;
  final bool setByStaff;
}

/// Staff-set list of what one stay includes (`PATCH /admin/stays/:id`
/// `packageEntitlements`); usage of the same service is kept.
class EntitlementOverride {
  const EntitlementOverride({
    required this.serviceId,
    required this.includedQuantity,
    this.itemId,
    this.choiceGroup,
    this.choiceOption,
  });

  final String serviceId;
  final int includedQuantity;
  final String? itemId;
  final String? choiceGroup;
  final String? choiceOption;

  Map<String, dynamic> toJson() => {
        'serviceId': serviceId,
        'itemId': itemId,
        'includedQuantity': includedQuantity,
        'choiceGroup': choiceGroup,
        'choiceOption': choiceOption,
      };
}

/// Staff-set on a catalog service: stays from [source] include it
/// [quantity] times (per night when [perNight]; transport counts round
/// trips), optionally only [itemId], optionally as one [choiceOption] of a
/// [choiceGroup] (alternatives such as golf OR massages).
class PackageInclusion {
  const PackageInclusion({
    required this.source,
    this.quantity = 1,
    this.perNight = false,
    this.choiceGroup,
    this.choiceOption,
    this.itemId,
  });

  factory PackageInclusion.fromJson(Map<String, dynamic> json) =>
      PackageInclusion(
        source: ReservationSource.parse(json['source']),
        quantity: JsonRead.intOrNull(json, 'quantity') ?? 1,
        perNight: JsonRead.flag(json, 'perNight'),
        choiceGroup: JsonRead.textOrNull(json, 'choiceGroup'),
        choiceOption: JsonRead.textOrNull(json, 'choiceOption'),
        itemId: JsonRead.textOrNull(json, 'itemId'),
      );

  static const int maxQuantity = 30;

  final ReservationSource source;
  final int quantity;
  final bool perNight;
  final String? choiceGroup;
  final String? choiceOption;
  final String? itemId;

  static List<PackageInclusion> listFrom(Map<String, dynamic> json) => [
        for (final raw in JsonRead.objects(json, 'packageInclusions'))
          PackageInclusion.fromJson(raw),
      ];

  /// Units [source] includes (its first inclusion; 0 = an extra charge).
  static int quantityFor(
          List<PackageInclusion> list, ReservationSource source) =>
      list.where((i) => i.source == source).firstOrNull?.quantity ?? 0;

  /// One cell of the Source inclusions matrix: 0 removes [source], another
  /// quantity updates its first inclusion, or adds one shaped like the
  /// service's other inclusions (per night, choice group, item).
  static List<PackageInclusion> withSourceQuantity(
      List<PackageInclusion> list, ReservationSource source, int quantity) {
    if (quantity <= 0) return [for (final i in list) if (i.source != source) i];
    final index = list.indexWhere((i) => i.source == source);
    if (index >= 0) {
      return [...list]..[index] = list[index]._with(source, quantity);
    }
    final shape = list.firstOrNull ?? PackageInclusion(source: source);
    return [...list, shape._with(source, quantity)];
  }

  PackageInclusion _with(ReservationSource s, int q) => PackageInclusion(
        source: s,
        quantity: q.clamp(1, maxQuantity),
        perNight: perNight,
        choiceGroup: choiceGroup,
        choiceOption: choiceOption,
        itemId: itemId,
      );

  Map<String, dynamic> toJson() => {
        'source': source.wire,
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
    this.choiceOption,
    this.serviceName,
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
      choiceOption: JsonRead.textOrNull(json, 'choiceOption'),
      serviceName: json['serviceName'] is Map
          ? LocalizedText.fromJson(json['serviceName'])
          : null,
    );
  }

  final String serviceId;
  final String? itemId;
  final int includedQuantity;
  final int usedQuantity;

  /// Server-computed (a used choice-group option empties the others).
  final int remainingQuantity;
  final String? choiceGroup;
  final String? choiceOption;

  /// Catalog name (stay detail only); `null` for a deleted service.
  final LocalizedText? serviceName;

  /// This entitlement with another included quantity (staff override).
  EntitlementOverride withQuantity(int quantity) => EntitlementOverride(
        serviceId: serviceId,
        includedQuantity: quantity,
        itemId: itemId,
        choiceGroup: choiceGroup,
        choiceOption: choiceOption,
      );

  static List<PackageEntitlement> listFrom(Map<String, dynamic> json) => [
        for (final raw in JsonRead.objects(json, 'packageEntitlements'))
          PackageEntitlement.fromJson(raw),
      ];
}
