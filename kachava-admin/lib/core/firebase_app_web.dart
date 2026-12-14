import 'package:firebase_core/firebase_core.dart';

import 'app_config.dart';

Future<FirebaseApp>? _app;

/// The one Firebase app of the Command Center, shared by real time (ADR-012)
/// and staff sign-in (ADR-014): initializing it twice fails.
Future<FirebaseApp> ensureFirebaseApp() => _app ??= Firebase.apps.isNotEmpty
    ? Future.value(Firebase.app())
    : Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: AdminAppConfig.firebaseApiKey,
          appId: AdminAppConfig.firebaseAppId,
          messagingSenderId: AdminAppConfig.firebaseMessagingSenderId,
          projectId: AdminAppConfig.firebaseProjectId,
          authDomain: AdminAppConfig.firebaseAuthDomain,
        ),
      ).catchError((Object error) {
        _app = null; // Retried on the next call.
        throw error;
      });
