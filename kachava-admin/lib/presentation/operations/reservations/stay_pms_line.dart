import 'package:flutter/material.dart';

import '../../../core/pms_strings.dart';
import '../../../core/theme/kachava_tokens.dart';
import '../../../domain/pms.dart';
import '../../components/components.dart';

/// "Cloudbeds #ID" on a linked stay, plus one warning line when the dates
/// changed in Cloudbeds overlap another stay. Nothing for local stays.
class StayPmsLine extends StatelessWidget {
  const StayPmsLine({super.key, required this.link, required this.isEs});

  final StayPmsLink? link;
  final bool isEs;

  @override
  Widget build(BuildContext context) {
    final pms = link;
    if (pms == null) return const SizedBox.shrink();
    final s = PmsStrings(isEs);
    return Padding(
      padding: const EdgeInsets.only(bottom: KachavaTokens.space3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StatusChip(
              key: const Key('stay-pms-chip'),
              label: s.chip(pms.reservationId),
              tone: StatusTone.info),
          if (pms.hasDatesConflict) _warning(context, s.datesConflict),
        ],
      ),
    );
  }

  Widget _warning(BuildContext context, String text) => Padding(
        key: const Key('stay-pms-conflict'),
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
