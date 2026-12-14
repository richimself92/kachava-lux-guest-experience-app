import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_admin_dashboard/application/list_query_store.dart';
import 'package:kachava_admin_dashboard/core/admin_theme.dart';
import 'package:kachava_admin_dashboard/domain/admin_villa.dart';
import 'package:kachava_admin_dashboard/domain/catalog_values.dart';
import 'package:kachava_admin_dashboard/domain/reservation.dart';
import 'package:kachava_admin_dashboard/presentation/operations/reservations/reservations_screen.dart';

import '../support/fake_operations.dart';
import '../support/fake_resort_repositories.dart';

final AdminVilla _villa101 = AdminVilla.fromJson({
  'id': 'v101',
  'name': 'Villa 101',
  'category': 'KUHUL',
  'capacity': 8,
  'maxAdults': 6,
  'maxChildrenUnder3': 2,
  'operationalStatus': 'AVAILABLE',
  'housekeepingStatus': 'CLEAN',
  'maintenanceStatus': 'OK',
  'isActive': true,
});

StayDetail _vpoDetail(ReservationRow row, {bool review = false}) =>
    StayDetail(
      row: ReservationRow(
        id: row.id,
        guestName: row.guestName,
        villaId: row.villaId,
        villaName: row.villaName,
        checkIn: row.checkIn,
        checkOut: row.checkOut,
        status: row.status,
        resortHostName: row.resortHostName,
        magicLinkUrl: row.magicLinkUrl,
        source: StaySource(
            source: ReservationSource.directVpo, needsReview: review),
      ),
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
            serviceName: LocalizedText(en: 'Yacht', es: 'Yate'),
            includedQuantity: 1,
            usedQuantity: 1,
            remainingQuantity: 0),
        PackageEntitlement(
            serviceId: 'breakfast',
            serviceName: LocalizedText(en: 'Breakfast', es: 'Desayuno'),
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
          villas: FakeVillaRepository([_villa101]),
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
      'new reservation: source, adults, under 3 and code; '
      'occupancy checked against the villa', (tester) async {
    await pump(tester);
    await tapKey(tester, 'primary-reservations');
    await type(tester, 'reservation-guest', 'Vera Package');
    await type(tester, 'reservation-check-in', '2026-12-20');
    await type(tester, 'reservation-check-out', '2026-12-24');
    await tester.pumpAndSettle();
    await pick(tester, 'reservation-villa', 'Villa 101');
    await pick(tester, 'reservation-source', 'Marketing agency');
    await type(tester, 'reservation-source-agency', 'Lux Travel');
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
      'source': 'MARKETING_AGENCY',
      'agencyName': 'Lux Travel',
      'adultsCount': 6,
      'childrenUnder3Count': 2,
      'reservationCode': 'KL-9',
    });
  });

  Future<void> openStay(WidgetTester tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const Key('row-reservations-stay_a')));
    await tester.pumpAndSettle();
  }

  testWidgets('summary shows the source and each inclusion with its usage',
      (tester) async {
    await openStay(tester);

    expect(find.text('Direct · VPO package'), findsWidgets);
    expect(find.byKey(const Key('reservation-source-review')), findsNothing);
    expect(find.text('Yacht'), findsOneWidget);
    expect(find.text('1 of 1 used'), findsOneWidget);
    expect(find.text('1 of 4 used'), findsOneWidget);
    expect(find.text('KL-1'), findsOneWidget);
  });

  testWidgets('a new source and party are saved; quantities are not sent',
      (tester) async {
    await openStay(tester);

    await pick(tester, 'reservation-source-edit', 'OTA');
    await pick(tester, 'reservation-source-edit-ota-channel', 'Airbnb');
    await type(tester, 'stay-inclusion-breakfast', '2');
    await type(tester, 'reservation-adults-edit', '3');
    await tapKey(tester, 'reservation-save');

    final patch = reservations.patches.single.$2;
    expect(patch, containsPair('source', 'OTA'));
    expect(patch, containsPair('otaChannel', 'AIRBNB'));
    expect(patch, containsPair('adultsCount', 3));
    expect(patch.containsKey('packageEntitlements'), isFalse);
  });

  testWidgets('changing a quantity overrides this stay\'s inclusions',
      (tester) async {
    await openStay(tester);

    await type(tester, 'stay-inclusion-breakfast', '2');
    await tapKey(tester, 'reservation-save');

    expect(reservations.patches.single.$2, {
      'packageEntitlements': [
        {'serviceId': 'yacht', 'itemId': null, 'includedQuantity': 1, 'choiceGroup': null, 'choiceOption': null},
        {'serviceId': 'breakfast', 'itemId': null, 'includedQuantity': 2, 'choiceGroup': null, 'choiceOption': null},
      ],
    });
  });

  testWidgets('an unmapped Cloudbeds source asks for review; saving confirms it',
      (tester) async {
    reservations.details['stay_a'] =
        _vpoDetail(reservations.rows.single, review: true);
    await openStay(tester);

    expect(find.byKey(const Key('reservation-source-review')), findsOneWidget);
    await tapKey(tester, 'reservation-source-confirm');

    expect(reservations.patches.single.$2, {'source': 'DIRECT_VPO'});
  });
}
