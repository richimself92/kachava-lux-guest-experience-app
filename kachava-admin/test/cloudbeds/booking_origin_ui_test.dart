import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_admin_dashboard/application/list_query_store.dart';
import 'package:kachava_admin_dashboard/core/admin_theme.dart';
import 'package:kachava_admin_dashboard/domain/pms.dart';
import 'package:kachava_admin_dashboard/domain/reservation.dart';
import 'package:kachava_admin_dashboard/presentation/components/components.dart';
import 'package:kachava_admin_dashboard/presentation/operations/reservations/reservations_screen.dart';

import '../support/fake_operations.dart';
import '../support/fake_pms.dart';
import '../support/fake_resort_repositories.dart';

const _expedia = BookingOrigin(BookingChannel.ota, 'Expedia');
const _walkIn = BookingOrigin(BookingChannel.direct, 'Walk-In');
const _manual = BookingOrigin(BookingChannel.manual, 'Kachava');

StayDetail _detail(ReservationRow row, {StayPmsLink? pms}) {
  final base = testDetail(row);
  return StayDetail(
    row: row,
    nights: base.nights,
    guestsCount: base.guestsCount,
    email: base.email,
    phone: base.phone,
    language: base.language,
    occasion: base.occasion,
    resortHostStaffId: null,
    wifiSsid: base.wifiSsid,
    wifiPassword: base.wifiPassword,
    internalNotes: '',
    cancellationReason: null,
    statusHistory: const [],
    pms: pms,
  );
}

