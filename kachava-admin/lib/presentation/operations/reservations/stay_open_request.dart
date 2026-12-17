/// Opens [stayId] in Reservations, once with its welcome dialog.
class StayOpenRequest {
  StayOpenRequest(this.stayId, {bool welcome = false}) : _welcome = welcome;

  final String stayId;
  bool _welcome;

  /// `true` only the first time it is asked for [id]: opening the same stay
  /// again later does not bring the dialog back.
  bool takeWelcome(String id) {
    if (!_welcome || id != stayId) return false;
    _welcome = false;
    return true;
  }
}
