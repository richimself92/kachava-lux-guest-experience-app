import '../core/platform/photo_picker.dart';
import '../data/guest_api.dart';
import 'portal_controller.dart';

/// Guest writes of the digital villa check-in, release waiver and express
/// check-out. Each succeeds only after the server confirms (then the stay is
/// read again); a failed step stops the ones after it.
class CheckInActions {
  const CheckInActions(this.controller);

  final PortalController controller;

  Future<ApiResult<void>> signWaiver(String fullName) =>
      controller.write((api, guest) => api.signWaiver(guest, fullName.trim()));

  /// Signs the waiver (when [waiverName] is given), uploads [idPhoto] (when
  /// picked), then completes the digital check-in.
  Future<ApiResult<void>> checkIn({String? waiverName, PickedPhoto? idPhoto}) =>
      controller.write((api, guest) async {
        if (waiverName != null) {
          final signed = await api.signWaiver(guest, waiverName.trim());
          if (signed is ApiFailed<void>) return signed;
        }
        String? idPath;
        if (idPhoto != null) {
          final upload = await api.uploadIdDocument(guest, idPhoto);
          if (upload case ApiFailed(:final kind, :final message)) {
            return ApiFailed(kind, message);
          }
          idPath = (upload as ApiOk<String>).value;
        }
        return api.digitalCheckIn(guest, idDocumentStoragePath: idPath);
      });

  Future<ApiResult<void>> expressCheckOut() =>
      controller.write((api, guest) => api.expressCheckOut(guest));
}
