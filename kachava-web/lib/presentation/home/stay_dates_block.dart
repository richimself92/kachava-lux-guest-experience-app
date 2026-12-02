import 'package:flutter/material.dart';

import '../../core/i18n/home_l10n.dart';
import '../../core/i18n/l10n.dart';
import '../../core/theme/kachava_colors.dart';
import '../../core/theme/kachava_theme.dart';
import '../../domain/stay.dart';

/// Editorial "Check-In → Check-Out" showcase with the resort times, and the
/// primary check-in / check-out action for the current window.
class StayDatesBlock extends StatelessWidget {
  const StayDatesBlock({
    super.key,
    required this.stay,
    required this.l10n,
    required this.today,
    required this.onCheckIn,
    required this.onCheckOut,
  });

  final GuestStay stay;
  final L10n l10n;
  final DateTime today;
  final VoidCallback onCheckIn;
  final VoidCallback onCheckOut;

  @override
  Widget build(BuildContext context) {
    final checkIn = stay.checkIn, checkOut = stay.checkOut;
    if (checkIn == null || checkOut == null) return const SizedBox.shrink();
    final action = _action();
    return Column(
      key: const Key('stay-dates'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
              child: _day(l10n.checkInLabel, checkIn, stay.portal.checkInTime)),
          const Padding(
            padding: EdgeInsets.fromLTRB(8, 22, 8, 0),
            child: Icon(Icons.arrow_forward,
                size: 18, color: KachavaColors.lineStrong),
          ),
          Expanded(
              child:
                  _day(l10n.checkOutLabel, checkOut, stay.portal.checkOutTime)),
        ]),
        if (action != null) ...[const SizedBox(height: 14), action],
      ],
    );
  }

  Widget _day(String label, DateTime day, String? time) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 14,
                  letterSpacing: 0.6,
                  fontWeight: FontWeight.w500,
                  color: KachavaColors.muted)),
          const SizedBox(height: 4),
          Text(l10n.longDate(day), style: KachavaTheme.display(17)),
          if (time != null && time.isNotEmpty)
            Text(l10n.stayTime(time),
                style: const TextStyle(
                    fontSize: 14,
                    color: KachavaColors.muted,
                    fontFeatures: KachavaTheme.tabular)),
        ],
      );

  /// In house: the express check-out; before arrival: the digital check-in.
  Widget? _action() {
    final flow = stay.checkInFlow;
    if (stay.phase == StayPhase.inStay) {
      if (flow.selfCheckOutRequested) {
        return _done('checkout-requested', l10n.checkOutRequested);
      }
      return flow.canCheckOut(today, stay.phase, stay.checkOut)
          ? _primary('checkout-cta', l10n.checkOutAction, onCheckOut)
          : null;
    }
    if (stay.phase != StayPhase.preArrival) return null;
    if (flow.completed) {
      return _done('checkin-complete', l10n.checkInComplete,
          note: flow.villaPreparing ? l10n.villaPreparing : null);
    }
    if (flow.canCheckIn(today, stay.phase)) {
      return _primary('checkin-cta', l10n.expediteCheckIn, onCheckIn);
    }
    final opens = flow.opensOn;
    return opens == null || !today.isBefore(opens)
        ? null
        : Text(l10n.checkInOpens(opens),
            key: const Key('checkin-opens'),
            style: const TextStyle(fontSize: 14, color: KachavaColors.muted));
  }

  Widget _primary(String key, String label, VoidCallback onPressed) =>
      FilledButton(
        key: Key(key),
        style: FilledButton.styleFrom(
          backgroundColor: KachavaColors.brand,
          foregroundColor: KachavaColors.onBrand,
          minimumSize: const Size.fromHeight(52),
        ),
        onPressed: onPressed,
        child: Text(label),
      );

  Widget _done(String key, String label, {String? note}) => Container(
        key: Key(key),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
        decoration: BoxDecoration(
          color: KachavaColors.okWash,
          border: Border.all(color: KachavaColors.okLine),
          borderRadius: KachavaTheme.borderRadius,
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: KachavaColors.okText)),
          if (note != null)
            Text(note,
                style:
                    const TextStyle(fontSize: 14, color: KachavaColors.okText)),
        ]),
      );
}
