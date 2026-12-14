/// Environment configuration resolved via `--dart-define` or `--dart-define-from-file`.
class AdminAppConfig {
  const AdminAppConfig._();

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:3001/api/v1/admin',
  );

  /// `microsoft`: staff sign in with their Kachava Microsoft account
  /// (ADR-014). `silent` (local emulators only): the app signs in as
  /// [adminStaffEmail] with no sign-in screen.
  static const String authMode =
      String.fromEnvironment('ADMIN_AUTH_MODE', defaultValue: 'silent');

  static bool get usesMicrosoftSignIn => authMode == 'microsoft';

  /// Entra ID tenant (GUID) the Microsoft sign-in is limited to.
  static const String microsoftTenantId =
      String.fromEnvironment('MICROSOFT_TENANT_ID');

  /// Firebase Auth domain of the sign-in popup (`<project>.firebaseapp.com`).
  static const String firebaseAuthDomain =
      String.fromEnvironment('FIREBASE_AUTH_DOMAIN');

  /// Silent mode only: the technical identity the app signs in as.
  static const String adminStaffEmail = String.fromEnvironment(
    'ADMIN_STAFF_EMAIL',
    defaultValue: 'admin@kachavalux.com',
  );

  /// Firebase web config for the real-time signal listener (ADR-012).
  /// Any of the first five empty disables real time (no crash).
  static const String firebaseApiKey =
      String.fromEnvironment('FIREBASE_API_KEY');
  static const String firebaseAppId = String.fromEnvironment('FIREBASE_APP_ID');
  static const String firebaseProjectId =
      String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const String firebaseMessagingSenderId =
      String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
  static const String firestoreDatabaseId =
      String.fromEnvironment('FIRESTORE_DATABASE_ID');

  /// `host:port` of the Firestore emulator (local only); empty in cloud.
  static const String firestoreEmulatorHost =
      String.fromEnvironment('FIRESTORE_EMULATOR_HOST');

  static bool get realtimeConfigured => [
        firebaseApiKey,
        firebaseAppId,
        firebaseProjectId,
        firebaseMessagingSenderId,
        firestoreDatabaseId,
      ].every((v) => v.isNotEmpty);
}
