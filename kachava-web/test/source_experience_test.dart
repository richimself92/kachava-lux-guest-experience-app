import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_guest_portal/domain/catalog.dart';
import 'package:kachava_guest_portal/domain/json_read.dart';
import 'package:kachava_guest_portal/domain/stay.dart';

import 'support/fake_guest_api.dart';
import 'support/fixtures.dart';

/// ADR-015 phase 3: one portal, two experiences driven by the stay's
/// `experienceMode` (PACKAGE or A_LA_CARTE) and `reservationSource`.

Json _entitlement(String serviceId,
        {String? itemId,
        int included = 1,
        int used = 0,
        int? remaining,
        String? group,
        String? option}) =>
    {
      'serviceId': serviceId,
      'itemId': itemId,
      'includedQuantity': included,
      'usedQuantity': used,
      'remainingQuantity': remaining ?? included - used,
      'choiceGroup': group,
      'choiceOption': option,
    };

Json _stay(String source, String mode,
        {List<Json> entitlements = const [],
        List<Json> bookings = const [],
        Json? welcome}) =>
    {
      ...stayJson(
        checkIn: '2026-11-03',
        checkOut: '2026-11-08',
        bookings: bookings,
        ratePlan: mode == 'PACKAGE' ? 'VPO' : 'STANDARD',
        portal: {...portalJson(), if (welcome != null) 'welcomeModal': welcome},
      ),
      'reservationSource': source,
      'experienceMode': mode,
      'packageEntitlements': entitlements,
    };

Json _vehicle(String id, double? price, List<String> sources) => {
      'itemId': id,
      'name': {'en': 'Escalade', 'es': 'Escalade'},
      'priceUSD': price,
      'includedIn': const <String>[],
      'includedInSources': sources,
    };

CatalogService _transport() => CatalogService.fromJson({
      'serviceId': 'transport',
      'section': 'TRANSPORTATION',
      'usageType': 'TRIP',
      'name': {'en': 'Private Transportation', 'es': 'Transporte privado'},
      'items': [
        _vehicle('paid', 300, const []),
        _vehicle('included', null, const ['DIRECT_VPO']),
      ],
    });

Json _welcome() => {
      'enabled': true,
      'eyebrow': {'en': 'MORE THAN A STAY', 'es': 'MÁS QUE UNA ESTANCIA'},
      'headline': {'en': 'Welcome, {firstName}', 'es': 'Bienvenida'},
      'story': {'en': 'A villa is only the beginning.', 'es': 'Una villa'},
      'slides': [
        {
          'id': 'sea',
          'title': {'en': 'Day at sea', 'es': 'Día en el mar'},
          'subtitle': {'en': 'Sail', 'es': 'Vela'},
          'imageUrl': 'assets/brand/kachava-composition.png',
        },
      ],
      'packageCopy': {
        'eyebrow': {'en': 'YOUR PACKAGE', 'es': 'TU PAQUETE'},
        'headline': {'en': '', 'es': ''},
        'story': {'en': 'Everything is arranged.', 'es': 'Todo está listo.'},
      },
    };

Future<void> _openServices(WidgetTester tester) async {
  await tester.tap(find.text('Services'));
  await tester.pumpAndSettle();
}

Future<void> _closeWelcome(WidgetTester tester) async {
  final close = find.byKey(const Key('welcome-modal-close'));
  if (close.evaluate().isEmpty) return;
  await tester.tap(close);
  await tester.pumpAndSettle();
}

