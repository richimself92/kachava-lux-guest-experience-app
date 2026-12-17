import '../domain/list_query.dart';
import '../domain/paged_result.dart';
import '../domain/welcome_email.dart';
import 'list_query_store.dart';
import 'paged_list_controller.dart';

/// The "Welcome emails" queue. The server answers with every pending stay
/// (a short, bounded list), so search, filters, sort and pages apply here.
class WelcomeQueueController extends PagedListController<WelcomeQueueRow> {
  factory WelcomeQueueController(WelcomeEmailPort port,
          {ListQueryStore? store}) =>
      WelcomeQueueController._(_QueueSource(port), store);

  WelcomeQueueController._(this._source, ListQueryStore? store)
      : super(
            fetch: _source.page,
            initialQuery: const ListQuery(sort: ListSort('checkIn')),
            store: store,
            storeKey: store == null ? null : 'welcome-emails');

  final _QueueSource _source;

  /// Every pending stay, whatever the filters; `null` while unknown.
  int? get count => error == null ? _source.last?.rows.length : null;

  OfficeHours? get officeHours => _source.last?.officeHours;
}

class _QueueSource {
  _QueueSource(this._port);

  final WelcomeEmailPort _port;
  WelcomeQueue? last;

  Future<PagedResult<WelcomeQueueRow>> page(ListQuery query) async {
    final queue = last = await _port.welcomeQueue();
    final rows = queue.rows.where((r) => _matches(r, query)).toList();
    _sort(rows, query.sort);
    return PagedResult(
      items: rows
          .skip((query.page - 1) * query.pageSize)
          .take(query.pageSize)
          .toList(),
      page: query.page,
      pageSize: query.pageSize,
      total: rows.length,
    );
  }

  static bool _matches(WelcomeQueueRow r, ListQuery query) {
    final q = query.q.trim().toLowerCase();
    final state = query.filters['state'];
    final source = query.filters['source'];
    return (state == null || r.state.wire == state) &&
        (source == null || r.source.source.wire == source) &&
        '${r.guestName}\n${r.villaName}'.toLowerCase().contains(q);
  }

  static void _sort(List<WelcomeQueueRow> rows, ListSort? sort) {
    if (sort == null) return;
    String value(WelcomeQueueRow r) => switch (sort.field) {
          'guestName' => r.guestName.toLowerCase(),
          'villaName' => r.villaName.toLowerCase(),
          _ => r.checkIn,
        };
    final sign = sort.direction == SortDirection.asc ? 1 : -1;
    rows.sort((a, b) => sign * value(a).compareTo(value(b)));
  }
}
