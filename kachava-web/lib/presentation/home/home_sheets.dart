import 'package:flutter/material.dart';

import '../../core/i18n/home_l10n.dart';
import '../../core/i18n/l10n.dart';
import '../../core/platform/link_opener.dart';
import '../../core/platform/phone_dialer.dart' show telUri;
import '../../core/theme/kachava_colors.dart';
import '../../core/theme/kachava_theme.dart';
import '../../domain/catalog.dart';
import '../../domain/portal_content.dart';

/// Bottom sheet with a serif title over scrollable content (Esc / swipe
/// closes it).
Future<void> showHomeSheet(BuildContext context,
    {required String sheetKey,
    required String title,
    required List<Widget> children}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    sheetAnimationStyle: KachavaTheme.sheetMotion,
    builder: (ctx) => ConstrainedBox(
      constraints:
          BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.85),
      child: ListView(
        key: Key(sheetKey),
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          Text(title, style: KachavaTheme.display(20)),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    ),
  );
}

/// Address, coordinates and the external map link.
Future<void> showMapSheet(
    BuildContext context, L10n l10n, PortalContent portal, LinkOpener links) {
  final address = l10n.text(portal.mapAddress);
  final mapUri = Uri.tryParse(portal.mapUrl);
  return showHomeSheet(context,
      sheetKey: 'map-sheet',
      title: l10n.mapDirections,
      children: [
        if (address.isNotEmpty)
          Text(address, style: const TextStyle(fontSize: 16, height: 1.5)),
        if (portal.coordinatesLabel.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(portal.coordinatesLabel,
                style: const TextStyle(
                    fontSize: 14,
                    color: KachavaColors.muted,
                    fontFeatures: KachavaTheme.tabular)),
          ),
        if (portal.mapUrl.isNotEmpty && mapUri != null)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: FilledButton.icon(
              key: const Key('map-open'),
              onPressed: () => links.open(mapUri),
              icon: const Icon(Icons.map_outlined, size: 20),
              label: Text(l10n.openMap),
            ),
          ),
      ]);
}

/// Check-in instructions, villa information, house rules, frequent
/// questions and emergency numbers (only the sections the resort wrote).
Future<void> showDirectorySheet(
    BuildContext context, L10n l10n, PortalContent portal, LinkOpener links) {
  final sections = [
    (l10n.checkInInstructions, portal.checkInInstructions),
    (l10n.villaInformation, portal.villaInformation),
    (l10n.houseRules, portal.houseRules),
  ].where((s) => !s.$2.isEmpty);
  return showHomeSheet(context,
      sheetKey: 'directory-sheet',
      title: l10n.directory,
      children: [
        for (final (title, body) in sections) _section(l10n, title, body),
        if (portal.faq.isNotEmpty) _faq(l10n, portal),
        if (portal.emergencyContacts.isNotEmpty)
          _emergency(l10n, portal, links),
      ]);
}

/// Questions closed; a tap opens the answer.
Widget _faq(L10n l10n, PortalContent portal) => _ruled(
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(l10n.frequentQuestions, style: KachavaTheme.display(17)),
        for (final e in portal.faq)
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(bottom: 10),
            expandedAlignment: Alignment.centerLeft,
            shape: const Border(),
            collapsedShape: const Border(),
            title: Text(l10n.text(e.question),
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
            children: [
              Text(l10n.text(e.answer),
                  style: const TextStyle(fontSize: 15, height: 1.5)),
            ],
          ),
      ]),
    );

/// Each number calls on tap.
Widget _emergency(L10n l10n, PortalContent portal, LinkOpener links) =>
    _ruled(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(l10n.emergencyNumbers, style: KachavaTheme.display(17)),
      for (final (i, c) in portal.emergencyContacts.indexed)
        ListTile(
          key: Key('emergency-$i'),
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.text(c.label)),
          subtitle: Text(c.phone,
              style: const TextStyle(fontFeatures: KachavaTheme.tabular)),
          trailing: const Icon(Icons.call_outlined, color: KachavaColors.brand),
          onTap: () => links.open(telUri(c.phone)),
        ),
    ]));

Widget _ruled(Widget child) => Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: KachavaColors.lineStrong)),
      ),
      child: child,
    );

Widget _section(L10n l10n, String title, LocalizedText body) => Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: KachavaColors.lineStrong)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: KachavaTheme.display(17)),
        const SizedBox(height: 6),
        Text(l10n.text(body),
            style: const TextStyle(fontSize: 15, height: 1.5)),
      ]),
    );
