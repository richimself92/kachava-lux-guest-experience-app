import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/reservation_source_strings.dart';
import '../../../domain/stay_package.dart';
import '../../components/components.dart';
import '../ops_fields.dart';

/// "Included in this stay": each entitlement with its usage ("1 of 4
/// used"). When [editable], staff can change a quantity for this stay only;
/// [onOverride] gets the whole list once anything differs (null otherwise).
class StayInclusionsSection extends StatefulWidget {
  const StayInclusionsSection({
    super.key,
    required this.entitlements,
    required this.editable,
    required this.onOverride,
    required this.isEs,
  });

  final List<PackageEntitlement> entitlements;
  final bool editable;
  final ValueChanged<List<EntitlementOverride>?> onOverride;
  final bool isEs;

  static const int maxQuantity = 60;

  @override
  State<StayInclusionsSection> createState() => _StayInclusionsSectionState();
}

class _StayInclusionsSectionState extends State<StayInclusionsSection> {
  late final List<int> _quantities = [
    for (final e in widget.entitlements) e.includedQuantity
  ];

  ReservationSourceStrings get _s => ReservationSourceStrings(widget.isEs);

  void _changed(int index, String text) {
    final value = (int.tryParse(text.trim()) ??
            widget.entitlements[index].includedQuantity)
        .clamp(0, StayInclusionsSection.maxQuantity);
    _quantities[index] = value;
    final list = widget.entitlements;
    final differs = [
      for (var i = 0; i < list.length; i++)
        _quantities[i] != list[i].includedQuantity
    ].any((d) => d);
    widget.onOverride(differs
        ? [for (var i = 0; i < list.length; i++) list[i].withQuantity(_quantities[i])]
        : null);
  }

  String _name(PackageEntitlement e) =>
      e.serviceName?.of(isEs: widget.isEs) ?? e.serviceId;

  static String keyOf(PackageEntitlement e) =>
      'stay-inclusion-${e.serviceId}${e.itemId == null ? '' : '-${e.itemId}'}';

  @override
  Widget build(BuildContext context) {
    final list = widget.entitlements;
    return Column(
      key: const Key('reservation-package'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(child: Text(_s.stayInclusions)),
          InfoTooltip(_s.stayInclusionsInfo),
        ]),
        if (list.isEmpty) Text(_s.nothingIncluded),
        for (var i = 0; i < list.length; i++) _row(i, list[i]),
      ],
    );
  }

  Widget _row(int index, PackageEntitlement e) {
    final usage = FactRow(
        label: _name(e), value: _s.usage(e.usedQuantity, e.includedQuantity));
    if (!widget.editable) return usage;
    return Row(children: [
      Expanded(child: usage),
      SizedBox(
        width: 88,
        child: TextFormField(
          key: Key(keyOf(e)),
          initialValue: '${e.includedQuantity}',
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(isDense: true),
          onChanged: (v) => _changed(index, v),
        ),
      ),
    ]);
  }
}