void main() {
  group('stay model', () {
    test('reads the source, the mode and the entitlements', () {
      final stay = GuestStay.fromJson(
          guestUuid,
          _stay('DIRECT_VPO', 'PACKAGE',
              entitlements: [_entitlement('spa', included: 2, used: 1)]));
      expect(stay.reservationSource, 'DIRECT_VPO');
      expect(stay.experienceMode, ExperienceMode.package);
      expect(stay.isPackage, isTrue);
      expect(stay.entitlements.single.serviceId, 'spa');
      expect(stay.entitlements.single.remainingQuantity, 1);
    });

    test('stays without a mode read à la carte, VPO stays read package', () {
      final plain = GuestStay.fromJson(guestUuid, stayJson());
      expect(plain.experienceMode, ExperienceMode.aLaCarte);
      final vpo = GuestStay.fromJson(guestUuid, stayJson(ratePlan: 'VPO'));
      expect(vpo.experienceMode, ExperienceMode.package);
    });

    test('package stays read the package welcome copy; empty fields fall back',
        () {
      final package = GuestStay.fromJson(
          guestUuid, _stay('DIRECT_VPO', 'PACKAGE', welcome: _welcome()));
      expect(package.welcomeModal.eyebrow.en, 'YOUR PACKAGE');
      expect(package.welcomeModal.story.en, 'Everything is arranged.');
      expect(package.welcomeModal.headline.en, 'Welcome, {firstName}');
      final ota = GuestStay.fromJson(
          guestUuid, _stay('OTA', 'A_LA_CARTE', welcome: _welcome()));
      expect(ota.welcomeModal.eyebrow.en, 'MORE THAN A STAY');
    });
  });

  group('included items', () {
    GuestStay stayWith(List<Json> entitlements) => GuestStay.fromJson(
        guestUuid, _stay('DIRECT_VPO', 'PACKAGE', entitlements: entitlements));

    test('an entitlement of the whole service covers every item', () {
      final stay = stayWith([_entitlement('spa')]);
      expect(stay.includesItem('spa', 'massage-60'), isTrue);
      expect(stay.includesItem('spa', 'massage-90'), isTrue);
      expect(stay.includesItem('golf', 'round'), isFalse);
    });

    test('an entitlement of one item covers only that item', () {
      final stay = stayWith([_entitlement('spa', itemId: 'massage-60')]);
      expect(stay.includesItem('spa', 'massage-60'), isTrue);
      expect(stay.includesItem('spa', 'massage-90'), isFalse);
    });

    test('a used-up entitlement covers nothing', () {
      final stay = stayWith([_entitlement('spa', included: 2, used: 2)]);
      expect(stay.includesInPackage('spa'), isFalse);
      expect(stay.includesItem('spa', 'massage-60'), isFalse);
    });
  });

  group('included services', () {
    GuestStay withBookings(List<Json> bookings, {int used = 0}) =>
        GuestStay.fromJson(
            guestUuid,
            _stay('DIRECT_VPO', 'PACKAGE',
                entitlements: [_entitlement('spa', included: 1, used: used)],
                bookings: bookings));

    test('nothing booked is to schedule', () {
      expect(withBookings(const []).includedServices.single.status,
          IncludedStatus.toSchedule);
    });

    test('an open booking is scheduled', () {
      final stay = withBookings([bookingJson('b1', 'spa', status: 'CONFIRMED')],
          used: 1);
      expect(stay.includedServices.single.status, IncludedStatus.scheduled);
    });

    test('all units used and nothing open is enjoyed', () {
      final stay = withBookings([bookingJson('b1', 'spa', status: 'COMPLETED')],
          used: 1);
      expect(stay.includedServices.single.status, IncludedStatus.enjoyed);
    });

    test('entitlements of one service read as one row', () {
      final stay = GuestStay.fromJson(
          guestUuid,
          _stay('DIRECT_VPO', 'PACKAGE', entitlements: [
            _entitlement('spa', included: 1),
            {..._entitlement('spa', included: 2), 'itemId': '90'},
          ]));
      expect(stay.includedServices.single.includedQuantity, 3);
    });
  });

  group('choice groups', () {
    // 2 massages (any of two treatments) OR 2 golf rounds: one row.
    List<Json> bespoke({int massageUsed = 0}) => [
          _entitlement('thai',
              included: 2,
              used: massageUsed,
              group: 'BESPOKE',
              option: 'MASSAGE'),
          _entitlement('maya',
              included: 2,
              remaining: 2 - massageUsed,
              group: 'BESPOKE',
              option: 'MASSAGE'),
          _entitlement('golf',
              included: 2,
              remaining: massageUsed > 0 ? 0 : 2,
              group: 'BESPOKE',
              option: 'GOLF'),
        ];

    test('alternatives read as one row with their options', () {
      final stay = GuestStay.fromJson(
          guestUuid, _stay('DIRECT_VPO', 'PACKAGE', entitlements: bespoke()));
      final row = stay.includedServices.single;
      expect(row.isChoice, isTrue);
      expect(row.options, [
        ['thai', 'maya'],
        ['golf'],
      ]);
      expect(row.serviceIds, ['thai', 'maya', 'golf']);
      expect(row.includedQuantity, 2);
      expect(row.remainingQuantity, 2);
    });

    test('once an option is used, the row counts what that option has left',
        () {
      final stay = GuestStay.fromJson(
          guestUuid,
          _stay('DIRECT_VPO', 'PACKAGE',
              entitlements: bespoke(massageUsed: 1)));
      final row = stay.includedServices.single;
      expect(row.remainingQuantity, 1);
      expect(row.status, IncludedStatus.toSchedule);
    });
  });

  group('catalog by source', () {
    List<String> ids(CatalogService s) => [for (final i in s.items) i.id];

    test('includedInSources is parsed', () {
      expect(_transport().items[1].includedInSources, ['DIRECT_VPO']);
    });

    test('the source that includes an item sees it instead of its paid twin',
        () {
      expect(ids(_transport().forSource('DIRECT_VPO')), ['included']);
    });

    test('other sources see only the priced item', () {
      expect(ids(_transport().forSource('OTA')), ['paid']);
    });
  });

  testWidgets('a package stay leads Home with its package itinerary',
      (tester) async {
    await pumpPortal(tester,
        api: FakeGuestApi(
          stay: _stay('DIRECT_VPO', 'PACKAGE', entitlements: [
            _entitlement('spa', used: 1),
            _entitlement('pillow'),
          ], bookings: [
            bookingJson('b1', 'spa', status: 'CONFIRMED'),
          ]),
          catalog: fullCatalog(),
        ));
    await _closeWelcome(tester);

    final itinerary = find.byKey(const Key('package-itinerary'));
    expect(itinerary, findsOneWidget);
    expect(find.text('YOUR PACKAGE'), findsOneWidget);
    expect(find.descendant(of: itinerary, matching: find.text('Massage')),
        findsOneWidget);
    expect(find.byKey(const Key('included-status-spa')), findsOneWidget);
    expect(find.text('Scheduled'), findsOneWidget);
    expect(find.text('To schedule'), findsOneWidget);
    expect(tester.getTopLeft(itinerary).dy,
        lessThan(tester.getTopLeft(find.byKey(const Key('villa-summary'))).dy),
        reason: 'the package comes before the villa essentials');
    expect(find.byKey(const Key('stay-included')), findsNothing);
    await unmount(tester);
  });

  testWidgets(
      'an à la carte stay lists what its stay includes after the essentials',
      (tester) async {
    await pumpPortal(tester,
        api: FakeGuestApi(
          stay: _stay('OTA', 'A_LA_CARTE',
              entitlements: [_entitlement('pillow', included: 5)]),
          catalog: fullCatalog(),
        ));
    await _closeWelcome(tester);

    final included = find.byKey(const Key('stay-included'));
    await tester.ensureVisible(included);
    await tester.pumpAndSettle();
    expect(find.text('INCLUDED IN YOUR STAY'), findsOneWidget);
    expect(find.descendant(of: included, matching: find.text('Pillow menu')),
        findsOneWidget);
    expect(
        tester.getTopLeft(included).dy,
        greaterThan(
            tester.getTopLeft(find.byKey(const Key('villa-summary'))).dy));
    expect(find.byKey(const Key('package-itinerary')), findsNothing);
    await unmount(tester);
  });

  testWidgets('the package list is compact: two columns on a phone',
      (tester) async {
    await pumpPortal(tester,
        api: FakeGuestApi(
          stay: _stay('DIRECT_VPO', 'PACKAGE', entitlements: [
            _entitlement('spa'),
            _entitlement('pillow'),
            _entitlement('trip1', included: 2),
          ]),
          catalog: fullCatalog(),
        ));
    await _closeWelcome(tester);
    final spa = tester.getRect(find.byKey(const Key('included-spa')));
    final pillow = tester.getRect(find.byKey(const Key('included-pillow')));
    final trip = tester.getRect(find.byKey(const Key('included-trip1')));
    expect(spa.top, pillow.top, reason: 'side by side');
    expect(trip.top, greaterThan(spa.top), reason: 'the third wraps');
    expect(spa.width, lessThan(pillow.left));
    await unmount(tester);
  });

  testWidgets('a requested trip of an included transfer reads scheduled',
      (tester) async {
    await pumpPortal(tester,
        api: FakeGuestApi(
          stay: _stay('DIRECT_VPO', 'PACKAGE',
              entitlements: [_entitlement('trip1', included: 2)]),
          catalog: fullCatalog(),
          trips: [tripJson('t1', status: 'REQUESTED')],
        ));
    await _closeWelcome(tester);
    final status = find.byKey(const Key('included-status-trip1'));
    expect(tester.widget<Text>(status).data, 'Scheduled');
    await unmount(tester);
  });

  testWidgets('a choice group is one row naming its options', (tester) async {
    await pumpPortal(tester,
        api: FakeGuestApi(
          stay: _stay('DIRECT_VPO', 'PACKAGE', entitlements: [
            _entitlement('spa', included: 2, group: 'G', option: 'A'),
            _entitlement('pillow', included: 2, group: 'G', option: 'B'),
          ]),
          catalog: fullCatalog(),
        ));
    await _closeWelcome(tester);
    expect(find.text('Massage or Pillow menu'), findsOneWidget);
    expect(find.text('2 of 2 left · choose one'), findsOneWidget);
    expect(find.byKey(const Key('included-status-spa')), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('a choice row lets the guest pick an option and opens it',
      (tester) async {
    await pumpPortal(tester,
        api: FakeGuestApi(
          stay: _stay('DIRECT_VPO', 'PACKAGE', entitlements: [
            _entitlement('pillow', included: 2, group: 'G', option: 'A'),
            _entitlement('spa', included: 2, group: 'G', option: 'B'),
          ]),
          catalog: fullCatalog(),
        ));
    await _closeWelcome(tester);

    await tester.tap(find.byKey(const Key('included-pillow')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('included-option-spa')), findsOneWidget);
    expect(find.byKey(const Key('included-option-pillow')), findsOneWidget);

    await tester.tap(find.byKey(const Key('included-option-spa')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('service-detail-spa')), findsOneWidget,
        reason: 'the chosen option opens, not the last Services section');
    await unmount(tester);
  });

  testWidgets('an à la carte stay with nothing included shows no section',
      (tester) async {
    await pumpPortal(tester,
        api: FakeGuestApi(
            stay: _stay('DIRECT_STANDARD', 'A_LA_CARTE'),
            catalog: fullCatalog()));
    await _closeWelcome(tester);
    expect(find.byKey(const Key('stay-included')), findsNothing);
    expect(find.byKey(const Key('package-itinerary')), findsNothing);
    await unmount(tester);
  });

  testWidgets('service badges name the package or the stay by mode',
      (tester) async {
    await pumpPortal(tester,
        api: FakeGuestApi(
            stay:
                _stay('OTA', 'A_LA_CARTE', entitlements: [_entitlement('spa')]),
            catalog: fullCatalog()),
        size: const Size(1280, 2400));
    await _closeWelcome(tester);
    await _openServices(tester);
    expect(find.byKey(const Key('service-included-spa')), findsOneWidget);
    expect(find.text('Included in your stay ✓'), findsOneWidget);
    await unmount(tester);

    await pumpPortal(tester,
        api: FakeGuestApi(
            stay: _stay('DIRECT_VPO', 'PACKAGE',
                entitlements: [_entitlement('spa')]),
            catalog: fullCatalog()),
        size: const Size(1280, 2400));
    await _closeWelcome(tester);
    await _openServices(tester);
    expect(find.text('Included in your package ✓'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('the welcome of a package stay reads the package copy',
      (tester) async {
    await pumpPortal(tester,
        api: FakeGuestApi(
            stay: _stay('DIRECT_VPO', 'PACKAGE', welcome: _welcome()),
            catalog: fullCatalog()));
    expect(find.byKey(const Key('welcome-modal')), findsOneWidget);
    expect(find.text('YOUR PACKAGE'), findsOneWidget);
    expect(find.text('Everything is arranged.'), findsOneWidget);
    expect(find.text('Welcome, Ana'), findsOneWidget);
    await unmount(tester);
  });

  group('price of an included service', () {
    Future<void> pumpServices(WidgetTester tester, Json stay) async {
      await pumpPortal(tester,
          api: FakeGuestApi(stay: stay, catalog: fullCatalog()),
          size: const Size(1280, 2400));
      await _closeWelcome(tester);
      await _openServices(tester);
    }

    testWidgets('a VPO stay sees the included transfer without a price',
        (tester) async {
      await pumpServices(
          tester,
          _stay('DIRECT_VPO', 'PACKAGE',
              entitlements: [_entitlement('trip1')]));
      expect(find.byKey(const Key('service-included-trip1')), findsOneWidget);
      expect(find.byKey(const Key('price-trip1')), findsNothing);
      expect(find.text('\$45 USD'), findsNothing);
      expect(find.byKey(const Key('price-spa')), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('the detail of an included service reads included',
        (tester) async {
      await pumpServices(tester,
          _stay('DIRECT_VPO', 'PACKAGE', entitlements: [_entitlement('spa')]));
      await tester.tap(find.byKey(const Key('service-card-spa')));
      await tester.pumpAndSettle();
      final detail = find.byKey(const Key('service-detail-spa'));
      expect(
          find.descendant(
              of: detail, matching: find.text('Included in your package ✓')),
          findsOneWidget);
      expect(find.descendant(of: detail, matching: find.text('\$120 / person')),
          findsNothing);
      await unmount(tester);
    });

    testWidgets('a used-up inclusion shows the price again', (tester) async {
      await pumpServices(
          tester,
          _stay('DIRECT_VPO', 'PACKAGE',
              entitlements: [_entitlement('trip1', included: 2, used: 2)]));
      expect(find.byKey(const Key('service-included-trip1')), findsNothing);
      expect(find.byKey(const Key('price-trip1')), findsOneWidget);
      await unmount(tester);
    });
  });
}
