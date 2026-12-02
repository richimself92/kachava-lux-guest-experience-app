import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/service_catalog_strings.dart';
import '../../domain/admin_catalog_repositories.dart';
import '../../domain/admin_service.dart';
import '../../domain/json_draft.dart';
import '../../domain/list_query.dart';
import '../components/components.dart';

/// "Included in package": per rate plan, whether stays of that plan get this
/// service free, how many times (per stay or per night), optionally only one
/// item and as one option of a choice group. Writes `packageInclusions`.
class PackageInclusionFields extends StatefulWidget {
  const PackageInclusionFields({
    super.key,
    required this.draft,
    required this.repository,
    required this.isEs,
  });

  final JsonDraft draft;
  final ServiceCatalogRepository repository;
  final bool isEs;

  @override
  State<PackageInclusionFields> createState() => _PackageInclusionFieldsState();
}

class _PackageInclusionFieldsState extends State<PackageInclusionFields> {
  late final Map<RatePlan, PackageInclusion> _byPlan = {
    for (final i in PackageInclusion.listFrom(widget.draft.json)) i.ratePlan: i
  };
  List<ServiceItem> _items = const [];

  ServiceCatalogStrings get _s => ServiceCatalogStrings(widget.isEs);
  String get _serviceId => (widget.draft.get('id') as String?) ?? '';

  @override
  void initState() {
    super.initState();
    _loadItems();
  }

  /// Items of a saved service (for the "only this item" picker).
  Future<void> _loadItems() async {
    if (_serviceId.isEmpty) return;
    try {
      final page = await widget.repository
          .listItems(_serviceId, const ListQuery(pageSize: 100));
      if (mounted) setState(() => _items = page.items);
    } catch (_) {
      // The picker stays at "Any item".
    }
  }

  void _write() => widget.draft.set('packageInclusions', [
        for (final p in RatePlan.values)
          if (_byPlan[p] case final inclusion?) inclusion.toJson(),
      ]);

  void _update(RatePlan plan, PackageInclusion? next) => setState(() {
        if (next == null) {
          _byPlan.remove(plan);
        } else {
          _byPlan[plan] = next;
        }
        _write();
      });

  static const Object _keep = Object();

  PackageInclusion _copy(RatePlan plan,
      {int? quantity,
      bool? perNight,
      String? group,
      String? option,
      Object? itemId = _keep}) {
    final i = _byPlan[plan]!;
    return PackageInclusion(
      ratePlan: plan,
      quantity: quantity ?? i.quantity,
      perNight: perNight ?? i.perNight,
      choiceGroup: group ?? i.choiceGroup,
      choiceOption: option ?? i.choiceOption,
      itemId: identical(itemId, _keep) ? i.itemId : itemId as String?,
    );
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [for (final plan in RatePlan.values) ..._plan(plan)],
      );

  List<Widget> _plan(RatePlan plan) {
    final inclusion = _byPlan[plan];
    return [
      CheckboxListTile(
        key: Key('svc-package-${plan.wire}'),
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        title: Text(_s.includedIn(plan)),
        value: inclusion != null,
        onChanged: (on) =>
            _update(plan, on == true ? PackageInclusion(ratePlan: plan) : null),
      ),
      if (inclusion != null) ..._details(inclusion),
    ];
  }

  List<Widget> _details(PackageInclusion i) {
    final plan = i.ratePlan;
    final key = 'svc-package-${plan.wire}';
    return [
      AdminTextFormField(
        label: _s.packageQuantity,
        info: _s.packageQuantityTip,
        initialValue: '${i.quantity}',
        fieldKey: Key('$key-quantity'),
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        onChanged: (v) => _update(
            plan,
            _copy(plan,
                quantity: (int.tryParse(v) ?? 1)
                    .clamp(1, PackageInclusion.maxQuantity))),
        isEs: widget.isEs,
      ),
      SwitchListTile(
        key: Key('$key-per-night'),
        contentPadding: EdgeInsets.zero,
        title: Text(_s.perNight),
        value: i.perNight,
        onChanged: (v) => _update(plan, _copy(plan, perNight: v)),
      ),
      ..._choice(i, key),
      _itemPicker(i, key),
    ];
  }

  List<Widget> _choice(PackageInclusion i, String key) => [
        AdminTextFormField(
          label: _s.choiceGroup,
          info: _s.choiceGroupTip,
          initialValue: i.choiceGroup ?? '',
          fieldKey: Key('$key-group'),
          onChanged: (v) => _update(i.ratePlan, _copy(i.ratePlan, group: v)),
          isEs: widget.isEs,
        ),
        AdminTextFormField(
          label: _s.choiceOption,
          info: _s.choiceOptionTip,
          initialValue: i.choiceOption ?? '',
          fieldKey: Key('$key-option'),
          onChanged: (v) => _update(i.ratePlan, _copy(i.ratePlan, option: v)),
          isEs: widget.isEs,
        ),
      ];

  Widget _itemPicker(PackageInclusion i, String key) =>
      AdminDropdownFormField<String>(
        label: _s.onlyItem,
        fieldKey: Key('$key-item'),
        initialValue: i.itemId ?? '',
        choices: [
          AdminChoice('', _s.anyItem),
          for (final item in _items)
            AdminChoice(item.id, item.name.of(isEs: widget.isEs)),
        ],
        onChanged: (v) => _update(i.ratePlan,
            _copy(i.ratePlan, itemId: (v ?? '').isEmpty ? null : v)),
        isEs: widget.isEs,
      );
}
