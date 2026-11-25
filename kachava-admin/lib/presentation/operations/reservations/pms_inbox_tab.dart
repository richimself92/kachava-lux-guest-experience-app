import 'package:flutter/material.dart';

import '../../../application/paged_list_controller.dart';
import '../../../core/pms_strings.dart';
import '../../../core/resort_time.dart';
import '../../../domain/admin_catalog_repositories.dart';
import '../../../domain/pms.dart';
import '../../../domain/realtime_change.dart';
import '../../components/components.dart';
import 'pms_assign_panel.dart';

/// "To assign": PENDING Cloudbeds reservations (search by guest, sort by
/// arrival, pages); a row opens [PmsAssignPanel].
class PmsInboxTab extends StatelessWidget {
  const PmsInboxTab({
    super.key,
    required this.controller,
    required this.pms,
    required this.villas,
    required this.onAssigned,
    required this.isEs,
  });

  static const String entity = 'pms-reservations';

  final PagedListController<PmsReservation> controller;
  final PmsRepository pms;
  final VillaRepository villas;
  final ValueChanged<String> onAssigned;
  final bool isEs;

  @override
  Widget build(BuildContext context) {
    final s = PmsStrings(isEs);
    return AdminListScreen<PmsReservation>(
      entity: entity,
      title: s.toAssign(null),
      info: s.syncInfo,
      controller: controller,
      columns: _columns(s),
      rowId: (r) => r.reservationId,
      compactTitle: (r) => r.guestName,
      compactSubtitle: (r) => '${_day(r.checkIn)} – ${_day(r.checkOut)}',
      emptyMessage: s.noneToAssign,
      detailBuilder: (context, row, close) => row == null
          ? const SizedBox.shrink()
          : PmsAssignPanel(
              key: ValueKey(row.reservationId),
              reservation: row,
              pms: pms,
              villas: villas,
              onClose: close,
              onAssigned: onAssigned,
              isEs: isEs,
            ),
      realtimeTopics: const {RealtimeTopic.stay},
      isEs: isEs,
    );
  }

  String _day(String day) =>
      day.isEmpty ? '—' : ResortTime.dayLabel(day, isEs: isEs);

  List<AdminTableColumn<PmsReservation>> _columns(PmsStrings s) => [
        AdminTableColumn(label: s.guest, text: (r) => r.guestName, flex: 3),
        AdminTableColumn(
            label: s.arrival,
            text: (r) => _day(r.checkIn),
            sortField: 'checkIn'),
        AdminTableColumn(label: s.departure, text: (r) => _day(r.checkOut)),
        AdminTableColumn(
            label: s.guests, text: (r) => s.guestsValue(r.adults, r.children)),
        AdminTableColumn(label: s.roomType, text: (r) => r.roomTypeName ?? '—'),
        AdminTableColumn(label: s.source, text: (r) => r.sourceName ?? '—'),
      ];
}
