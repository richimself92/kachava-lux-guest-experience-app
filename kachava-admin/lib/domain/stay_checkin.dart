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
    this.partyGuests = const [],
  });

  factory DigitalCheckInStatus.fromJson(Map<String, dynamic> json) =>
      DigitalCheckInStatus(
        completed: JsonRead.text(json, 'status') == 'COMPLETED',
        outcome: JsonRead.textOrNull(json, 'outcome'),
        completedAt:
            DateTime.tryParse(JsonRead.text(json, 'completedAt'))?.toUtc(),
        idDocumentUploaded: JsonRead.flag(json, 'idDocumentUploaded'),
        partyGuests: [
          for (final g in (json['partyGuests'] as List?) ?? const [])
            if (g is Map<String, dynamic>) PartyGuestView.fromJson(g),
        ],
      );

  final bool completed;

  /// One of [CheckInOutcomeValues] once completed.
  final String? outcome;
  final DateTime? completedAt;
  final bool idDocumentUploaded;

  /// Everyone the guest registered, lead guest first (index = `?guest=`).
  final List<PartyGuestView> partyGuests;
}

/// One registered person of the reservation; the passport photo itself is
/// only reachable through the HOST_ADMIN signed preview.
class PartyGuestView {
  const PartyGuestView({
    required this.fullName,
    this.nationality = '',
    this.dateOfBirth,
    this.passportNumber = '',
    this.hasPassportPhoto = false,
  });

  factory PartyGuestView.fromJson(Map<String, dynamic> json) => PartyGuestView(
        fullName: JsonRead.text(json, 'fullName'),
        nationality: JsonRead.text(json, 'nationality'),
        dateOfBirth: JsonRead.textOrNull(json, 'dateOfBirth'),
        passportNumber: JsonRead.text(json, 'passportNumber'),
        hasPassportPhoto: JsonRead.flag(json, 'hasPassportPhoto'),
      );

  final String fullName;
  final String nationality;

  /// YYYY-MM-DD, or null when not given.
  final String? dateOfBirth;
  final String passportNumber;
  final bool hasPassportPhoto;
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
