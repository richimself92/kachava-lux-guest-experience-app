import 'package:flutter/material.dart';

import '../../core/i18n/home_l10n.dart';
import '../../core/i18n/l10n.dart';
import '../../core/theme/kachava_colors.dart';
import '../../core/theme/kachava_theme.dart';
import '../../domain/stay.dart';

/// Framed villa summary: villa name · category (`home-strip`), the VPO
/// package badge, nights / adults / children pills and the reservation id.
class VillaSummaryPanel extends StatelessWidget {
  const VillaSummaryPanel({super.key, required this.stay, required this.l10n});

  final GuestStay stay;
  final L10n l10n;

  @override
  Widget build(BuildContext context) {
    final title = [stay.villaName, stay.villaCategory]
        .where((s) => s.isNotEmpty)
        .join(' · ');
    return Container(
      key: const Key('villa-summary'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: KachavaColors.surface,
        border: Border.all(color: KachavaColors.lineStrong),
        borderRadius: KachavaTheme.largeBorderRadius,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Text(title,
                  key: const Key('home-strip'),
                  style: KachavaTheme.display(18)),
            ),
            if (stay.isPackage) _badge(l10n.vpoPackage),
          ]),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: _pills()),
          if (stay.reservationCode.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('${l10n.reservationId} · ${stay.reservationCode}',
                key: const Key('reservation-id'),
                style: const TextStyle(
                    fontSize: 14,
                    color: KachavaColors.muted,
                    fontFeatures: KachavaTheme.tabular)),
          ],
        ],
      ),
    );
  }

  List<Widget> _pills() => [
        if (stay.nights > 0)
          _pill(Icons.nights_stay_outlined, l10n.nightsCount(stay.nights)),
        if (stay.adults > 0)
          _pill(Icons.person_outline, l10n.adultsCount(stay.adults)),
        if (stay.childrenUnder3 > 0)
          _pill(Icons.child_friendly_outlined,
              l10n.childrenUnder3(stay.childrenUnder3)),
      ];

  Widget _pill(IconData icon, String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          border: Border.all(color: KachavaColors.line),
          borderRadius: KachavaTheme.borderRadius,
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 16, color: KachavaColors.brand),
          const SizedBox(width: 6),
          Flexible(
            child: Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14, color: KachavaColors.ink)),
          ),
        ]),
      );

  Widget _badge(String label) => Container(
        key: const Key('vpo-badge'),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          border: Border.all(color: KachavaColors.brand),
          borderRadius: KachavaTheme.borderRadius,
        ),
        child: Text(label,
            style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: KachavaColors.brand)),
      );
}
