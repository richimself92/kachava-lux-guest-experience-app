import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_admin_dashboard/application/list_query_store.dart';
import 'package:kachava_admin_dashboard/application/resort_settings_controller.dart';
import 'package:kachava_admin_dashboard/core/admin_theme.dart';
import 'package:kachava_admin_dashboard/core/ops_strings.dart';
import 'package:kachava_admin_dashboard/domain/admin_settings.dart';
import 'package:kachava_admin_dashboard/domain/reservation.dart';
import 'package:kachava_admin_dashboard/presentation/operations/reservations/reservations_screen.dart';
import 'package:kachava_admin_dashboard/presentation/workspaces/settings_workspace.dart';

import '../support/fake_operations.dart';
import '../support/fake_resort_repositories.dart';

StayDetail _detail(ReservationRow row, Map<String, dynamic> checkIn) =>
    StayDetail.fromJson({
      'id': row.id,
      'guestName': row.guestName,
      'villaName': row.villaName,
      'status': row.status,
      'checkIn': row.checkIn,
      'checkOut': row.checkOut,
      ...checkIn,
    });

Future<void> _tapKey(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(Key(key)).first);
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key(key)).first);
  await tester.pumpAndSettle();
}

void main() {
  group('Settings: digital check-in', () {
    Future<FakeSettingsRepository> pump(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = FakeSettingsRepository(AdminSettings.fromJson({
        'checkInDaysBeforeArrival': 2,
        'autoCheckInRequiresCleanVilla': true,
      }));
      final controller = ResortSettingsController(repo);
      addTearDown(controller.dispose);
      await controller.load();
      await tester.pumpWidget(MaterialApp(
        theme: KachavaAdminTheme.build(),
        home: Scaffold(
          body: SettingsWorkspace(
              settings: controller, timeZones: testTimeZones, isEs: false),
        ),
      ));
      await tester.pumpAndSettle();
      return repo;
    }

    testWidgets(
        'window, ID upload, waiver, clean-villa gate and express '
        'check-out save with the form', (tester) async {
      final repo = await pump(tester);
      expect(find.text('Digital check-in'), findsOneWidget);

      await tester.enterText(
          find.byKey(const Key('settings-checkin-days')), '3');
      await _tapKey(tester, 'settings-checkin-id-upload');
      await _tapKey(tester, 'settings-checkin-waiver');
      await tester.enterText(
          find.byKey(const Key('settings-checkin-waiver-en')), 'I release');
      await tester.enterText(
          find.byKey(const Key('settings-checkin-waiver-es')), 'Libero');
      await _tapKey(tester, 'settings-checkin-clean-villa');
      await _tapKey(tester, 'settings-checkin-self-checkout');
      await _tapKey(tester, 'settings-save');

      final saved = repo.updates.single.toJson();
      expect(saved, containsPair('checkInDaysBeforeArrival', 3));
      expect(saved, containsPair('allowGuestIdUpload', true));
      expect(saved, containsPair('requireReleaseWaiver', true));
      expect(saved['releaseWaiverText'], {'en': 'I release', 'es': 'Libero'});
      expect(saved, containsPair('autoCheckInRequiresCleanVilla', false));
      expect(saved, containsPair('allowSelfCheckOut', true));
    });

    testWidgets('a required waiver needs its text in both languages',
        (tester) async {
      final repo = await pump(tester);
      await _tapKey(tester, 'settings-checkin-waiver');
      await _tapKey(tester, 'settings-save');
      expect(repo.updates, isEmpty);
      expect(find.text('Required'), findsWidgets);
    });
  });

  group('Reservation summary: check-in badges', () {
    late FakeReservationRepository reservations;

    Future<void> pump(WidgetTester tester, Map<String, dynamic> checkIn,
        {bool canViewId = true}) async {
      tester.view.physicalSize = const Size(1440, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      reservations = FakeReservationRepository()
        ..rows.add(testRow('stay_a', guest: 'Ana Ruiz'))
        ..idDocumentUrls['stay_a'] = 'https://signed.test/read/passport.jpg';
      reservations.details['stay_a'] =
          _detail(reservations.rows.single, checkIn);
      await tester.pumpWidget(MaterialApp(
        theme: KachavaAdminTheme.build(),
        home: Scaffold(
          body: ReservationsScreen(
            reservations: reservations,
            guests: FakeGuestRepository(),
            villas: FakeVillaRepository(),
            queries: ListQueryStore(),
            staff: const [testStaff],
            isEs: false,
            today: '2026-11-03',
            onOpenTrips: (_) {},
            canViewIdDocuments: canViewId,
          ),
        ),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('row-reservations-stay_a')));
      await tester.pumpAndSettle();
    }

    const completed = {
      'digitalCheckIn': {
        'status': 'COMPLETED',
        'outcome': 'VILLA_PREPARING',
        'completedAt': '2026-11-03T15:00:00.000Z',
        'idDocumentUploaded': true,
      },
      'releaseWaiver': {
        'signed': true,
        'signedByName': 'Ana Ruiz',
        'signedAt': '2026-11-03T14:00:00.000Z',
      },
      'selfCheckOutRequestedAt': '2026-11-07T10:00:00.000Z',
      'villaHousekeepingStatus': 'DIRTY',
    };

    testWidgets(
        'completed check-in, ID, waiver, villa housekeeping and '
        'express check-out show as badges', (tester) async {
      await pump(tester, completed);
      for (final text in [
        'Pre-check-in complete · Villa preparing',
        'ID uploaded',
        'Waiver signed · Ana Ruiz',
        'Villa housekeeping: Dirty',
        'Express check-out requested',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
    });

    testWidgets('HOST_ADMIN previews the ID through a signed link',
        (tester) async {
      await pump(tester, completed);
      await _tapKey(tester, 'reservation-view-id');
      expect(reservations.idDocumentRequests, ['stay_a']);
      final preview =
          tester.widget<Image>(find.byKey(const Key('id-document-preview')));
      expect((preview.image as NetworkImage).url,
          'https://signed.test/read/passport.jpg');
    });

    testWidgets('other roles see the badge but no preview', (tester) async {
      await pump(tester, completed, canViewId: false);
      expect(find.text('ID uploaded'), findsOneWidget);
      expect(find.byKey(const Key('reservation-view-id')), findsNothing);
    });

    testWidgets('not started and a clean villa', (tester) async {
      await pump(tester, {'villaHousekeepingStatus': 'CLEAN'});
      expect(find.text('Digital check-in: not started'), findsOneWidget);
      expect(find.text('Villa housekeeping: Clean'), findsOneWidget);
      expect(find.text('ID uploaded'), findsNothing);
      expect(find.textContaining('Waiver signed'), findsNothing);
    });
  });

  test('CHECKIN notifications are labelled Check-in', () {
    expect(const OpsStrings(false).categoryLabel('CHECKIN'), 'Check-in');
    expect(const OpsStrings(true).categoryLabel('CHECKIN'), 'Entrada');
  });
}
