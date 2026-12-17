import 'package:flutter/foundation.dart';

import '../domain/reservation.dart';

/// The welcome of one stay: sends its email, keeps the staff mark and the
/// guest's address, and holds what the server last confirmed.
/// It belongs to the stay panel, so closing the dialog does not lose a send
/// under way.
class WelcomeEmailSender extends ChangeNotifier {
  WelcomeEmailSender({
    required this.port,
    required this.stayId,
    required Future<void> Function() reloadStay,
  }) : _reloadStay = reloadStay;

  final ReservationRepository port;
  final String stayId;
  final Future<void> Function() _reloadStay;

  WelcomeEmailRecord? _record;
  WelcomeMark? _mark;
  bool _sending = false;
  bool _disposed = false;

  WelcomeEmailRecord? get record => _record;
  WelcomeMark? get mark => _mark;
  bool get sending => _sending;

  /// The server refuses a second email unless staff confirm the resend.
  bool get needsResend => _record?.mayBeDelivered ?? false;

  /// The stay was (re)loaded.
  void sync(WelcomeEmailRecord? record, WelcomeMark? mark) {
    _record = record;
    _mark = mark;
    _notify();
  }

  /// `null` = the server confirmed it. The stay is reloaded after every
  /// attempt; one send at a time.
  Future<WelcomeSendFailure?> send(WelcomeDraft draft,
      {required String to, required bool resend}) async {
    if (_sending) return WelcomeSendFailure.conflict;
    _sending = true;
    _notify();
    WelcomeSendFailure? failure;
    try {
      _record =
          await port.sendWelcomeEmail(stayId, draft, to: to, resend: resend);
    } on WelcomeSendException catch (error) {
      failure = error.failure;
    } catch (_) {
      failure = WelcomeSendFailure.unconfirmed;
    }
    await _reloadStay();
    _sending = false;
    _notify();
    return failure;
  }

  /// Whether the server stored [kind] (`null` clears the mark).
  Future<bool> setMark(WelcomeMarkKind? kind) => _confirmed(() async {
        _mark = await port.markWelcome(stayId, kind);
      });

  /// Whether the server stored the guest's address.
  Future<bool> saveEmail(String email) =>
      _confirmed(() => port.update(stayId, ReservationPatch(email: email)));

  Future<bool> _confirmed(Future<void> Function() change) async {
    try {
      await change();
    } catch (error) {
      debugPrint('Welcome change failed: ${error.runtimeType}');
      return false;
    }
    _notify();
    await _reloadStay();
    return true;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
