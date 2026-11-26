import 'package:flutter/material.dart';

import '../../../application/list_query_store.dart';
import '../../../application/paged_list_controller.dart';
import '../../../application/resort_settings_controller.dart';
import '../../../core/pms_strings.dart';
import '../../../core/theme/kachava_tokens.dart';
import '../../../domain/admin_catalog_repositories.dart';
import '../../../domain/list_query.dart';
import '../../../domain/pms.dart';
import '../../../domain/realtime_change.dart';
import '../../components/components.dart';
import 'cloudbeds_sync_bar.dart';
import 'pms_inbox_tab.dart';

/// Reservations with Cloudbeds: tabs Reservations · To assign (N) and the
/// sync bar. Assigning a villa opens the created stay in Reservations.
class ReservationsPmsView extends StatefulWidget {
  const ReservationsPmsView({
    super.key,
    required this.pms,
    required this.villas,
    required this.canSync,
    required this.reservations,
    required this.onChanged,
    required this.isEs,
    this.queries,
    this.settings,
    this.clock = DateTime.now,
  });

  static const String storeKey = 'pms-reservations';

  final PmsRepository pms;
  final VillaRepository villas;
  final bool canSync;

  /// The reservations list, opening [openStayId] when set.
  final Widget Function(String? openStayId) reservations;

  /// Stays changed (sync or assignment): reload the reservations list.
  final VoidCallback onChanged;
  final bool isEs;
  final ListQueryStore? queries;
  final ResortSettingsController? settings;
  final DateTime Function() clock;

  @override
  State<ReservationsPmsView> createState() => _ReservationsPmsViewState();
}

class _ReservationsPmsViewState extends State<ReservationsPmsView>
    with
        SingleTickerProviderStateMixin,
        AdminRealtimeRefresh<ReservationsPmsView> {
  late final TabController _tabs = TabController(length: 2, vsync: this)
    ..addListener(_onTab);
  late final PagedListController<PmsReservation> _pending = PagedListController(
    fetch: widget.pms.pending,
    initialQuery: const ListQuery(sort: ListSort('checkIn')),
    store: widget.queries,
    storeKey: widget.queries == null ? null : ReservationsPmsView.storeKey,
  );
  int? _count;
  String? _openStayId;
  Map<String, String> _villaNames = const {};

  /// Backend maximum page: every villa of a resort-sized inventory.
  static const ListQuery _allVillas = ListQuery(pageSize: 100);

  PmsStrings get _s => PmsStrings(widget.isEs);

  @override
  void initState() {
    super.initState();
    _refreshCount();
    _loadVillaNames();
  }

  @override
  void dispose() {
    _tabs.dispose();
    _pending.dispose();
    super.dispose();
  }

  void _onTab() {
    if (!_tabs.indexIsChanging) setState(() {});
  }

  /// Unfiltered PENDING total for the tab label; unknown on failure.
  Future<void> _refreshCount() async {
    try {
      final page = await widget.pms.pending(const ListQuery(pageSize: 10));
      if (mounted) setState(() => _count = page.total);
    } catch (error) {
      debugPrint('Cloudbeds count unavailable: $error');
    }
  }

  /// Names of suggested villas; on failure the column shows "—".
  Future<void> _loadVillaNames() async {
    try {
      final page = await widget.villas.list(_allVillas);
      if (!mounted) return;
      setState(() => _villaNames = {for (final v in page.items) v.id: v.name});
    } catch (error) {
      debugPrint('Villa names unavailable: $error');
    }
  }

  void _seePending() => setState(() => _tabs.index = 1);

  @override
  void onRealtimeInvalidation(RealtimeInvalidation change) {
    if (change.touches(const {RealtimeTopic.stay})) _refreshCount();
  }

  void _synced() {
    _refreshCount();
    if (_pending.result != null) _pending.load();
    widget.onChanged();
  }

  void _assigned(String stayId) {
    setState(() {
      _openStayId = stayId;
      _tabs.index = 0;
    });
    _synced();
  }

  @override
  Widget build(BuildContext context) => Container(
        color: KachavaTokens.paper,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [_header(), Expanded(child: _body())],
        ),
      );

  Widget _header() => DecoratedBox(
        decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: KachavaTokens.line))),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TabBar(
              controller: _tabs,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              labelColor: KachavaTokens.ink,
              unselectedLabelColor: KachavaTokens.muted,
              indicatorColor: KachavaTokens.brand,
              dividerColor: Colors.transparent,
              tabs: [
                Tab(
                    key: const Key('reservations-tab-all'),
                    text: _s.reservations),
                Tab(
                    key: const Key('reservations-tab-assign'),
                    text: _s.toAssign(_count)),
              ],
            ),
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: KachavaTokens.space4),
              child: CloudbedsSyncBar(
                pms: widget.pms,
                canSync: widget.canSync,
                onSynced: _synced,
                settings: widget.settings,
                clock: widget.clock,
                onSeePending: _tabs.index == 1 ? null : _seePending,
                isEs: widget.isEs,
              ),
            ),
          ],
        ),
      );

  Widget _body() {
    if (_tabs.index == 0) return widget.reservations(_openStayId);
    return PmsInboxTab(
      controller: _pending,
      pms: widget.pms,
      villas: widget.villas,
      onAssigned: _assigned,
      villaNames: _villaNames,
      isEs: widget.isEs,
    );
  }
}
