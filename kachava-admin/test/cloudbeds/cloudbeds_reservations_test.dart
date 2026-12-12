import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_admin_dashboard/application/list_query_store.dart';
import 'package:kachava_admin_dashboard/application/resort_settings_controller.dart';
import 'package:kachava_admin_dashboard/core/admin_theme.dart';
import 'package:kachava_admin_dashboard/domain/admin_settings.dart';
import 'package:kachava_admin_dashboard/domain/pms.dart';
import 'package:kachava_admin_dashboard/domain/reservation.dart';
import 'package:kachava_admin_dashboard/presentation/operations/reservations/reservations_screen.dart';

import '../support/fake_operations.dart';
import '../support/fake_pms.dart';
import '../support/fake_resort_repositories.dart';

final DateTime _now = DateTime.utc(2026, 11, 25, 15, 5);

void main() {
  late FakeReservationRepository reservations;
  late FakePmsRepository pms;
  late FakeSettingsRepository settingsRepo;
  late ResortSettingsController settings;

  setUp(() {
    reservations = FakeReservationRepository()
      ..rows.add(testRow('stay_a', guest: 'Ana Ruiz'));
    pms = FakePmsRepository()
      ..rows.addAll([
        testPmsReservation('CB-2', guest: 'Bruno Diaz', checkIn: '2026-12-10'),
        testPmsReservation('CB-1', guest: 'Carla Gomez'),
      ]);
    settingsRepo = FakeSettingsRepository(AdminSettings(
        pms: PmsSettings(
            configured: true, lastSyncAt: DateTime.utc(2026, 11, 25, 15))));
    settings = ResortSettingsController(settingsRepo);
  });

  tearDown(() => settings.dispose());

  Future<void> pump(WidgetTester tester,
      {bool canSync = true, bool isEs = false}) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await settings.load();
    await tester.pumpWidget(MaterialApp(
      theme: KachavaAdminTheme.build(),
      home: Scaffold(
        body: ReservationsScreen(
          reservations: reservations,
          guests: FakeGuestRepository(),
          villas: FakeVillaRepository(generatedVillas(3)),
          queries: ListQueryStore(),
          staff: const [testStaff],
          isEs: isEs,
          today: '2026-11-25',
          pms: pms,
          canSyncPms: canSync,
          settings: settings,
          clock: () => _now,
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> openInbox(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('reservations-tab-assign')));
    await tester.pumpAndSettle();
  }

  testWidgets('workspace key stays; tabs show the PENDING count',
      (tester) async {
    await pump(tester);
    expect(find.byKey(const Key('workspace-admin-stays')), findsOneWidget);
    expect(find.text('To assign (2)'), findsOneWidget);
    expect(find.byKey(const Key('row-reservations-stay_a')), findsOneWidget);
    expect(find.text('Last sync 5 min ago'), findsOneWidget);
  });

  testWidgets('HOST_ADMIN sync: progress, then the summary', (tester) async {
    pms.summary = const PmsSyncSummary(
        newPending: 3, updated: 2, cancelled: 1, conflicts: 0);
    pms.syncGate = Completer<void>();
    await pump(tester);
    await tester.tap(find.byKey(const Key('pms-sync')));
    await tester.pump();
    expect(find.byKey(const Key('pms-sync-progress')), findsOneWidget);
    pms.syncGate!.complete();
    await tester.pumpAndSettle();
    expect(pms.syncCalls, 1);
    expect(find.text('3 new to assign · 2 updated · 1 cancelled · 0 conflicts'),
        findsOneWidget);
    expect(settingsRepo.fetchCalls, greaterThan(1)); // last sync refreshed
  });

  testWidgets('staff without HOST_ADMIN see no sync button', (tester) async {
    await pump(tester, canSync: false);
    expect(find.byKey(const Key('pms-sync')), findsNothing);
    expect(find.text('Last sync 5 min ago'), findsOneWidget);
  });

  testWidgets('503 and 502 show one inline line', (tester) async {
    pms.syncError = const PmsNotConfiguredException();
    await pump(tester);
    await tester.tap(find.byKey(const Key('pms-sync')));
    await tester.pumpAndSettle();
    expect(find.text('Cloudbeds is not configured'), findsOneWidget);

    pms.syncError = const PmsSyncFailedException('Cloudbeds: invalid key');
    await tester.tap(find.byKey(const Key('pms-sync')));
    await tester.pumpAndSettle();
    expect(find.text('Cloudbeds: invalid key'), findsOneWidget);
  });

  testWidgets('To assign: sorted by check-in, searchable, paged',
      (tester) async {
    await pump(tester);
    await openInbox(tester);
    expect(pms.queries.last.sort?.wireValue, 'checkIn:asc');
    final carla = tester.getTopLeft(find.text('Carla Gomez')).dy;
    final bruno = tester.getTopLeft(find.text('Bruno Diaz')).dy;
    expect(carla, lessThan(bruno));
    expect(find.byKey(const Key('pager-pms-reservations')), findsOneWidget);

    await tester.enterText(
        find.byKey(const Key('search-pms-reservations')), 'bruno');
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    expect(pms.queries.last.q, 'bruno');
    expect(find.text('Carla Gomez'), findsNothing);
  });

  testWidgets('row panel: facts, assign villa, then open the new stay',
      (tester) async {
    await pump(tester);
    await openInbox(tester);
    await tester.tap(find.byKey(const Key('row-pms-reservations-CB-1')));
    await tester.pumpAndSettle();
    final panel = find.byKey(const Key('pms-assign'));
    for (final text in [
      'ana@example.com',
      '+52 998 000 0000',
      '2 / 1 child (age to confirm)',
      'Ocean Villa',
      'Booking.com',
      'Confirmed',
    ]) {
      expect(
          find.descendant(of: panel, matching: find.text(text)), findsOneWidget,
          reason: text);
    }
    await tester.tap(find.byKey(const Key('reservation-villa')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Villa 02').last);
    await tester.pumpAndSettle();
    reservations.rows.add(testRow('stay_1', guest: 'Carla Gomez'));
    await tester.tap(find.byKey(const Key('pms-assign-confirm')));
    await tester.pumpAndSettle();
    expect(pms.assignments, [('CB-1', 'v2')]);
    expect(find.byKey(const Key('reservation-detail')), findsOneWidget);
    expect(find.text('To assign (1)'), findsOneWidget);
  });

  testWidgets('children without ages: "2 / 1*" with a header tooltip',
      (tester) async {
    pms.rows.add(testPmsReservation('CB-3', guest: 'Dora Paz', children: 0));
    await pump(tester);
    await openInbox(tester);
    expect(find.text('2 / 1*'), findsNWidgets(2));
    expect(find.text('2 / 0'), findsOneWidget);
    expect(
        find.byTooltip("* Children's ages to confirm (only under 3 are free)"),
        findsOneWidget);
  });

  testWidgets('Spanish: children label in the panel', (tester) async {
    await pump(tester, isEs: true);
    await openInbox(tester);
    await tester.tap(find.byKey(const Key('row-pms-reservations-CB-1')));
    await tester.pumpAndSettle();
    expect(find.text('2 / 1 niño (edad por confirmar)'), findsOneWidget);
  });

  testWidgets('409 overlap shows the server text inline', (tester) async {
    pms.assignError =
        const ReservationRejectedException('Villa is booked on those nights');
    await pump(tester);
    await openInbox(tester);
    await tester.tap(find.byKey(const Key('row-pms-reservations-CB-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('reservation-villa')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Villa 01').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pms-assign-confirm')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pms-assign-error')), findsOneWidget);
    expect(find.text('Villa is booked on those nights'), findsOneWidget);
  });

  testWidgets('Spanish labels', (tester) async {
    await pump(tester, isEs: true);
    expect(find.text('Por asignar (2)'), findsOneWidget);
    expect(find.text('Sincronizar con Cloudbeds'), findsOneWidget);
    expect(find.text('Última sincronización hace 5 min'), findsOneWidget);
  });
}
