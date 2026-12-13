import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_admin_dashboard/application/list_query_store.dart';
import 'package:kachava_admin_dashboard/core/admin_theme.dart';
import 'package:kachava_admin_dashboard/domain/admin_villa.dart';
import 'package:kachava_admin_dashboard/domain/reservation.dart';
import 'package:kachava_admin_dashboard/presentation/operations/reservations/reservations_screen.dart';

import '../support/fake_operations.dart';
import '../support/fake_resort_repositories.dart';

final AdminVilla _kuhul = AdminVilla.fromJson({
  'id': 'v101',
  'name': 'Villa 101',
  'category': 'Villa K’uhul — Divine',
  'capacity': 8,
  'maxAdults': 6,
  'maxChildrenUnder3': 2,
  'operationalStatus': 'AVAILABLE',
  'housekeepingStatus': 'CLEAN',
  'maintenanceStatus': 'OK',
  'isActive': true,
});

StayDetail _vpoDetail(ReservationRow row) => StayDetail(
      row: row,
      nights: 4,
      guestsCount: 3,
      email: '',
      phone: '',
      language: 'en',
      occasion: '',
      resortHostStaffId: null,
      wifiSsid: '',
      wifiPassword: '',
      internalNotes: '',
      cancellationReason: null,
      statusHistory: const [],
      ratePlan: RatePlan.vpo,
      adultsCount: 2,
      childrenUnder3Count: 1,
      reservationCode: 'KL-1',
      packageEntitlements: const [
        PackageEntitlement(
            serviceId: 'yacht',
            includedQuantity: 1,
            usedQuantity: 1,
            remainingQuantity: 0),
        PackageEntitlement(
            serviceId: 'breakfast',
            includedQuantity: 4,
            usedQuantity: 1,
            remainingQuantity: 3),
      ],
    );

void main() {
  late FakeReservationRepository reservations;

  setUp(() {
    reservations = FakeReservationRepository()
      ..rows.add(testRow('stay_a', guest: 'Ana Ruiz'));
    reservations.details['stay_a'] = _vpoDetail(reservations.rows.single);
  });

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: KachavaAdminTheme.build(),
      home: Scaffold(
        body: ReservationsScreen(
          reservations: reservations,
          guests: FakeGuestRepository(),
          villas: FakeVillaRepository([_kuhul]),
          queries: ListQueryStore(),
          staff: const [testStaff],
          isEs: false,
          today: '2026-11-03',
          onOpenTrips: (_) {},
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(Key(key)).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key(key)).first);
    await tester.pumpAndSettle();
  }

  Future<void> pick(WidgetTester tester, String key, String option) async {
    await tapKey(tester, key);
    await tester.tap(find.text(option).last);
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String key, String text) async {
    await tester.ensureVisible(find.byKey(Key(key)));
    await tester.enterText(find.byKey(Key(key)), text);
    await tester.pump();
  }

  testWidgets(
      'new reservation: rate plan, adults, under 3 and code; '
      'occupancy checked against the villa', (tester) async {
    await pump(tester);
    await tapKey(tester, 'primary-reservations');
    await type(tester, 'reservation-guest', 'Vera Package');
    await type(tester, 'reservation-check-in', '2026-12-20');
    await type(tester, 'reservation-check-out', '2026-12-24');
    await tester.pumpAndSettle();
    await pick(tester, 'reservation-villa', 'Villa 101');
    await pick(tester, 'reservation-rate-plan', 'VPO package');
    await type(tester, 'reservation-adults', '7');
    await type(tester, 'reservation-infants', '2');
    await type(tester, 'reservation-code', 'KL-9');
    await tapKey(tester, 'form-save');

    expect(find.text('At most 6 adults'), findsOneWidget);
    expect(reservations.creates, isEmpty);

    await type(tester, 'reservation-adults', '6');
    await tapKey(tester, 'form-save');
    expect(reservations.creates.single, {
      'guestName': 'Vera Package',
      'villaId': 'v101',
      'checkIn': '2026-12-20',
      'checkOut': '2026-12-24',
      'ratePlan': 'VPO',
      'adultsCount': 6,
      'childrenUnder3Count': 2,
      'reservationCode': 'KL-9',
    });
  });

  testWidgets('summary shows the package; rate plan and party are editable',
      (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const Key('row-reservations-stay_a')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('reservation-package')), findsOneWidget);
    expect(find.text('2 of 5 used'), findsOneWidget);
    expect(find.text('KL-1'), findsOneWidget);

    await pick(tester, 'reservation-rate-plan-edit', 'Standard rate');
    await type(tester, 'reservation-adults-edit', '3');
    await tapKey(tester, 'reservation-save');

    expect(
        reservations.patches.single.$2, containsPair('ratePlan', 'STANDARD'));
    expect(reservations.patches.single.$2, containsPair('adultsCount', 3));
  });
}
