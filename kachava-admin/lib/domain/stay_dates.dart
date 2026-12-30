/// A reservation's arrival and departure days (`YYYY-MM-DD`), as list rows
/// of requests and trips carry them (`stayDates`).
class StayDates {
  const StayDates(this.checkIn, this.checkOut);

  final String checkIn;
  final String checkOut;

  /// `{checkIn, checkOut}`; `null` when absent or incomplete.
  static StayDates? fromJson(Object? json) {
    if (json is! Map) return null;
    final checkIn = json['checkIn'], checkOut = json['checkOut'];
    if (checkIn is! String || checkOut is! String) return null;
    if (checkIn.isEmpty || checkOut.isEmpty) return null;
    return StayDates(checkIn, checkOut);
  }

  @override
  bool operator ==(Object other) =>
      other is StayDates &&
      other.checkIn == checkIn &&
      other.checkOut == checkOut;

  @override
  int get hashCode => Object.hash(checkIn, checkOut);
}
