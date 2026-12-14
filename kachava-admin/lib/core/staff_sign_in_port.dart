import 'staff_sign_in_stub.dart'
    if (dart.library.js_interop) 'staff_sign_in_web.dart';

/// Signs staff in with their Kachava Microsoft 365 account through Firebase
/// Authentication (ADR-014). The Command Center exchanges the Firebase ID
/// token for a staff session at `POST /admin/auth/microsoft`.
abstract interface class StaffSignInPort {
  /// The ID token of the account already signed in on this browser (Firebase
  /// keeps it across reloads), or null when nobody is signed in.
  Future<String?> currentIdToken({bool forceRefresh = false});

  /// Opens the Microsoft sign-in popup and returns the new ID token. Throws
  /// [StaffSignInCancelled] when the person closes it.
  Future<String> signInWithMicrosoft();

  Future<void> signOut();
}

class StaffSignInCancelled implements Exception {
  const StaffSignInCancelled();
}

/// The platform implementation (Firebase on web, unsupported elsewhere).
StaffSignInPort createStaffSignInPort() => createPlatformStaffSignInPort();
