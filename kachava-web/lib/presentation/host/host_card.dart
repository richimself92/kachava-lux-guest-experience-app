import 'package:flutter/material.dart';

import '../../core/i18n/l10n.dart';
import '../../core/platform/link_opener.dart';
import '../../core/platform/phone_dialer.dart' show telUri;
import '../../core/theme/kachava_colors.dart';
import '../../core/theme/kachava_theme.dart';
import '../../domain/portal_content.dart';

/// Who answers the guest (Edgar, item 5): the Resort Host's name and photo,
/// when they answer, how soon, and a call for what cannot wait. Lines the
/// resort has not configured stay hidden.
class HostCard extends StatelessWidget {
  const HostCard({
    super.key,
    required this.l10n,
    required this.hostName,
    required this.avatarUrl,
    required this.portal,
    required this.links,
  });

  final L10n l10n;

  /// The assigned host; empty reads "Resort Host".
  final String hostName;
  final String avatarUrl;
  final PortalContent portal;
  final LinkOpener links;

  @override
  Widget build(BuildContext context) {
    final hours = portal.hostHours;
    final reply = l10n.text(portal.contacts.responseTime);
    final urgent = portal.contacts.urgentPhone;
    return Column(
      key: const Key('host-card'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          _avatar(),
          const SizedBox(width: 12),
          Expanded(child: _names()),
        ]),
        if (hours != null) _line(l10n.hostAvailable(hours.$1, hours.$2)),
        if (reply.isNotEmpty) _line(reply),
        if (urgent.isNotEmpty) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            key: const Key('host-urgent'),
            onPressed: () => links.open(telUri(urgent)),
            icon: const Icon(Icons.call_outlined, size: 18),
            label: Text(l10n.urgentCall),
          ),
        ],
      ],
    );
  }

  Widget _avatar() => CircleAvatar(
        radius: 24,
        backgroundColor: KachavaColors.wash,
        foregroundImage: avatarUrl.isEmpty ? null : NetworkImage(avatarUrl),
        child: const Icon(Icons.person_outline, color: KachavaColors.muted),
      );

  Widget _names() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(hostName.isEmpty ? l10n.resortHost : hostName,
              style: KachavaTheme.display(20)),
          if (hostName.isNotEmpty)
            Text(l10n.resortHost,
                style:
                    const TextStyle(fontSize: 14, color: KachavaColors.muted)),
        ],
      );

  Widget _line(String text) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(text,
            style: const TextStyle(fontSize: 15, color: KachavaColors.muted)),
      );
}
