import 'package:flutter/material.dart';

import '../../core/i18n/l10n.dart';
import '../../domain/forms.dart';
import '../../domain/resort_clock.dart';

/// The days of the guest's reservation as square choices ("Wed Dec 31"):
/// only those days can be picked, and days the service is closed are off.
class StayDayChips extends StatelessWidget {
  const StayDayChips({
    super.key,
    required this.l10n,
    required this.choices,
    required this.value,
    required this.onChanged,
  });

  final L10n l10n;
  final List<StayDayChoice> choices;
  final DateTime? value;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final c in choices)
            ChoiceChip(
              key: Key('booking-day-${ResortClock.isoDay(c.day)}'),
              label: Text(l10n.dayDate(c.day)),
              selected: value == c.day,
              onSelected: c.bookable ? (_) => onChanged(c.day) : null,
            ),
        ],
      );
}
