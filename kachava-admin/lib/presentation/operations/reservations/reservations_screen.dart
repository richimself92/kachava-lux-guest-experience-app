import 'package:flutter/material.dart';

import '../../../application/list_query_store.dart';
import '../../../application/paged_list_controller.dart';
import '../../../application/resort_settings_controller.dart';
import '../../../application/welcome_queue_controller.dart';
import '../../../core/admin_i18n.dart';
import '../../../core/booking_origin_strings.dart';
import '../../../core/theme/kachava_tokens.dart';
import '../../../core/reservation_source_strings.dart';
import '../../../core/resort_time.dart';
import '../../../core/stay_strings.dart';
import '../../../core/transport_strings.dart';
import '../../../domain/admin_catalog_repositories.dart';
import '../../../domain/admin_trip.dart';
import '../../../domain/admin_villa.dart';
import '../../../domain/guest_profile.dart';
import '../../../domain/list_query.dart';
import '../../../domain/pms.dart';
import '../../../domain/reservation.dart';
import '../../../domain/staff_member.dart';
import '../../components/components.dart';
import '../operations_scope.dart';
import 'booking_origin_cell.dart';
import 'reservation_create_panel.dart';
import 'reservation_detail_panel.dart';
import 'reservations_pms_view.dart';
import 'stay_open_request.dart';

/// GUEST OPERATIONS › Reservations: Guest, Villa, Arrival, Departure,
/// Status, Origin; filters status / villa / dates / origin, search, sort
/// by arrival or departure, pages; "+ New reservation"; detail with
/// Summary, Preferences, Trips and Folio. With [pms], tabs Reservations ·
/// To assign (Cloudbeds) · Welcome emails and the sync bar
/// ([ReservationsPmsView]).
class ReservationsScreen extends StatefulWidget {
  const ReservationsScreen({
    super.key,
    required this.reservations,
    required this.guests,
    required this.villas,
    required this.queries,
    required this.staff,
    required this.isEs,
    this.today,
    this.resortTime,
    this.openId,
    this.section,
    this.onOpenTrips,
    this.onOpenTrip,
    this.pms,
    this.canSyncPms = false,
    this.canViewIdDocuments = false,
    this.settings,
    this.clock = DateTime.now,
  });

  static const Key workspaceKey = Key('workspace-admin-stays');

  static const String storeKey = 'reservations';
  static const ListQuery villasQuery =
      ListQuery(pageSize: 100, sort: ListSort('name'));

  final ReservationRepository reservations;
  final GuestRepository guests;
  final VillaRepository villas;
  final ListQueryStore queries;
  final List<StaffMember> staff;
  final bool isEs;

  /// Resort day `YYYY-MM-DD`; `null` without a time zone (no date presets).
  final String? today;

  /// Resort wall clock; `null` labels times in UTC.
  final ResortTime? resortTime;

  /// A stay to open on arrival (dashboard row, notification).
  final String? openId;

  /// Tab to open on ([ReservationsPmsView.assignSection]).
  final String? section;

  /// Transportation filtered by the stay's guest.
  final ValueChanged<ReservationRow>? onOpenTrips;
  final ValueChanged<String>? onOpenTrip;

  /// Cloudbeds sync; `null` hides the To assign tab and the sync bar.
  final PmsRepository? pms;

  /// HOST_ADMIN: may run "Sync with Cloudbeds".
  final bool canSyncPms;

  /// HOST_ADMIN: may open the signed preview of a guest's ID photo.
  final bool canViewIdDocuments;

  /// Source of `pms.lastSyncAt` ("Last sync X min ago").
  final ResortSettingsController? settings;
  final DateTime Function() clock;

  @override
  State<ReservationsScreen> createState() => _ReservationsScreenState();
}

class _ReservationsScreenState extends State<ReservationsScreen> {
  late final PagedListController<ReservationRow> _list = PagedListController(
    fetch: widget.reservations.list,
    initialQuery: const ListQuery(sort: ListSort('checkIn')),
    store: widget.queries,
    storeKey: ReservationsScreen.storeKey,
  );
  late final WelcomeQueueController _welcome =
      WelcomeQueueController(widget.reservations, store: widget.queries);
  List<AdminVilla> _villas = const [];

  StayStrings get _s => StayStrings(widget.isEs);
  BookingOriginStrings get _o => BookingOriginStrings(widget.isEs);
  ReservationSourceStrings get _src => ReservationSourceStrings(widget.isEs);

  @override
  void initState() {
    super.initState();
    _loadVillas();
  }

  @override
  void dispose() {
    _list.dispose();
    _welcome.dispose();
    super.dispose();
  }

  /// Best effort: without villas the filter and the picker are empty. Walks
  /// every page so no villa is missing from the picker.
  Future<void> _loadVillas() async {
    try {
      final all = <AdminVilla>[];
      var query = ReservationsScreen.villasQuery;
      while (true) {
        final page = await widget.villas.list(query);
        all.addAll(page.items);
        if (page.items.isEmpty || all.length >= page.total) break;
        query = query.withPage(query.page + 1);
      }
      if (mounted) setState(() => _villas = all);
    } catch (error) {
      debugPrint('Villas unavailable: $error');
    }
  }

  String _day(String? day) =>
      day == null ? '—' : ResortTime.dayLabel(day, isEs: widget.isEs);

