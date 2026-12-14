import 'json_read.dart';

/// ADR-015: how the portal presents the stay. PACKAGE stays (VPO) lead with
/// their package itinerary; À LA CARTE stays lead with the villa essentials.
enum ExperienceMode {
  package,
  aLaCarte;

  /// [raw] from the stay view; stays from before ADR-015 derive it from
  /// whether their rate plan is the package.
  static ExperienceMode parse(Object? raw, {required bool packagePlan}) =>
      switch (asString(raw)) {
        'PACKAGE' => package,
        'A_LA_CARTE' => aLaCarte,
        _ => packagePlan ? package : aLaCarte,
      };
}

/// What the stay includes of one catalog service (or one of its items),
/// as the server counts it: booking it uses units, cancelling returns them.
/// Entitlements sharing a [choiceGroup] are alternatives (e.g. 2 spa
/// treatments of any kind OR 2 rounds of golf); [choiceOption] names each.
class StayEntitlement {
  const StayEntitlement({
    required this.serviceId,
    this.itemId,
    this.includedQuantity = 0,
    this.usedQuantity = 0,
    this.remainingQuantity = 0,
    this.choiceGroup,
    this.choiceOption,
  });

  factory StayEntitlement.fromJson(Json json) => StayEntitlement(
        serviceId: asString(json['serviceId']),
        itemId: asStringOrNull(json['itemId']),
        includedQuantity: asInt(json['includedQuantity']) ?? 0,
        usedQuantity: asInt(json['usedQuantity']) ?? 0,
        remainingQuantity: asInt(json['remainingQuantity']) ?? 0,
        choiceGroup: asStringOrNull(json['choiceGroup']),
        choiceOption: asStringOrNull(json['choiceOption']),
      );

  final String serviceId;
  final String? itemId;
  final int includedQuantity;
  final int usedQuantity;
  final int remainingQuantity;
  final String? choiceGroup;
  final String? choiceOption;
}

/// Where an included service stands for the guest.
enum IncludedStatus { toSchedule, scheduled, enjoyed }

/// One row of what the stay includes: a service, or a choice between
/// [options] (each the service ids of one alternative).
class IncludedService {
  const IncludedService({
    required this.options,
    required this.includedQuantity,
    required this.remainingQuantity,
    required this.status,
  });

  final List<List<String>> options;
  final int includedQuantity;
  final int remainingQuantity;
  final IncludedStatus status;

  bool get isChoice => options.length > 1;

  /// Every service of the row, in order.
  List<String> get serviceIds => [for (final o in options) ...o];

  /// The row's first service (its key and, when alone, what it opens).
  String get serviceId => serviceIds.first;
}

/// One row per service or choice group, in the server's order.
/// [openServiceIds] are the services with a booking still in progress.
List<IncludedService> includedServicesOf(
    List<StayEntitlement> entitlements, Set<String> openServiceIds) {
  final rows = <String, List<StayEntitlement>>{};
  for (final e in entitlements) {
    if (e.serviceId.isEmpty || e.includedQuantity <= 0) continue;
    final key =
        e.choiceGroup == null ? 's:${e.serviceId}' : 'g:${e.choiceGroup}';
    rows.putIfAbsent(key, () => []).add(e);
  }
  return [
    for (final MapEntry(:key, :value) in rows.entries)
      key.startsWith('g:')
          ? _choice(value, openServiceIds)
          : _single(value, openServiceIds),
  ];
}

IncludedService _single(List<StayEntitlement> list, Set<String> open) {
  final id = list.first.serviceId;
  return _row([
    [id]
  ], list.fold(0, (sum, e) => sum + e.includedQuantity),
      list.fold(0, (sum, e) => sum + e.remainingQuantity), open);
}

/// Alternatives share their units: the server already counts what each
/// option has left (nothing, for the options not chosen).
IncludedService _choice(List<StayEntitlement> list, Set<String> open) {
  final byOption = <String, List<String>>{};
  for (final e in list) {
    final ids = byOption.putIfAbsent(e.choiceOption ?? e.serviceId, () => []);
    if (!ids.contains(e.serviceId)) ids.add(e.serviceId);
  }
  final used = list.where((e) => e.usedQuantity > 0);
  final counted = used.isEmpty ? list : used;
  return _row(
      byOption.values.toList(),
      counted.fold(
          0, (m, e) => e.includedQuantity > m ? e.includedQuantity : m),
      list.fold(0, (m, e) => e.remainingQuantity > m ? e.remainingQuantity : m),
      open);
}

IncludedService _row(
    List<List<String>> options, int included, int remaining, Set<String> open) {
  final scheduled = options.any((o) => o.any(open.contains));
  return IncludedService(
    options: options,
    includedQuantity: included,
    remainingQuantity: remaining,
    status: scheduled
        ? IncludedStatus.scheduled
        : remaining > 0
            ? IncludedStatus.toSchedule
            : IncludedStatus.enjoyed,
  );
}