void main() {
  late FakeReservationRepository reservations;
  late FakePmsRepository pms;

  setUp(() {
    reservations = FakeReservationRepository()
      ..rows.addAll([
        testRow('stay_a', guest: 'Ana Ruiz', origin: _expedia),
        testRow('stay_b',
            guest: 'Bruno Diaz',
            origin: _walkIn,
            source: const StaySource(needsReview: true)),
        testRow('stay_c', guest: 'Carla Gomez', origin: _manual),
        testRow('stay_d', guest: 'Dora Paz'),
      ]);
    pms = FakePmsRepository();
  });

  Future<void> pump(WidgetTester tester,
      {bool isEs = false, bool withPms = false}) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: KachavaAdminTheme.build(),
      home: Scaffold(
        body: ReservationsScreen(
          reservations: reservations,
          guests: FakeGuestRepository(),
          villas: FakeVillaRepository(generatedVillas(2)),
          queries: ListQueryStore(),
          staff: const [testStaff],
          isEs: isEs,
          today: '2026-11-03',
          pms: withPms ? pms : null,
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Finder inRow(String id, String text) => find.descendant(
      of: find.byKey(Key('row-reservations-$id')), matching: find.text(text));

  group('reservations list', () {
    testWidgets('Origin column: text per channel, dash when unknown',
        (tester) async {
      await pump(tester);
      expect(find.text('ORIGIN'), findsOneWidget);
      expect(inRow('stay_a', 'Expedia · OTA'), findsOneWidget);
      expect(inRow('stay_b', 'Walk-In · Direct'), findsOneWidget);
      expect(inRow('stay_c', 'Kachava (manual)'), findsOneWidget);
      expect(inRow('stay_d', '—'), findsOneWidget);
      expect(
          find.descendant(
              of: find.byKey(const Key('row-reservations-stay_a')),
              matching: find.byType(Icon)),
          findsOneWidget);
    });

    testWidgets('the Origin header explains the channels in a tooltip',
        (tester) async {
      await pump(tester);
      final tooltip = tester.widget<InfoTooltip>(find.byType(InfoTooltip));
      expect(tooltip.message, contains('KACHAVAVPO'));
      expect(tooltip.message, contains('Expedia'));
    });

    testWidgets('origin filter sends origin=', (tester) async {
      await pump(tester);
      await tester.tap(find.byKey(const Key('filters-reservations')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('filter-sheet-origin')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('VPO').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('filter-sheet-apply')));
      await tester.pumpAndSettle();
      expect(reservations.queries.last.filters['origin'], 'VPO');
      expect(reservations.queries.last.toQueryParameters()['origin'], 'VPO');
    });

    testWidgets('an unmapped Cloudbeds source is flagged in its row',
        (tester) async {
      await pump(tester);
      expect(find.byKey(const Key('source-review-stay_b')), findsOneWidget);
      expect(find.byKey(const Key('source-review-stay_a')), findsNothing);
      expect(find.byTooltip('Review source'), findsOneWidget);
    });

    testWidgets('source filter sends source=', (tester) async {
      await pump(tester);
      await tester.tap(find.byKey(const Key('filters-reservations')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('filter-sheet-source')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Marketing agency').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('filter-sheet-apply')));
      await tester.pumpAndSettle();
      expect(reservations.queries.last.filters['source'], 'MARKETING_AGENCY');
    });

    testWidgets('Spanish: Directo and Origen', (tester) async {
      await pump(tester, isEs: true);
      expect(find.text('ORIGEN'), findsOneWidget);
      expect(inRow('stay_b', 'Walk-In · Directo'), findsOneWidget);
    });
  });

  group('stay detail', () {
    Future<void> open(WidgetTester tester, String id) async {
      await pump(tester);
      await tester.tap(find.byKey(Key('row-reservations-$id')));
      await tester.pumpAndSettle();
    }

    Finder originLine() => find.byKey(const Key('stay-origin'));

    testWidgets('OTA stay: Origin line next to the Cloudbeds chip',
        (tester) async {
      reservations.details['stay_a'] = _detail(reservations.rows.first,
          pms: const StayPmsLink(
              provider: 'CLOUDBEDS', reservationId: 'CB-1001'));
      await open(tester, 'stay_a');
      expect(find.text('Cloudbeds #CB-1001'), findsOneWidget);
      expect(find.descendant(of: originLine(), matching: find.text('Origin')),
          findsOneWidget);
      expect(
          find.descendant(
              of: originLine(), matching: find.text('Expedia (OTA)')),
          findsOneWidget);
    });

    testWidgets('manual stay: Origin Kachava (manual), no chip',
        (tester) async {
      reservations.details['stay_c'] = _detail(reservations.rows[2]);
      await open(tester, 'stay_c');
      expect(find.byKey(const Key('stay-pms-chip')), findsNothing);
      expect(
          find.descendant(
              of: originLine(), matching: find.text('Kachava (manual)')),
          findsOneWidget);
    });
  });

  group('To assign inbox', () {
    setUp(() => pms.rows.addAll([
          testPmsReservation('CB-1',
              guest: 'Ana Ruiz',
              origin: const BookingOrigin(BookingChannel.ota, 'Expedia')),
          testPmsReservation('CB-2', guest: 'Bruno Diaz'),
        ]));

    Future<void> openInbox(WidgetTester tester) async {
      await pump(tester, withPms: true);
      await tester.tap(find.byKey(const Key('reservations-tab-assign')));
      await tester.pumpAndSettle();
    }

    Finder inInbox(String id, String text) => find.descendant(
        of: find.byKey(Key('row-pms-reservations-$id')),
        matching: find.text(text));

    testWidgets('Source uses the origin text; sourceName without origin',
        (tester) async {
      await openInbox(tester);
      expect(inInbox('CB-1', 'Expedia · OTA'), findsOneWidget);
      expect(inInbox('CB-2', 'Booking.com'), findsOneWidget);
    });

    testWidgets('assign panel Source fact uses the origin text',
        (tester) async {
      await openInbox(tester);
      await tester.tap(find.byKey(const Key('row-pms-reservations-CB-1')));
      await tester.pumpAndSettle();
      expect(
          find.descendant(
              of: find.byKey(const Key('pms-assign')),
              matching: find.text('Expedia · OTA')),
          findsOneWidget);
    });
  });
}
