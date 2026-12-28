import 'package:flutter/material.dart';

import '../../application/portal_controller.dart';
import '../../core/i18n/home_l10n.dart';
import '../../core/theme/kachava_colors.dart';
import '../../core/theme/kachava_theme.dart';
import '../../domain/catalog.dart';
import '../../domain/stay.dart';
import '../common/kit.dart';
import '../services/service_detail.dart';
import 'home_sheets.dart';

/// ADR-015: what the stay includes, one row per catalog service with where
/// it stands. Package stays see it first as "Your package"
/// (`package-itinerary`); à la carte stays see it after the villa essentials
/// as "Included in your stay" (`stay-included`). Hidden when nothing is
/// included or the catalog has not loaded.
class IncludedSection extends StatelessWidget {
  const IncludedSection(
      {super.key,
      required this.controller,
      required this.onOpenServices,
      this.onOpenSection});

  final PortalController controller;

  /// Opens the Services tab (rows that span several services).
  final VoidCallback onOpenServices;

  /// Opens the Services tab on one section (an option of several services).
  final ValueChanged<String>? onOpenSection;

  @override
  Widget build(BuildContext context) {
    final stay = controller.stay!;
    final rows = [
      for (final included in controller.includedServices)
        if (_optionLabels(included) case final labels when labels.isNotEmpty)
          _row(context, included, labels),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    final l10n = controller.l10n;
    return Column(
      key: Key(stay.isPackage ? 'package-itinerary' : 'stay-included'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KlLabel(stay.isPackage ? l10n.yourPackage : l10n.includedInYourStay),
        const SizedBox(height: 8),
        _twoColumns(rows),
        const Divider(height: 1, color: KachavaColors.lineStrong),
      ],
    );
  }

  /// Compact: two items per line, so a long package stays short.
  static Widget _twoColumns(List<Widget> rows) => LayoutBuilder(
        builder: (context, box) {
          const gap = 16.0;
          final width = (box.maxWidth - gap) / 2;
          return Wrap(spacing: gap, children: [
            for (final row in rows) SizedBox(width: width, child: row),
          ]);
        },
      );

  CatalogService? _serviceOf(String id) {
    for (final s in controller.catalog) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// One name per option: the service's own, or the section the option's
  /// services share (e.g. any wellness treatment); repeated names once.
  List<String> _optionLabels(IncludedService included) {
    final labels = <String>[];
    for (final option in included.options) {
      final label = _optionLabel(option);
      if (label != null && !labels.contains(label)) labels.add(label);
    }
    return labels;
  }

  String? _optionLabel(List<String> option) {
    final l10n = controller.l10n;
    final services = option.map(_serviceOf).whereType<CatalogService>();
    if (services.isEmpty) return null;
    final sections = services.map((s) => s.section).toSet();
    return services.length == 1 || sections.length > 1
        ? services.map((s) => l10n.text(s.name)).join(' · ')
        : l10n.section(sections.single);
  }

  /// A choice asks which option first; one service opens its detail.
  void _open(BuildContext context, IncludedService included) {
    if (included.isChoice) return _chooseOption(context, included);
    _openOption(context, included.serviceIds);
  }

  /// One service opens its detail, a section of them opens that section.
  void _openOption(BuildContext context, List<String> option) {
    final services =
        option.toSet().map(_serviceOf).whereType<CatalogService>().toList();
    if (services.length == 1) {
      showServiceDetail(context, controller, services.single);
      return;
    }
    final sections = services.map((s) => s.section).toSet();
    final openSection = onOpenSection;
    if (sections.length == 1 && openSection != null) {
      return openSection(sections.single);
    }
    onOpenServices();
  }

  /// "A or B": one line per option, each opening what it names.
  void _chooseOption(BuildContext context, IncludedService included) {
    final l10n = controller.l10n;
    showHomeSheet(context,
        sheetKey: 'included-options',
        title: l10n.eitherOf(_optionLabels(included)),
        children: [
          for (final option in included.options)
            if (_optionLabel(option) case final label?)
              ListTile(
                key: Key('included-option-${option.first}'),
                contentPadding: EdgeInsets.zero,
                title: Text(label, style: KachavaTheme.display(17)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(context).pop();
                  _openOption(context, option);
                },
              ),
        ]);
  }

  /// Name(s), units left and "choose one" when it applies, its status.
  Widget _row(
      BuildContext context, IncludedService included, List<String> labels) {
    final l10n = controller.l10n;
    final detail = [
      if (included.includedQuantity > 1)
        l10n.unitsLeft(included.remainingQuantity, included.includedQuantity),
      if (included.isChoice) l10n.chooseOne,
    ].join(' · ');
    return InkWell(
      key: Key('included-${included.serviceId}'),
      onTap: () => _open(context, included),
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: KachavaColors.line)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l10n.eitherOf(labels),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: KachavaTheme.display(15)),
          Wrap(spacing: 6, children: [
            if (detail.isNotEmpty)
              Text(detail,
                  style: const TextStyle(
                      fontSize: 13,
                      color: KachavaColors.muted,
                      fontFeatures: KachavaTheme.tabular)),
            _status(included),
          ]),
        ]),
      ),
    );
  }

  /// To schedule in the brand brown, scheduled in ink, enjoyed muted.
  Widget _status(IncludedService included) {
    final l10n = controller.l10n;
    final (label, color) = switch (included.status) {
      IncludedStatus.toSchedule => (l10n.toSchedule, KachavaColors.brand),
      IncludedStatus.scheduled => (l10n.scheduled, KachavaColors.ink),
      IncludedStatus.enjoyed => (l10n.enjoyed, KachavaColors.muted),
    };
    return Text(label,
        key: Key('included-status-${included.serviceId}'),
        style: TextStyle(fontSize: 13, color: color));
  }
}
