import 'package:flutter/material.dart';

import '../../../core/stay_strings.dart';
import '../../../core/theme/kachava_tokens.dart';
import '../../../domain/reservation.dart';
import 'reservation_checkin_badges.dart' show showIdPreview;

/// Everyone the guest registered at check-in, lead guest first: name, then
/// nationality, date of birth and passport number; HOST_ADMIN can open each
/// passport photo through a signed link. Hidden until someone registered.
class ReservationPartyGuests extends StatelessWidget {
  const ReservationPartyGuests({
    super.key,
    required this.guests,
    required this.isEs,
    this.passportUrl,
  });

  final List<PartyGuestView> guests;
  final bool isEs;

  /// Signed link of guest `n`'s passport; `null` (not HOST_ADMIN) hides it.
  final Future<String> Function(int guest)? passportUrl;

  StayStrings get _s => StayStrings(isEs);

  @override
  Widget build(BuildContext context) {
    if (guests.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context).textTheme;
    return Padding(
      key: const Key('reservation-party-guests'),
      padding: const EdgeInsets.only(bottom: KachavaTokens.space4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_s.registeredGuests(guests.length), style: theme.titleSmall),
          for (var i = 0; i < guests.length; i++) _row(context, i, theme),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, int i, TextTheme theme) {
    final guest = guests[i];
    final load = passportUrl;
    return Padding(
      key: Key('party-guest-$i'),
      padding: const EdgeInsets.only(top: KachavaTokens.space2),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(guest.fullName.isEmpty ? '—' : guest.fullName,
                    style: theme.bodyMedium),
                Text(_s.partyGuestLine(guest), style: theme.bodySmall),
              ],
            ),
          ),
          if (guest.hasPassportPhoto && load != null)
            TextButton(
              key: Key('party-guest-$i-passport'),
              onPressed: () => showIdPreview(context, () => load(i),
                  title: guest.fullName, isEs: isEs),
              child: Text(_s.viewPassport),
            ),
        ],
      ),
    );
  }
}
