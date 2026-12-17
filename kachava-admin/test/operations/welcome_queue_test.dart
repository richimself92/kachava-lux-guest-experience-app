import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_admin_dashboard/application/list_query_store.dart';
import 'package:kachava_admin_dashboard/application/welcome_queue_controller.dart';
import 'package:kachava_admin_dashboard/core/admin_theme.dart';
import 'package:kachava_admin_dashboard/domain/realtime_change.dart';
import 'package:kachava_admin_dashboard/domain/reservation.dart';
import 'package:kachava_admin_dashboard/presentation/components/realtime_scope.dart';
import 'package:kachava_admin_dashboard/presentation/operations/reservations/reservations_pms_view.dart';
import 'package:kachava_admin_dashboard/presentation/operations/reservations/reservations_screen.dart';

import '../support/fake_operations.dart';
import '../support/fake_pms.dart';
import '../support/fake_resort_repositories.dart';

WelcomeQueueRow _row(String id, String guest, WelcomeQueueState state,
        {String checkIn = '2026-12-20',
        bool notConfirmed = false,
        ReservationSource source = ReservationSource.directStandard}) =>
    WelcomeQueueRow(
      stayId: id,
      guestName: guest,
      villaName: 'Casa Ceiba',
      checkIn: checkIn,
      checkOut: '2026-12-28',
      source: StaySource(source: source),
      state: state,
      notConfirmed: notConfirmed,
    );

const _closed = OfficeHours(start: '09:00', end: '18:00', open: false);

