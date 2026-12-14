import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kachava_admin_dashboard/core/staff_sign_in_port.dart';
import 'package:kachava_admin_dashboard/data/admin_api_client.dart';
import 'package:kachava_admin_dashboard/domain/admin_access_denied.dart';
import 'package:kachava_admin_dashboard/presentation/auth/staff_sign_in_gate.dart';

/// Firebase stand-in: [signedIn] is the account already on this browser.
class _FakeSignIn implements StaffSignInPort {
  _FakeSignIn({this.signedIn = false});

  bool signedIn;
  bool cancelPopup = false;
  int refreshes = 0;
  int signOuts = 0;

  @override
  Future<String?> currentIdToken({bool forceRefresh = false}) async {
    if (forceRefresh) refreshes++;
    return signedIn ? 'id-token-${refreshes + 1}' : null;
  }

  @override
  Future<String> signInWithMicrosoft() async {
    if (cancelPopup) throw const StaffSignInCancelled();
    signedIn = true;
    return 'id-token-popup';
  }

  @override
  Future<void> signOut() async {
    signedIn = false;
    signOuts++;
  }
}

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status,
        headers: {'content-type': 'application/json; charset=utf-8'});

/// Backend: `/auth/microsoft` answers [exchangeStatus]; other calls need the
/// last issued bearer.
class _Backend {
  int exchangeStatus = 201;
  final idTokens = <String>[];
  int issued = 0;
  String? revoked;

  late final MockClient client = MockClient((request) async {
    if (request.url.path.endsWith('/auth/microsoft')) {
      idTokens.add((jsonDecode(request.body) as Map)['idToken'] as String);
      if (exchangeStatus != 201) {
        return _json(
            {'message': 'Your account is not registered as Kachava staff.'},
            exchangeStatus);
      }
      issued++;
      return _json({
        'success': true,
        'data': {
          'token': 'tok-$issued',
          'staff': {
            'staffId': 'stf_ana',
            'fullName': 'Ana Ruiz',
            'role': 'Resort Host'
          },
          'realtime': {'adminChannel': 'chan'},
        }
      }, 201);
    }
    if (request.url.path.endsWith('/auth/login')) return _json({}, 404);
    final auth = request.headers['Authorization'];
    if (auth == null || auth == 'Bearer $revoked') return _json({}, 401);
    return _json({
      'success': true,
      'data': {'unreadCount': 0, 'urgentUnreadCount': 0}
    });
  });
}

AdminApiClient _client(_Backend backend, _FakeSignIn signIn) => AdminApiClient(
    baseUrl: 'http://api.test/api/v1',
    httpClient: backend.client,
    signIn: signIn);

void main() {
  group('AdminApiClient with Microsoft sign-in', () {
    test('a restored Firebase account is exchanged for a staff session',
        () async {
      final backend = _Backend();
      final api = _client(backend, _FakeSignIn(signedIn: true));

      expect(await api.restoreSession(), isTrue);
      expect(backend.idTokens, ['id-token-1']);
      expect(api.session.token, 'tok-1');
      expect(api.session.staff?.fullName, 'Ana Ruiz');
    });

    test('nobody signed in: calls need an interactive sign-in', () async {
      final api = _client(_Backend(), _FakeSignIn());

      expect(await api.restoreSession(), isFalse);
      await expectLater(api.getJson('/notifications/unread-count'),
          throwsA(isA<AdminSignInRequiredException>()));
    });

    test('the popup signs in; a 403 is a terminal "not registered"', () async {
      final backend = _Backend()..exchangeStatus = 403;
      final api = _client(backend, _FakeSignIn());

      await expectLater(
          api.signInWithMicrosoft(),
          throwsA(isA<AdminAccessDenied>()
              .having((e) => '$e', 'message', contains('not registered'))));
      expect(backend.idTokens, ['id-token-popup']);
      expect(api.session.isAuthenticated, isFalse);
    });

    test('an expired staff token is renewed with a fresh ID token', () async {
      final backend = _Backend();
      final signIn = _FakeSignIn(signedIn: true);
      final api = _client(backend, signIn);
      await api.restoreSession();
      backend.revoked = 'tok-1';

      await api.getJson('/notifications/unread-count');

      expect(signIn.refreshes, 1);
      expect(api.session.token, 'tok-2');
    });

    test('sign out closes the session and the Firebase account', () async {
      final signIn = _FakeSignIn(signedIn: true);
      final api = _client(_Backend(), signIn);
      await api.restoreSession();

      await api.signOut();

      expect(api.session.isAuthenticated, isFalse);
      expect(signIn.signOuts, 1);
    });
  });

  group('StaffSignInGate', () {
    Future<void> pumpGate(WidgetTester tester, AdminApiClient api) async {
      await tester.pumpWidget(StaffSignInGate(
        api: api,
        enabled: true,
        isEs: false,
        child: const MaterialApp(
            home: Text('COMMAND CENTER', key: Key('the-app'))),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('without an account: the sign-in screen, then the app',
        (tester) async {
      final api = _client(_Backend(), _FakeSignIn());
      await pumpGate(tester, api);

      expect(find.byKey(const Key('the-app')), findsNothing);
      expect(find.text('Sign in with Microsoft'), findsOneWidget);
      await tester.tap(find.byKey(const Key('sign-in-microsoft')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('the-app')), findsOneWidget);
    });

    testWidgets('a restored account opens the app directly', (tester) async {
      await pumpGate(tester, _client(_Backend(), _FakeSignIn(signedIn: true)));

      expect(find.byKey(const Key('the-app')), findsOneWidget);
    });

    testWidgets('an account not in the roster gets one line, no app',
        (tester) async {
      final backend = _Backend()..exchangeStatus = 403;
      await pumpGate(tester, _client(backend, _FakeSignIn()));

      await tester.tap(find.byKey(const Key('sign-in-microsoft')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('sign-in-error')), findsOneWidget);
      expect(find.textContaining('not registered as staff'), findsOneWidget);
      expect(find.byKey(const Key('the-app')), findsNothing);
    });

    testWidgets('closing the popup keeps the sign-in screen, no error',
        (tester) async {
      final signIn = _FakeSignIn()..cancelPopup = true;
      await pumpGate(tester, _client(_Backend(), signIn));

      await tester.tap(find.byKey(const Key('sign-in-microsoft')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('sign-in-error')), findsNothing);
      expect(find.byKey(const Key('sign-in-microsoft')), findsOneWidget);
    });

    testWidgets('signing out from the app returns to the sign-in screen',
        (tester) async {
      final api = _client(_Backend(), _FakeSignIn(signedIn: true));
      await tester.pumpWidget(StaffSignInGate(
        api: api,
        enabled: true,
        isEs: false,
        child: MaterialApp(
            home: Builder(
                builder: (context) => TextButton(
                      key: const Key('sign-out'),
                      onPressed: StaffSignOutScope.of(context),
                      child: const Text('Sign out'),
                    ))),
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('sign-out')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('sign-in-microsoft')), findsOneWidget);
    });

    testWidgets('silent mode (local) shows the app at once', (tester) async {
      await tester.pumpWidget(StaffSignInGate(
        api: AdminApiClient(httpClient: _Backend().client),
        enabled: false,
        isEs: false,
        child: const MaterialApp(
            home: Text('COMMAND CENTER', key: Key('the-app'))),
      ));

      expect(find.byKey(const Key('the-app')), findsOneWidget);
    });
  });
}
