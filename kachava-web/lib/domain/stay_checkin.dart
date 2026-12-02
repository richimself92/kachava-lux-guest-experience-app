import 'catalog.dart';
import 'json_read.dart';
import 'stay.dart';

/// Digital villa check-in, release waiver and express check-out: the
/// resort's options (`checkInOptions`) and what the guest already did.
class StayCheckIn {
  const StayCheckIn({
    this.opensOn,
    this.allowIdUpload = false,
    this.requireWaiver = false,
    this.waiverText = LocalizedText.empty,
    this.allowSelfCheckOut = false,
    this.completed = false,
    this.outcome = '',
    this.idUploaded = false,
    this.waiverSigned = false,
    this.waiverSignedBy = '',
    this.selfCheckOutRequested = false,
  });

  factory StayCheckIn.fromJson(Json json) {
    final options = asJson(json['checkInOptions']);
    final status = asJson(json['digitalCheckIn']);
    final waiver = asJson(json['releaseWaiver']);
    return StayCheckIn(
      opensOn: _day(options['opensOn']),
      allowIdUpload: asBool(options['allowGuestIdUpload']),
      requireWaiver: asBool(options['requireReleaseWaiver']),
      waiverText: LocalizedText.fromJson(options['releaseWaiverText']),
      allowSelfCheckOut: asBool(options['allowSelfCheckOut']),
      completed: asString(status['status']) == 'COMPLETED',
      outcome: asString(status['outcome']),
      idUploaded: asBool(status['idDocumentUploaded']),
      waiverSigned: asBool(waiver['signed']),
      waiverSignedBy: asString(waiver['signedByName']),
      selfCheckOutRequested:
          asString(json['selfCheckOutRequestedAt']).isNotEmpty,
    );
  }

  static DateTime? _day(Object? raw) {
    final d = DateTime.tryParse(asString(raw));
    return d == null ? null : DateTime.utc(d.year, d.month, d.day);
  }

  /// First resort day the digital check-in can be done.
  final DateTime? opensOn;
  final bool allowIdUpload;
  final bool requireWaiver;
  final LocalizedText waiverText;
  final bool allowSelfCheckOut;
  final bool completed;

  /// `CHECKED_IN`, `VILLA_PREPARING` or `AWAITING_ARRIVAL` once completed.
  final String outcome;
  final bool idUploaded;
  final bool waiverSigned;
  final String waiverSignedBy;
  final bool selfCheckOutRequested;

  bool get villaPreparing => outcome == 'VILLA_PREPARING';

  /// The waiver still has to be signed before check-in.
  bool get needsWaiver => requireWaiver && !waiverSigned;

  /// Before arrival, from [opensOn], until done (the server checks again).
  bool canCheckIn(DateTime today, StayPhase phase) {
    final opens = opensOn;
    return phase == StayPhase.preArrival &&
        !completed &&
        opens != null &&
        !today.isBefore(opens);
  }

  /// In house on the departure day, once, when the resort allows it.
  bool canCheckOut(DateTime today, StayPhase phase, DateTime? checkOut) =>
      allowSelfCheckOut &&
      phase == StayPhase.inStay &&
      !selfCheckOutRequested &&
      checkOut != null &&
      _sameDay(today, checkOut);

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
