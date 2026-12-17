import 'json_read.dart';

/// Office hours of the resort, `HH:mm` resort time, every day. Outside them
/// staff are warned before sending a welcome email, never blocked.
class OfficeHours {
  const OfficeHours({required this.start, required this.end, this.open = true});

  /// `null` when absent or incomplete (no time zone, an older server).
  static OfficeHours? tryParse(Object? value) {
    if (value is! Map) return null;
    final json = Map<String, dynamic>.from(value);
    final start = JsonRead.text(json, 'start');
    final end = JsonRead.text(json, 'end');
    if (start.isEmpty || end.isEmpty) return null;
    return OfficeHours(
        start: start,
        end: end,
        open: JsonRead.flag(json, 'open', fallback: true));
  }

  final String start;
  final String end;

  /// Whether it is office time now, by the server clock.
  final bool open;

  Map<String, dynamic> toJson() => {'start': start, 'end': end};
}
