import '../core/platform/photo_picker.dart';
import '../domain/json_read.dart';

/// One person of the reservation as the guest fills it in at check-in. The
/// every guest must be complete (one passport per person on the reservation).
class PartyGuestDraft {
  PartyGuestDraft({this.fullName = ''});

  String fullName;
  String nationality = '';
  DateTime? dateOfBirth;
  String passportNumber = '';
  PickedPhoto? photo;

  /// Every field (and the passport photo when the resort asks for one).
  bool isComplete({required bool photoRequired}) =>
      fullName.trim().isNotEmpty &&
      nationality.trim().isNotEmpty &&
      dateOfBirth != null &&
      passportNumber.trim().isNotEmpty &&
      (!photoRequired || photo != null);

  /// `partyGuests[]` entry, with the uploaded [photoPath] ('' = not given).
  Json toJson(String? photoPath) => {
        'fullName': fullName.trim(),
        'nationality': nationality.trim(),
        'dateOfBirth': dateOfBirth == null ? '' : isoDay(dateOfBirth!),
        'passportNumber': passportNumber.trim().toUpperCase(),
        'passportPhotoPath': photoPath,
      };

  static String isoDay(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${_two(d.month)}-${_two(d.day)}';

  static String _two(int n) => n.toString().padLeft(2, '0');
}

/// One draft per person on the reservation (at least one), the lead guest
/// prefilled with the reservation name.
List<PartyGuestDraft> partyDrafts(int guestsCount, String leadName) => [
      PartyGuestDraft(fullName: leadName.trim()),
      for (var i = 1; i < guestsCount; i++) PartyGuestDraft(),
    ];
