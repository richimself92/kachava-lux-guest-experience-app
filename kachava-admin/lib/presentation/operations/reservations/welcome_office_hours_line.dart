import 'package:flutter/material.dart';

import '../../../core/theme/kachava_tokens.dart';
import '../../../core/welcome_email_strings.dart';
import '../../../domain/office_hours.dart';

/// "Outside office hours (09:00-18:00)": a warning that blocks nothing;
/// empty during office hours or while they are unknown.
class WelcomeOfficeHoursLine extends StatelessWidget {
  const WelcomeOfficeHoursLine({
    super.key,
    required this.hours,
    required this.padding,
    required this.isEs,
  });

  final OfficeHours? hours;
  final EdgeInsets padding;
  final bool isEs;

  @override
  Widget build(BuildContext context) {
    final h = hours;
    if (h == null || h.open) return const SizedBox.shrink();
    return Padding(
      padding: padding,
      child: Row(children: [
        const Icon(Icons.schedule, size: 18, color: KachavaTokens.pending),
        const SizedBox(width: KachavaTokens.space2),
        Expanded(
          child: Text(WelcomeEmailStrings(isEs).outsideOfficeHours(h),
              key: const Key('welcome-email-office-hours'),
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: KachavaTokens.pending)),
        ),
      ]),
    );
  }
}
