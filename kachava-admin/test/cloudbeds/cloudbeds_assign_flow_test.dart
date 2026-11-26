import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_admin_dashboard/application/list_query_store.dart';
import 'package:kachava_admin_dashboard/core/admin_theme.dart';
import 'package:kachava_admin_dashboard/domain/pms.dart';
import 'package:kachava_admin_dashboard/presentation/operations/reservations/reservations_screen.dart';

import '../support/fake_operations.dart';
import '../support/fake_pms.dart';
import '../support/fake_resort_repositories.dart';

/// Amendment 1: "this came from Cloudbeds, pick the villa, here is the
/// suggested one, one click".
void main() {
  late FakeReservationRepository reservations;
  late FakePmsRepository pms;
  late FakeVillaRepository villas;

  setUp(() {
    reservations = FakeReservationRepository();
    villas = FakeVillaRepository(generatedVillas(3));
    pms = FakePmsRepository()
      ..rows.addAll([
        testPmsReservation('CB-1',
            guest: 'Carla Gomez', suggestedVillaId: 'v2', roomName: 'KAN(1)'),
        testPmsReservation('CB-2', guest: 'Bruno Diaz', checkIn: '2026-12-10'),
      ]);
  });

  Future<void> pump(WidgetTester tester, {bool isEs = false}) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: KachavaAdminTheme.build(),
      home: Scaffold(
        body: ReservationsScreen(
          reservations: reservations,
          guests: FakeGuestRepository(),
          villas: villas,
          queries: ListQueryStore(),
          staff: const [testStaff],
          isEs: isEs,
          today: '2026-11-25',
          pms: pms,
          canSyncPms: true,
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> openRow(WidgetTester tester, String id) async {
    await tester.tap(find.byKey(const Key('reservations-tab-assign')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('row-pms-reservations-$id')));
    await tester.pumpAndSettle();
  }

  FilledButton confirm(WidgetTester tester) =>
      tester.widget<FilledButton>(find.byKey(const Key('pms-assign-confirm')));

  testWidgets('hint, suggested villa pre-selected first, one click creates',
      (tester) async {
    await pump(tester);
    await openRow(tester, 'CB-1');
    expect(find.text('From Cloudbeds · choose the villa to create the stay'),
        findsOneWidget);
    expect(find.byKey(const Key('pms-assign-hint')), findsOneWidget);
    expect(find.byKey(const Key('pms-assign-suggested')), findsOneWidget);
    expect(find.text('Suggested from the Cloudbeds room'), findsOneWidget);
    final villaY =
        tester.getTopLeft(find.byKey(const Key('reservation-villa'))).dy;
    expect(villaY, lessThan(tester.getTopLeft(find.text('Cloudbeds')).dy));
    expect(
        villaY, lessThan(tester.getTopLeft(find.text('ana@example.com')).dy));
    expect(find.text('KAN(1) · Ocean Villa'), findsOneWidget);
    expect(find.text('Create stay'), findsOneWidget);
    expect(confirm(tester).onPressed, isNotNull);

    await tester.tap(find.byKey(const Key('pms-assign-confirm')));
    await tester.pumpAndSettle();
    expect(pms.assignments, [('CB-1', 'v2')]);
    expect(find.text('Stay created in Villa 02'), findsOneWidget);
  });

  testWidgets('choosing another villa drops the suggestion caption',
      (tester) async {
    await pump(tester);
    await openRow(tester, 'CB-1');
    await tester.tap(find.byKey(const Key('reservation-villa')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Villa 03').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pms-assign-suggested')), findsNothing);
    await tester.tap(find.byKey(const Key('pms-assign-confirm')));
    await tester.pumpAndSettle();
    expect(pms.assignments, [('CB-1', 'v3')]);
  });

  testWidgets('a suggested villa not free on those nights is not pre-selected',
      (tester) async {
    villas.bookedByRange['2026-12-01/2026-12-05'] = {'v2'};
    await pump(tester);
    await openRow(tester, 'CB-1');
    expect(find.byKey(const Key('pms-assign-suggested')), findsNothing);
    expect(confirm(tester).onPressed, isNull);
  });

  testWidgets('no suggestion: nothing pre-selected', (tester) async {
    await pump(tester);
    await openRow(tester, 'CB-2');
    expect(find.byKey(const Key('pms-assign-suggested')), findsNothing);
    expect(confirm(tester).onPressed, isNull);
  });

  testWidgets('inbox column "Suggested villa" shows the name or —',
      (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const Key('reservations-tab-assign')));
    await tester.pumpAndSettle();
    expect(find.text('SUGGESTED VILLA'), findsOneWidget);
    expect(
        find.descendant(
            of: find.byKey(const Key('row-pms-reservations-CB-1')),
            matching: find.text('Villa 02')),
        findsOneWidget);
    expect(
        find.descendant(
            of: find.byKey(const Key('row-pms-reservations-CB-2')),
            matching: find.text('—')),
        findsWidgets);
  });

  testWidgets('a sync with new pending offers "See N to assign"',
      (tester) async {
    pms.summary = const PmsSyncSummary(newPending: 2);
    await pump(tester);
    await tester.tap(find.byKey(const Key('pms-sync')));
    await tester.pumpAndSettle();
    expect(find.text('See 2 to assign'), findsOneWidget);
    await tester.tap(find.byKey(const Key('pms-see-pending')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('row-pms-reservations-CB-1')), findsOneWidget);
    expect(find.text('To assign (2)'), findsOneWidget);
    expect(find.byKey(const Key('pms-see-pending')), findsNothing);
  });

  testWidgets('a sync without new pending has no shortcut', (tester) async {
    pms.summary = const PmsSyncSummary(updated: 1);
    await pump(tester);
    await tester.tap(find.byKey(const Key('pms-sync')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pms-see-pending')), findsNothing);
  });

  testWidgets('Spanish copy', (tester) async {
    pms.summary = const PmsSyncSummary(newPending: 1);
    await pump(tester, isEs: true);
    await tester.tap(find.byKey(const Key('pms-sync')));
    await tester.pumpAndSettle();
    expect(find.text('Ver 1 por asignar'), findsOneWidget);
    await openRow(tester, 'CB-1');
    expect(find.text('De Cloudbeds · elige la villa para crear la estancia'),
        findsOneWidget);
    expect(
        find.text('Sugerida por la habitación de Cloudbeds'), findsOneWidget);
    expect(find.text('Crear estancia'), findsOneWidget);
    expect(find.text('VILLA SUGERIDA'), findsOneWidget);
  });
}