void main() {
  late FakeReservationRepository repo;
  late FakePmsRepository pms;
  late StreamController<RealtimeInvalidation> signals;

  setUp(() {
    repo = FakeReservationRepository()
      ..rows.addAll([
        testRow('stay_a', guest: 'Ana Ruiz'),
        testRow('stay_b', guest: 'Bruno Diaz'),
      ])
      ..queue = WelcomeQueue(officeHours: _closed, rows: [
        _row('stay_a', 'Ana Ruiz', WelcomeQueueState.toApprove),
        _row('stay_b', 'Bruno Diaz', WelcomeQueueState.askContact,
            checkIn: '2026-12-22', source: ReservationSource.ota),
      ])
      ..onPreview = (_) async => const WelcomePreview(
            channel: WelcomeChannel.email,
            to: 'ana@example.com',
            subject: 'Welcome',
            html: '<p>Hi</p>',
            text: '',
            configured: true,
            blocker: null,
          );
    pms = FakePmsRepository();
    signals = StreamController.broadcast();
    addTearDown(signals.close);
  });

  Future<void> pump(WidgetTester tester,
      {bool isEs = false,
      Size size = const Size(1440, 1000),
      String? section}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: KachavaAdminTheme.build(),
      home: AdminRealtimeScope(
        invalidations: signals.stream,
        child: Scaffold(
          body: ReservationsScreen(
            reservations: repo,
            guests: FakeGuestRepository(),
            villas: FakeVillaRepository(generatedVillas(3)),
            queries: ListQueryStore(),
            staff: const [testStaff],
            isEs: isEs,
            pms: pms,
            section: section,
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Finder k(String key) => find.byKey(Key(key));

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.tap(k(key));
    await tester.pumpAndSettle();
  }

  testWidgets('tab with count, columns, needs and the office hours line',
      (tester) async {
    await pump(tester);
    expect(find.text('Welcome emails (2)'), findsOneWidget);
    await tap(tester, 'reservations-tab-welcome');
    for (final label in ['GUEST', 'VILLA', 'ARRIVAL', 'SOURCE', 'NEEDS']) {
      expect(find.text(label), findsWidgets, reason: label);
    }
    expect(find.text('Approve and send'), findsOneWidget);
    expect(find.text('Ask for contact'), findsOneWidget);
    expect(find.text('Outside office hours (09:00-18:00)'), findsOneWidget);
  });

  testWidgets('search and filter', (tester) async {
    await pump(tester);
    await tap(tester, 'reservations-tab-welcome');
    expect(k('filter-welcome-emails-state'), findsOneWidget);
    expect(k('filter-welcome-emails-source'), findsOneWidget);
    expect(k('pager-welcome-emails'), findsOneWidget);
    await tester.enterText(k('search-welcome-emails'), 'bruno');
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    expect(k('row-welcome-emails-stay_b'), findsOneWidget);
    expect(k('row-welcome-emails-stay_a'), findsNothing);
    expect(find.text('Welcome emails (2)'), findsOneWidget,
        reason: 'the count ignores the filters');
  });

  testWidgets('a row opens its stay with the dialog, only once',
      (tester) async {
    await pump(tester);
    await tap(tester, 'reservations-tab-welcome');
    await tap(tester, 'row-welcome-emails-stay_a');
    expect(k('welcome-email-dialog'), findsOneWidget);
    await tap(tester, 'welcome-email-cancel');
    expect(k('reservation-detail'), findsOneWidget);
    await tap(tester, 'detail-panel-close');
    await tap(tester, 'row-reservations-stay_a');
    expect(k('reservation-detail'), findsOneWidget);
    expect(k('welcome-email-dialog'), findsNothing);

    await tap(tester, 'reservations-tab-welcome');
    await tap(tester, 'reservations-tab-all');
    expect(k('welcome-email-dialog'), findsNothing);
    await tap(tester, 'reservations-tab-welcome');
    await tap(tester, 'row-welcome-emails-stay_a');
    expect(k('welcome-email-dialog'), findsOneWidget);
  });

  testWidgets('a row on a phone opens the stay and the dialog', (tester) async {
    await pump(tester, size: const Size(390, 844), isEs: true);
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(k('reservations-tab-welcome'));
    await tap(tester, 'reservations-tab-welcome');
    expect(find.text('Emails de bienvenida (2)'), findsOneWidget);
    await tester.tap(find.text('Ana Ruiz'));
    await tester.pumpAndSettle();
    expect(k('welcome-email-dialog'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Create stay goes straight to the welcome dialog',
      (tester) async {
    pms.rows.add(testPmsReservation('CB-1', suggestedVillaId: 'v2'));
    repo.rows.add(testRow('stay_1', guest: 'Carla Gomez'));
    await pump(tester);
    await tap(tester, 'reservations-tab-assign');
    await tap(tester, 'row-pms-reservations-CB-1');
    final reads = repo.queueReads;
    await tap(tester, 'pms-assign-confirm');
    expect(k('reservation-detail'), findsOneWidget);
    expect(k('welcome-email-dialog'), findsOneWidget);
    expect(repo.queueReads, greaterThan(reads));
  });

  testWidgets('a signal refreshes the queue, on and off screen',
      (tester) async {
    await pump(tester);
    Future<void> signal() async {
      signals.add(RealtimeInvalidation(
          const [RealtimeChange(scope: 'stay', topic: RealtimeTopic.stay)]));
      await tester.pumpAndSettle();
    }

    repo.queue = WelcomeQueue(
        officeHours: null,
        rows: [_row('stay_a', 'Ana Ruiz', WelcomeQueueState.linkChanged)]);
    await signal();
    expect(find.text('Welcome emails (1)'), findsOneWidget);
    await tap(tester, 'reservations-tab-welcome');
    expect(k('welcome-email-office-hours'), findsNothing);
    final reads = repo.queueReads;
    repo.queue = const WelcomeQueue(officeHours: null, rows: []);
    await signal();
    expect(repo.queueReads, reads + 1);
    expect(find.text('Nothing to approve'), findsOneWidget);
  });

  testWidgets('the assign section opens "To assign"', (tester) async {
    pms.rows.add(testPmsReservation('CB-1'));
    await pump(tester, section: ReservationsPmsView.assignSection);
    expect(k('row-pms-reservations-CB-1'), findsOneWidget);
  });

  test('pages, sorts and filters what the server sent', () async {
    repo.queue = WelcomeQueue(officeHours: null, rows: [
      for (var i = 0; i < 30; i++)
        _row('s$i', 'Guest ${'$i'.padLeft(2, '0')}',
            i.isEven ? WelcomeQueueState.noEmail : WelcomeQueueState.toApprove),
    ]);
    final c = WelcomeQueueController(repo);
    addTearDown(c.dispose);
    await c.load();
    expect((c.items.length, c.result!.total, c.count), (25, 30, 30));
    await c.nextPage();
    expect(c.items, hasLength(5));
    await c.setFilter('state', 'NO_EMAIL');
    expect((c.result!.total, c.count), (15, 30));
    await c.toggleSort('guestName');
    await c.toggleSort('guestName');
    expect(c.items.first.guestName, 'Guest 28');
  });

  for (final size in const [Size(1280, 800), Size(390, 844)]) {
    testWidgets('warns of unconfirmed bookings at ${size.width}',
        (tester) async {
      repo.queue = WelcomeQueue(officeHours: null, rows: [
        _row('stay_a', 'Ana Ruiz', WelcomeQueueState.linkChanged,
            notConfirmed: true),
        _row('stay_b', 'Bruno Diaz', WelcomeQueueState.toApprove),
      ]);
      await pump(tester, size: size);
      await tester.ensureVisible(k('reservations-tab-welcome'));
      await tap(tester, 'reservations-tab-welcome');
      expect(find.textContaining('Not confirmed'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
