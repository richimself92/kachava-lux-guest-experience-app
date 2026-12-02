import 'json_read.dart';

/// Wire values of the guest's digital check-in outcome.
abstract final class CheckInOutcomeValues {
  static const String checkedIn = 'CHECKED_IN';
  static const String villaPreparing = 'VILLA_PREPARING';
  static const String awaitingArrival = 'AWAITING_ARRIVAL';
}

/// `StayDetail.digitalCheckIn`: the guest's digital check-in (the ID photo
/// itself is only reachable through the HOST_ADMIN signed preview).
class DigitalCheckInStatus {
  const DigitalCheckInStatus({
    this.completed = false,
    this.outcome,
    this.completedAt,
    this.idDocumentUploaded = false,
  });

  factory DigitalCheckInStatus.fromJson(Map<String, dynamic> json) =>
      DigitalCheckInStatus(
        completed: JsonRead.text(json, 'status') == 'COMPLETED',
        outcome: JsonRead.textOrNull(json, 'outcome'),
        completedAt:
            DateTime.tryParse(JsonRead.text(json, 'completedAt'))?.toUtc(),
        idDocumentUploaded: JsonRead.flag(json, 'idDocumentUploaded'),
      );

  final bool completed;

  /// One of [CheckInOutcomeValues] once completed.
  final String? outcome;
  final DateTime? completedAt;
  final bool idDocumentUploaded;
}

/// `StayDetail.releaseWaiver`: the guest's typed full-name signature.
class ReleaseWaiverStatus {
  const ReleaseWaiverStatus(
      {this.signed = false, this.signedByName, this.signedAt});

  factory ReleaseWaiverStatus.fromJson(Map<String, dynamic> json) =>
      ReleaseWaiverStatus(
        signed: JsonRead.flag(json, 'signed'),
        signedByName: JsonRead.textOrNull(json, 'signedByName'),
        signedAt: DateTime.tryParse(JsonRead.text(json, 'signedAt'))?.toUtc(),
      );

  final bool signed;
  final String? signedByName;
  final DateTime? signedAt;
}
