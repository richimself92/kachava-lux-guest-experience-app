import 'package:flutter/material.dart';

import '../../../core/stay_strings.dart';
import '../../../core/theme/kachava_tokens.dart';
import '../../../domain/reservation.dart';
import '../../components/components.dart';

/// Arrival status of a stay as badges: digital check-in (with the "Villa
/// preparing" hand-off), ID uploaded (HOST_ADMIN: signed preview), waiver
/// signed, the villa's housekeeping status and an express check-out request.
class ReservationCheckInBadges extends StatelessWidget {
  const ReservationCheckInBadges({
    super.key,
    required this.detail,
    required this.isEs,
    this.idDocumentUrl,
  });

  final StayDetail detail;
  final bool isEs;

  /// Signed link to a guest's passport photo (0 = lead); `null` (not
  /// HOST_ADMIN) hides "View ID".
  final Future<String> Function(int guest)? idDocumentUrl;

  StayStrings get _s => StayStrings(isEs);

  @override
  Widget build(BuildContext context) {
    final checkIn = detail.digitalCheckIn;
    final waiver = detail.releaseWaiver;
    return Padding(
      key: const Key('reservation-checkin-badges'),
      padding: const EdgeInsets.symmetric(vertical: KachavaTokens.space2),
      child: Wrap(
        spacing: KachavaTokens.space2,
        runSpacing: KachavaTokens.space2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _badge(_s.checkInBadge(checkIn), _toneOf(checkIn)),
          if (checkIn.idDocumentUploaded) ..._idBadge(context),
          if (waiver.signed)
            _badge(_s.waiverSigned(waiver.signedByName), StatusTone.success),
          if (detail.villaHousekeepingStatus case final status?)
            _badge(_s.villaHousekeeping(status),
                status == 'CLEAN' ? StatusTone.success : StatusTone.warning),
          if (detail.selfCheckOutRequestedAt != null)
            _badge(_s.expressCheckOut, StatusTone.warning),
        ],
      ),
    );
  }

  static StatusTone _toneOf(DigitalCheckInStatus c) => switch (c.outcome) {
        _ when !c.completed => StatusTone.neutral,
        CheckInOutcomeValues.villaPreparing => StatusTone.warning,
        _ => StatusTone.success,
      };

  List<Widget> _idBadge(BuildContext context) => [
        _badge(_s.idUploaded, StatusTone.info),
        if (idDocumentUrl case final load?)
          TextButton(
            key: const Key('reservation-view-id'),
            onPressed: () => showIdPreview(context, () => load(0),
                title: _s.idUploaded, isEs: isEs),
            child: Text(_s.viewId),
          ),
      ];

  Widget _badge(String text, StatusTone tone) =>
      StatusChip(label: text, tone: tone);
}

/// The URL is signed on demand and expires quickly; nothing is cached.
Future<void> showIdPreview(BuildContext context, Future<String> Function() load,
    {required String title, required bool isEs}) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    final url = await load();
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480, maxHeight: 480),
          child: Image.network(url,
              key: const Key('id-document-preview'),
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) =>
                  Text(StayStrings(isEs).idPreviewFailed)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(StayStrings(isEs).back),
          ),
        ],
      ),
    );
  } catch (_) {
    showAdminToastOn(messenger, StayStrings(isEs).idPreviewFailed,
        isError: true, isEs: isEs);
  }
}