  @override
  Widget build(BuildContext context) {
    final pms = widget.pms;
    if (pms == null) {
      return _all(null, ReservationsScreen.workspaceKey);
    }
    return ReservationsPmsView(
      key: ReservationsScreen.workspaceKey,
      pms: pms,
      villas: widget.villas,
      canSync: widget.canSyncPms,
      reservations: _all,
      welcome: _welcome,
      section: widget.section,
      onChanged: _list.load,
      queries: widget.queries,
      settings: widget.settings,
      clock: widget.clock,
      isEs: widget.isEs,
    );
  }

  Widget _all(StayOpenRequest? open, [Key? key]) =>
      OpenRecordLoader<ReservationRow>(
        key: key,
        id: open?.stayId ?? widget.openId,
        load: (id) async => (await widget.reservations.get(id)).row,
        builder: (context, initial) => _screen(initial, open),
      );

  Widget _screen(ReservationRow? initial, StayOpenRequest? open) =>
      AdminListScreen<ReservationRow>(
        entity: 'reservations',
        title: _s.reservations,
        controller: _list,
        columns: _columns(),
        rowId: (r) => r.id,
        compactTitle: (r) => r.guestName,
        compactSubtitle: (r) =>
            '${r.villaName} · ${_s.range(r.checkIn, r.checkOut)}',
        compactTrailing: (r) =>
            StatusChip.fromStatus(r.status, isEs: widget.isEs),
        filters: _filters(),
        emptyMessage: _s.noReservations,
        primaryActionLabel: _s.newReservation,
        detailBuilder: (context, row, close) => _detail(row, close, open),
        initialDetail: initial,
        isEs: widget.isEs,
      );

  Widget _detail(
      ReservationRow? row, VoidCallback close, StayOpenRequest? open) {
    if (row == null) {
      return ReservationCreatePanel(
        repository: widget.reservations,
        villas: widget.villas,
        today: widget.today,
        onClose: close,
        onCreated: (_) => _list.load(),
        isEs: widget.isEs,
      );
    }
    return ReservationDetailPanel(
      row: row,
      reservations: widget.reservations,
      guests: widget.guests,
      staff: widget.staff,
      resortTime: widget.resortTime ??
          ResortTime(timeZone: null, resolver: createZoneOffsetResolver()),
      onClose: close,
      onChanged: _list.load,
      onOpenTrips: widget.onOpenTrips,
      onOpenTrip: widget.onOpenTrip,
      canViewIdDocuments: widget.canViewIdDocuments,
      takeWelcomeRequest: () => open?.takeWelcome(row.id) ?? false,
      onWelcomeChanged: widget.pms == null ? null : _welcome.refresh,
      isEs: widget.isEs,
    );
  }

  List<AdminTableColumn<ReservationRow>> _columns() => [
        AdminTableColumn(label: _s.guest, text: (r) => r.guestName, flex: 3),
        AdminTableColumn(label: _s.villa, text: (r) => r.villaName),
        AdminTableColumn(
            label: _s.checkInDate,
            text: (r) => _day(r.checkIn),
            sortField: 'checkIn'),
        AdminTableColumn(
            label: _s.checkOutDate,
            text: (r) => _day(r.checkOut),
            sortField: 'checkOut'),
        AdminTableColumn(
            label: _s.status,
            cell: (r) => StatusChip.fromStatus(r.status, isEs: widget.isEs)),
        AdminTableColumn(label: _o.origin, info: _o.info, cell: _originCell),
      ];

  /// The Cloudbeds origin, plus a warning when its source needs review.
  Widget _originCell(ReservationRow r) {
    final cell = BookingOriginCell(origin: r.origin, isEs: widget.isEs);
    if (!r.source.needsReview) return cell;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Flexible(child: cell),
      const SizedBox(width: KachavaTokens.space2),
      Tooltip(
        key: Key('source-review-${r.id}'),
        message: _src.needsReview,
        child: const Icon(Icons.warning_amber_outlined,
            size: 16, color: KachavaTokens.danger),
      ),
    ]);
  }

  List<AdminListFilter> _filters() => [
        AdminListFilter(key: 'status', label: _s.status, options: [
          for (final v in StayValues.statuses)
            AdminFilterOption(v, AdminI18n.statusLabel(v, widget.isEs)),
        ]),
        AdminListFilter(key: 'villaId', label: _s.villa, options: [
          for (final v in _villas) AdminFilterOption(v.id, v.name),
        ]),
        if (widget.today case final day?) _rangeFilter(day),
        AdminListFilter(key: 'origin', label: _o.origin, options: [
          for (final c in BookingChannel.values)
            AdminFilterOption(c.wire, _o.channel(c)),
        ]),
        AdminListFilter(key: 'source', label: _src.sourceShort, options: [
          for (final s in ReservationSource.values)
            AdminFilterOption(s.wire, _src.label(s)),
        ]),
      ];

  AdminListFilter _rangeFilter(String day) {
    final t = TransportStrings(widget.isEs);
    final p = TripDateRange.presets(day);
    final options = [
      AdminFilterOption(p.today.encode(), t.today),
      AdminFilterOption(p.tomorrow.encode(), t.tomorrow),
      AdminFilterOption(p.next7Days.encode(), t.next7Days),
      AdminFilterOption(p.last7Days.encode(), t.last7Days),
    ];
    final current =
        TripDateRange.parse(_list.query.filters[TripDateRange.filterKey]);
    if (current != null && options.every((o) => o.value != current.encode())) {
      options.add(AdminFilterOption(
          current.encode(), _s.range(current.from, current.to)));
    }
    return AdminListFilter(
        key: TripDateRange.filterKey, label: _s.dates, options: options);
  }
}
