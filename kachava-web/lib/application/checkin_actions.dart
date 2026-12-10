import '../data/guest_api.dart';
import '../domain/json_read.dart';
import 'check_in_party.dart';
import 'portal_controller.dart';

/// Guest writes of the digital villa check-in, release waiver and express
/// check-out. Each succeeds only after the server confirms (then the stay is
/// read again); a failed step stops the ones after it.
class CheckInActions {
  const CheckInActions(this.controller);

  final PortalController controller;

  Future<ApiResult<void>> signWaiver(String fullName) =>
      controller.write((api, guest) => api.signWaiver(guest, fullName.trim()));

  /// Signs the waiver (when [waiverName] is given), uploads every picked
  /// passport photo, then completes the digital check-in with the [party]
  /// (lead guest first). The first failure stops the steps after it.
  Future<ApiResult<void>> checkIn(
          {String? waiverName, required List<PartyGuestDraft> party}) =>
      controller.write((api, guest) async {
        if (waiverName != null) {
          final signed = await api.signWaiver(guest, waiverName.trim());
          if (signed is ApiFailed<void>) return signed;
        }
        final entries = <Json>[];
        for (final draft in party) {
          String? photoPath;
          final photo = draft.photo;
          if (photo != null) {
            final upload = await api.uploadIdDocument(guest, photo);
            if (upload case ApiFailed(:final kind, :final message)) {
              return ApiFailed(kind, message);
            }
            photoPath = (upload as ApiOk<String>).value;
          }
          entries.add(draft.toJson(photoPath));
        }
        return api.digitalCheckIn(guest, partyGuests: entries);
      });

  Future<ApiResult<void>> expressCheckOut() =>
      controller.write((api, guest) => api.expressCheckOut(guest));
}
