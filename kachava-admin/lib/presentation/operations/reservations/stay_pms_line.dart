import 'package:flutter/material.dart';

import '../../../core/booking_origin_strings.dart';
import '../../../core/pms_strings.dart';
import '../../../core/theme/kachava_tokens.dart';
import '../../../domain/booking_origin.dart';
import '../../../domain/pms.dart';
import '../../components/components.dart';
import '../ops_fields.dart';

/// "Cloudbeds #ID" on a linked stay, the "Origin" line ("Expedia (OTA)",
/// "Kachava (manual)"), one warning line when the dates changed in
/// Cloudbeds overlap another stay and one when Cloudbeds sent children whose
/// ages the host must confirm. Nothing without link and origin.
class StayPmsLine extends StatelessWidget {
  const StayPmsLine(
      {super.key, required this.link, required this.isEs, this.origin});

  final StayPmsLink? link;
  final bool isEs;

  /// Top-level stay `origin`; "—" on a linked stay not yet re-synced.
  final BookingOrigin? origin;

  @override
  Widget build(BuildContext context) {
    final pms = link;
    if (pms == null && origin == null) return const SizedBox.shrink();
    final s = PmsStrings(isEs);
    final o = BookingOriginStrings(isEs);
    // The origin fact row brings its own bottom spacing.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (pms != null) ...[
          StatusChip(
              key: const Key('stay-pms-chip'),
              label: s.chip(pms.reservationId),
              tone: StatusTone.info),
          if (pms.hasDatesConflict)
            _warning(context, s.datesConflict,
                key: const Key('stay-pms-conflict')),
          if (pms.hasChildrenToConfirm)
            _warning(context, s.childrenToConfirm(pms.childrenToConfirm),
                key: const Key('stay-pms-children-to-confirm')),
          const SizedBox(height: KachavaTokens.space3),
        ],
        FactRow(
            key: const Key('stay-origin'),
            label: o.origin,
            value: o.detail(origin)),
      ],
    );
  }

  Widget _warning(BuildContext context, String text, {required Key key}) =>
      Padding(
        key: key,
        padding: const EdgeInsets.only(top: KachavaTokens.space2),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.warning_amber_outlined,
              size: 18, color: KachavaTokens.danger),
          const SizedBox(width: KachavaTokens.space2),
          Expanded(
            child: Text(text,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: KachavaTokens.danger)),
          ),
        ]),
      );
}
