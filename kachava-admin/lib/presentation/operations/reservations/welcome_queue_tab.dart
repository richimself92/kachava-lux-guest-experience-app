import 'package:flutter/material.dart';

import '../../../application/welcome_queue_controller.dart';
import '../../../core/reservation_source_strings.dart';
import '../../../core/resort_time.dart';
import '../../../core/stay_strings.dart';
import '../../../core/theme/kachava_tokens.dart';
import '../../../core/welcome_email_strings.dart';
import '../../../domain/realtime_change.dart';
import '../../../domain/reservation.dart';
import '../../components/components.dart';
import 'welcome_office_hours_line.dart';

/// "Welcome emails": arrivals whose welcome still needs a person; a row
/// opens the stay with its welcome dialog ([onOpen] gets the stay id).
class WelcomeQueueTab extends StatelessWidget {
  const WelcomeQueueTab({
    super.key,
    required this.controller,
    required this.onOpen,
    required this.isEs,
  });

  static const String entity = 'welcome-emails';

  final WelcomeQueueController controller;
  final ValueChanged<String> onOpen;
  final bool isEs;

  WelcomeEmailStrings get _s => WelcomeEmailStrings(isEs);
  StayStrings get _stay => StayStrings(isEs);
  ReservationSourceStrings get _source => ReservationSourceStrings(isEs);

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListenableBuilder(
            listenable: controller,
            builder: (_, __) => WelcomeOfficeHoursLine(
              hours: controller.officeHours,
              padding: const EdgeInsets.fromLTRB(KachavaTokens.space4,
                  KachavaTokens.space4, KachavaTokens.space4, 0),
              isEs: isEs,
            ),
          ),
          Expanded(child: _list()),
        ],
      );

  Widget _list() => AdminListScreen<WelcomeQueueRow>(
        entity: entity,
        title: _s.queueTab(null),
        info: _s.queueInfo,
        controller: controller,
        columns: _columns(),
        rowId: (r) => r.stayId,
        compactTitle: (r) => r.guestName,
        compactSubtitle: (r) => [
          r.villaName,
          _day(r.checkIn),
          if (r.notConfirmed) _s.notConfirmedChip,
        ].join(' · '),
        compactTrailing: _needs,
        filters: _filters(),
        emptyMessage: _s.queueEmpty,
        onRowTap: (r) => onOpen(r.stayId),
        realtimeTopics: const {RealtimeTopic.stay, RealtimeTopic.settings},
        isEs: isEs,
      );

  String _day(String day) =>
      day.isEmpty ? '—' : ResortTime.dayLabel(day, isEs: isEs);

  Widget _needs(WelcomeQueueRow r) => StatusChip(
        key: Key('welcome-email-needs-${r.stayId}'),
        label: _s.queueState(r.state),
        tone: r.state == WelcomeQueueState.waitingGuest
            ? StatusTone.neutral
            : StatusTone.warning,
      );

  Widget _needsCell(WelcomeQueueRow r) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: _needs(r)),
          if (r.notConfirmed) ...[
            const SizedBox(width: KachavaTokens.space1),
            StatusChip(
              key: Key('welcome-email-not-confirmed-${r.stayId}'),
              label: _s.notConfirmedChip,
              tone: StatusTone.error,
            ),
          ],
        ],
      );

  List<AdminTableColumn<WelcomeQueueRow>> _columns() => [
        AdminTableColumn(
            label: _stay.guest,
            text: (r) => r.guestName,
            sortField: 'guestName',
            flex: 3),
        AdminTableColumn(
            label: _stay.villa,
            text: (r) => r.villaName,
            sortField: 'villaName'),
        AdminTableColumn(
            label: _stay.checkInDate,
            text: (r) => _day(r.checkIn),
            sortField: 'checkIn'),
        AdminTableColumn(
            label: _source.sourceShort,
            text: (r) => _source.describe(r.source)),
        AdminTableColumn(label: _s.needs, cell: _needsCell, flex: 3),
      ];

  List<AdminListFilter> _filters() => [
        AdminListFilter(key: 'state', label: _s.needs, options: [
          for (final s in WelcomeQueueState.values)
            AdminFilterOption(s.wire, _s.queueState(s)),
        ]),
        AdminListFilter(key: 'source', label: _source.sourceShort, options: [
          for (final s in ReservationSource.values)
            AdminFilterOption(s.wire, _source.label(s)),
        ]),
      ];
}
