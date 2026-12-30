import '../domain/uploads.dart';

/// The signed image upload chain (pick, sign, send) for a screen outside
/// the Services catalog, e.g. a staff profile photo.
class ImageUploadDeps {
  const ImageUploadDeps({
    required this.signer,
    required this.transport,
    required this.picker,
  });

  final UploadSigner signer;
  final SignedUploadTransport transport;
  final ImageFilePicker picker;
}
