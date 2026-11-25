import 'package:flutter/material.dart';

import '../../../core/pms_strings.dart';
import '../../../core/resort_time.dart';
import '../../../core/theme/kachava_tokens.dart';
import '../../../domain/admin_catalog_repositories.dart';
import '../../../domain/pms.dart';
import '../../../domain/reservation.dart';
import '../../components/components.dart';
import '../ops_fields.dart';
import 'available_villa_field.dart';

/// One Cloudbeds reservation to assign: guest, contact, dates, party, room
/// type, source and status, then "Assign villa" among the villas free on
/// those nights. Server refusals (409 overlap) show inline.
class PmsAssignPanel extends StatefulWidget {
  const PmsAssignPanel({
    super.key,
    required this.reservation,
    required this.pms,
    required this.villas,
    required this.onClose,
    required this.onAssigned,
    required this.isEs,
  });

  final PmsReservation reservation;
  final PmsRepository pms;
  final VillaRepository villas;
  final VoidCallback onClose;

  /// Runs with the created stay id once the server confirmed it.
  final ValueChanged<String> onAssigned;
  final bool isEs;

  @override
  State<PmsAssignPanel> createState() => _PmsAssignPanelState();
}

class _PmsAssignPanelState extends State<PmsAssignPanel> {
  String? _villaId;
  bool _saving = false;
  String? _failure;

  PmsStrings get _s => PmsStrings(widget.isEs);
  PmsReservation get _r => widget.reservation;

  StayRange? get _range => _r.checkIn.isEmpty || _r.checkOut.isEmpty
      ? null
      : (checkIn: _r.checkIn, checkOut: _r.checkOut);

  Future<void> _assign() async {
    final villaId = _villaId;
    if (villaId == null) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    setState(() {
      _saving = true;
      _failure = null;
    });
    try {
      final stayId = await widget.pms.assign(_r.reservationId, villaId);
      showAdminToastOn(messenger, _s.assigned);
      widget.onAssigned(stayId);
    } catch (error) {
      if (mounted) setState(() => _failure = _message(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _message(Object error) => switch (error) {
        ReservationRejectedException(:final reason) when reason.isNotEmpty =>
          reason,
        VillaUnavailableException() => _s.villaTaken,
        _ => _s.assignFailed,
      };

  String _day(String day) =>
      day.isEmpty ? '—' : ResortTime.dayLabel(day, isEs: widget.isEs);

  @override
  Widget build(BuildContext context) => AdminDetailPanel(
        key: const Key('pms-assign'),
        title: _r.guestName,
        onClose: widget.onClose,
        isEs: widget.isEs,
        body: ListView(
          padding: const EdgeInsets.all(KachavaTokens.space6),
          children: [
            ..._facts(),
            PanelHeading(_s.assignVilla),
            AvailableVillaField(
              repository: widget.villas,
              range: _range,
              onChanged: (id) => setState(() => _villaId = id),
              isEs: widget.isEs,
            ),
          ],
        ),
        footer: _footer(),
      );

  List<Widget> _facts() => [
        FactRow(label: _s.email, value: _r.email ?? '—'),
        FactRow(label: _s.phone, value: _r.phone ?? '—'),
        FactRow(label: _s.arrival, value: _day(_r.checkIn)),
        FactRow(label: _s.departure, value: _day(_r.checkOut)),
        FactRow(
            label: _s.guests, value: _s.guestsValue(_r.adults, _r.children)),
        FactRow(label: _s.roomType, value: _r.roomTypeName ?? '—'),
        FactRow(label: _s.source, value: _r.sourceName ?? '—'),
        FactRow(
            label: _s.cloudbedsStatusLabel,
            value: _s.cloudbedsStatus(_r.status)),
      ];

  Widget _footer() => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_failure case final text?)
            Padding(
              padding: const EdgeInsets.only(bottom: KachavaTokens.space2),
              child: Row(children: [
                const Icon(Icons.error_outline,
                    size: 18, color: KachavaTokens.danger),
                const SizedBox(width: KachavaTokens.space2),
                Expanded(
                    child: Text(text,
                        key: const Key('pms-assign-error'), maxLines: 2)),
              ]),
            ),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              key: const Key('pms-assign-confirm'),
              onPressed: _saving || _villaId == null ? null : _assign,
              child: Text(_s.assignVilla),
            ),
          ),
        ],
      );
}
