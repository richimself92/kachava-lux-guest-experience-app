import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/i18n/home_l10n.dart';
import '../../core/i18n/l10n.dart';
import '../../core/platform/link_opener.dart';
import '../../core/theme/kachava_colors.dart';
import '../../domain/stay.dart';
import '../common/widgets.dart';
import 'home_sheets.dart';

/// Quick-access list: release waiver, add-ons, villa Wi-Fi (really copied),
/// map & directions and the villa & guest directory. Rows the resort has not
/// configured stay hidden.
class QuickActions extends StatefulWidget {
  const QuickActions({
    super.key,
    required this.stay,
    required this.l10n,
    required this.links,
    required this.onSignWaiver,
    required this.onOpenServices,
  });

  final GuestStay stay;
  final L10n l10n;
  final LinkOpener links;
  final VoidCallback onSignWaiver;
  final VoidCallback onOpenServices;

  @override
  State<QuickActions> createState() => _QuickActionsState();
}

class _QuickActionsState extends State<QuickActions> {
  bool _wifiShown = false;

  L10n get _l10n => widget.l10n;

  @override
  Widget build(BuildContext context) {
    final stay = widget.stay;
    final flow = stay.checkInFlow;
    final portal = stay.portal;
    final rows = [
      if (flow.requireWaiver)
        _row('action-waiver', Icons.draw_outlined, _l10n.signWaiver,
            flow.waiverSigned ? null : widget.onSignWaiver,
            trailing: flow.waiverSigned ? _l10n.signed : null),
      _row('action-addons', Icons.auto_awesome_outlined, _l10n.addOns,
          widget.onOpenServices),
      if (stay.wifiSsid.isNotEmpty)
        _row('wifi-button', Icons.wifi, _l10n.connectWifi, _copyWifi,
            subtitle: _wifiShown
                ? '${stay.wifiSsid} · ${stay.wifiPassword}'
                : _l10n.tapToCopy),
      if (portal.hasMap)
        _row('action-map', Icons.place_outlined, _l10n.mapDirections,
            () => showMapSheet(context, _l10n, portal, widget.links)),
      if (portal.hasDirectory)
        _row('action-directory', Icons.menu_book_outlined, _l10n.directory,
            () => showDirectorySheet(context, _l10n, portal)),
    ];
    return Column(
      key: const Key('quick-actions'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final row in rows) ...[
          const Divider(height: 1, color: KachavaColors.line),
          row,
        ],
        const Divider(height: 1, color: KachavaColors.line),
      ],
    );
  }

  Widget _row(String key, IconData icon, String title, VoidCallback? onTap,
      {String? subtitle, String? trailing}) {
    return InkWell(
      key: Key(key),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          child: Row(children: [
            Icon(icon, size: 22, color: KachavaColors.brand, weight: 300),
            const SizedBox(width: 14),
            Expanded(child: _texts(title, subtitle)),
            if (trailing != null)
              Text(trailing,
                  style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: KachavaColors.okText))
            else
              const Icon(Icons.chevron_right, color: KachavaColors.muted),
          ]),
        ),
      ),
    );
  }

  Widget _texts(String title, String? subtitle) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(fontSize: 16, color: KachavaColors.ink)),
          if (subtitle != null)
            Text(subtitle,
                style:
                    const TextStyle(fontSize: 14, color: KachavaColors.muted)),
        ],
      );

  Future<void> _copyWifi() async {
    final stay = widget.stay;
    setState(() => _wifiShown = true);
    final value =
        stay.wifiPassword.isNotEmpty ? stay.wifiPassword : stay.wifiSsid;
    try {
      await Clipboard.setData(ClipboardData(text: value));
      if (!mounted) return;
      showPortalToast(context, _l10n.wifiCopied);
    } on PlatformException {
      if (!mounted) return;
      showPortalToast(context, _l10n.copyFailed, error: true);
    }
  }
}
