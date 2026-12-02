import 'package:flutter/material.dart';

import '../../core/i18n/home_l10n.dart';
import '../../core/i18n/l10n.dart';
import '../../core/platform/link_opener.dart';
import '../../core/platform/phone_dialer.dart' show telUri;
import '../../core/theme/kachava_colors.dart';
import '../../core/theme/kachava_theme.dart';
import '../../domain/portal_content.dart';

/// "Contact Your Resort Host": message the Host (chat tab), text and email
/// the resort, circled social links and the fine print — all from settings.
class ContactFooter extends StatelessWidget {
  const ContactFooter({
    super.key,
    required this.l10n,
    required this.contacts,
    required this.links,
    required this.onMessageHost,
  });

  final L10n l10n;
  final PortalContacts contacts;
  final LinkOpener links;
  final VoidCallback onMessageHost;

  @override
  Widget build(BuildContext context) {
    final fine = l10n.text(contacts.footerFinePrint);
    return Column(
      key: const Key('contact-footer'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.contactHost, style: KachavaTheme.display(20)),
        const SizedBox(height: 12),
        FilledButton.icon(
          key: const Key('contact-message-host'),
          onPressed: onMessageHost,
          icon: const Icon(Icons.chat_bubble_outline, size: 20),
          label: Text(l10n.messageHost),
        ),
        ..._secondary(),
        if (contacts.socials.isNotEmpty) ...[
          const SizedBox(height: 20),
          _socials(),
        ],
        if (fine.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(fine,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: KachavaColors.muted)),
        ],
      ],
    );
  }

  List<Widget> _secondary() => [
        if (contacts.messagingPhone.isNotEmpty)
          _outlined('contact-sms', Icons.sms_outlined, l10n.sendText,
              telUri(contacts.messagingPhone).replace(scheme: 'sms')),
        if (contacts.reservationsEmail.isNotEmpty)
          _outlined('contact-email', Icons.mail_outline, l10n.sendEmail,
              Uri(scheme: 'mailto', path: contacts.reservationsEmail)),
      ];

  Widget _outlined(String key, IconData icon, String label, Uri uri) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: OutlinedButton.icon(
          key: Key(key),
          onPressed: () => links.open(uri),
          icon: Icon(icon, size: 20),
          label: Text(label),
        ),
      );

  Widget _socials() => Wrap(
        alignment: WrapAlignment.center,
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final (network, url) in contacts.socials) _circle(network, url),
        ],
      );

  static const Map<SocialNetwork, (String, IconData)> _networks = {
    SocialNetwork.instagram: ('Instagram', Icons.camera_alt_outlined),
    SocialNetwork.tiktok: ('TikTok', Icons.music_note_outlined),
    SocialNetwork.facebook: ('Facebook', Icons.facebook),
    SocialNetwork.youtube: ('YouTube', Icons.smart_display_outlined),
    SocialNetwork.spotify: ('Spotify', Icons.graphic_eq),
  };

  /// 40×40 circle with a 1px brown ring; 48px tap target.
  Widget _circle(SocialNetwork network, String url) {
    final (name, icon) = _networks[network]!;
    final uri = Uri.tryParse(url);
    return Semantics(
      button: true,
      label: name,
      excludeSemantics: true,
      child: InkResponse(
        key: Key('social-${network.name}'),
        radius: 24,
        onTap: uri == null ? null : () => links.open(uri),
        child: Container(
          width: 40,
          height: 40,
          margin: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: KachavaColors.brand),
          ),
          child: Icon(icon, size: 18, color: KachavaColors.brand),
        ),
      ),
    );
  }
}
