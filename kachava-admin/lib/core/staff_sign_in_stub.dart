import 'staff_sign_in_port.dart';

/// Non-web builds (tests, VM): nobody is signed in and sign-in is unsupported.
StaffSignInPort createPlatformStaffSignInPort() => const _UnsupportedSignIn();

class _UnsupportedSignIn implements StaffSignInPort {
  const _UnsupportedSignIn();

  @override
  Future<String?> currentIdToken({bool forceRefresh = false}) async => null;

  @override
  Future<String> signInWithMicrosoft() =>
      Future.error(UnsupportedError('Microsoft sign-in needs the web build'));

  @override
  Future<void> signOut() async {}
}
