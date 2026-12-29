import 'catalog.dart';
import 'service_questions.dart';
import 'stay.dart';

/// Chosen items per answer of the room question: option id → item ids.
typedef RoomChoices = Map<String, Set<String>>;

/// The question a PREFERENCE service is chosen per answer of: its only
/// question, a single choice (e.g. the bedroom of a pillow). Each answer then
/// gets its own items, saved as one booking per (item, answer) pair.
ServiceQuestion? roomQuestion(CatalogService s) {
  if (s.usageType != UsageType.preference || s.items.isEmpty) return null;
  if (s.questions.length != 1) return null;
  final q = s.questions.single;
  final single = q.type == QuestionType.choice && !q.perGuest;
  return single && q.showIfId == null ? q : null;
}

String? _answerOf(GuestBooking b, ServiceQuestion q) {
  final value = b.answers[q.id];
  return value is String && value.isNotEmpty ? value : null;
}

/// The saved bookings read back as answer → items.
RoomChoices roomChoicesOf(Iterable<GuestBooking> saved, ServiceQuestion q) {
  final rooms = <String, Set<String>>{};
  for (final b in saved) {
    final room = _answerOf(b, q);
    if (room == null || b.itemId == null) continue;
    rooms.putIfAbsent(room, () => {}).add(b.itemId!);
  }
  return rooms;
}

/// What turns [saved] into [wanted]: (item, answer) pairs to book, and the
/// bookings to withdraw (dropped pairs and older choices without an answer).
({List<(String, String)> add, List<GuestBooking> withdraw}) roomChanges(
    List<GuestBooking> saved, RoomChoices wanted, ServiceQuestion q) {
  final have = roomChoicesOf(saved, q);
  return (
    add: [
      for (final MapEntry(key: room, value: items) in wanted.entries)
        for (final item in items)
          if (!(have[room]?.contains(item) ?? false)) (item, room)
    ],
    withdraw: [
      for (final b in saved)
        if (!(wanted[_answerOf(b, q)]?.contains(b.itemId) ?? false)) b
    ],
  );
}

/// The answer label of [b] (e.g. "Master Bedroom"), when [s] is chosen per
/// answer.
LocalizedText? roomLabelOf(GuestBooking b, CatalogService s) {
  final q = roomQuestion(s);
  if (q == null) return null;
  final id = _answerOf(b, q);
  return q.options.where((o) => o.id == id).firstOrNull?.label;
}
