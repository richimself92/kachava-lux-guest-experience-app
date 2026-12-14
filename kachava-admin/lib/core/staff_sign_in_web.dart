import 'package:firebase_auth/firebase_auth.dart';

import 'app_config.dart';
import 'firebase_app_web.dart';
import 'staff_sign_in_port.dart';

StaffSignInPort createPlatformStaffSignInPort() => _FirebaseMicrosoftSignIn();

/// Firebase Auth with the `microsoft.com` provider, restricted to the
/// Kachava Entra ID tenant (`MICROSOFT_TENANT_ID`).
class _FirebaseMicrosoftSignIn implements StaffSignInPort {
  Future<FirebaseAuth> _auth() async =>
      FirebaseAuth.instanceFor(app: await ensureFirebaseApp());

  @override
  Future<String?> currentIdToken({bool forceRefresh = false}) async {
    final auth = await _auth();
    // Firebase restores the persisted account asynchronously after a reload.
    final user = auth.currentUser ?? await auth.authStateChanges().first;
    return user?.getIdToken(forceRefresh);
  }

  @override
  Future<String> signInWithMicrosoft() async {
    final provider = MicrosoftAuthProvider()
      ..setCustomParameters({
        'prompt': 'select_account',
        if (AdminAppConfig.microsoftTenantId.isNotEmpty)
          'tenant': AdminAppConfig.microsoftTenantId,
      });
    try {
      final credential = await (await _auth()).signInWithPopup(provider);
      final token = await credential.user?.getIdToken();
      if (token == null) throw const StaffSignInCancelled();
      return token;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'popup-closed-by-user' ||
          e.code == 'cancelled-popup-request') {
        throw const StaffSignInCancelled();
      }
      rethrow;
    }
  }

  @override
  Future<void> signOut() async => (await _auth()).signOut();
}
