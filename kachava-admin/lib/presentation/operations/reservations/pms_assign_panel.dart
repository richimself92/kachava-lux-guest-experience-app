import 'package:flutter/material.dart';

import '../../../core/booking_origin_strings.dart';
import '../../../core/pms_strings.dart';
import '../../../core/resort_time.dart';
import '../../../core/theme/kachava_tokens.dart';
import '../../../domain/admin_catalog_repositories.dart';
import '../../../domain/pms.dart';
import '../../../domain/reservation.dart';
import '../../components/components.dart';
import '../ops_fields.dart';
import 'available_villa_field.dart';

/// One Cloudbeds reservation to assign. Leads with a one-line hint and the
/// villa picker (villas free on those nights), pre-selected with the
/// server's suggestion; the Cloudbeds facts follow. "Create stay" is one
/// click; server refusals (409 overlap) show inline.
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
  Map<String, String> _names = const {};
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
      final name = _names[villaId];
      showAdminToastOn(
          messenger, name == null ? _s.assigned : _s.stayCreatedIn(name));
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

  static String _orDash(String text) => text.isEmpty ? '—' : text;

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
            _hint(context),
            AvailableVillaField(
              repository: widget.villas,
              range: _range,
              initialVillaId: _r.suggestedVillaId,
              onChanged: (id) => setState(() => _villaId = id),
              onLoaded: (villas) =>
                  _names = {for (final v in villas) v.id: v.name},
              isEs: widget.isEs,
            ),
            if (_villaId != null && _villaId == _r.suggestedVillaId)
              _suggested(context),
            PanelHeading(_s.cloudbeds),
            ..._facts(),
          ],
        ),
        footer: _footer(),
      );

  Widget _hint(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: KachavaTokens.space4),
        child: Text(_s.assignHint,
            key: const Key('pms-assign-hint'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium),
      );

  Widget _suggested(BuildContext context) => Text(_s.suggestedFromRoom,
      key: const Key('pms-assign-suggested'),
      style: Theme.of(context)
          .textTheme
          .bodySmall
          ?.copyWith(color: KachavaTokens.muted));

  List<Widget> _facts() => [
        FactRow(label: _s.email, value: _r.email ?? '—'),
        FactRow(label: _s.phone, value: _r.phone ?? '—'),
        FactRow(label: _s.arrival, value: _day(_r.checkIn)),
        FactRow(label: _s.departure, value: _day(_r.checkOut)),
        FactRow(
            label: _s.guests, value: _s.guestsDetail(_r.adults, _r.children)),
        FactRow(label: _s.roomType, value: _orDash(_s.roomValue(_r))),
        FactRow(
            label: _s.source,
            value: BookingOriginStrings(widget.isEs)
                .source(_r.origin, _r.sourceName)),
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
              child: Text(_s.createStay),
            ),
          ),
        ],
      );
}
