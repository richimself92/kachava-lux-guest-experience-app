import 'package:flutter/material.dart';

import '../../../core/admin_list_strings.dart';
import '../../../core/resort_time.dart';
import '../../../domain/admin_trip.dart' show TripDateRange;
import 'admin_table_column.dart';

/// The "Dates" filter of a list: quick [presets] around the resort day and
/// "Choose dates…", a calendar for any range (`from..to`, both included).
AdminListFilter dateRangeFilter({
  required String label,
  required List<AdminFilterOption> presets,
  required bool isEs,
}) =>
    AdminListFilter(
      key: TripDateRange.filterKey,
      label: label,
      options: presets,
      pick: AdminFilterPick(
        label: AdminListStrings(isEs).chooseDates,
        choose: _choose,
        describe: (value) => describeDateRange(value, isEs: isEs),
      ),
    );

/// "Dec 20 – Jan 5"; `null` for a value that is not a range.
String? describeDateRange(String value, {required bool isEs}) {
  final range = TripDateRange.parse(value);
  if (range == null) return null;
  String day(String d) => ResortTime.dayLabel(d, isEs: isEs);
  return '${day(range.from)} – ${day(range.to)}';
}

Future<String?> _choose(BuildContext context, String? current) async {
  final now = DateTime.now();
  final picked = await showDateRangePicker(
    context: context,
    firstDate: DateTime(now.year - 3),
    lastDate: DateTime(now.year + 3, 12, 31),
    initialDateRange: _initial(current),
  );
  if (picked == null) return null;
  return TripDateRange(
          ResortTime.isoDay(picked.start), ResortTime.isoDay(picked.end))
      .encode();
}

DateTimeRange? _initial(String? current) {
  final range = TripDateRange.parse(current);
  if (range == null) return null;
  return DateTimeRange(
      start: DateTime.parse(range.from), end: DateTime.parse(range.to));
}
