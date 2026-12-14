import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_guest_api.dart';
import 'support/fixtures.dart';

Map<String, dynamic> _entitlement(String serviceId, int remaining) => {
      'serviceId': serviceId,
      'itemId': null,
      'includedQuantity': 2,
      'usedQuantity': 2 - remaining,
      'remainingQuantity': remaining,
      'choiceGroup': null,
    };

Map<String, dynamic> _vpoStay({Map<String, dynamic>? villa}) => {
      ...stayJson(),
      'ratePlan': 'VPO',
      'reservationSource': 'DIRECT_VPO',
      'experienceMode': 'PACKAGE',
      'packageEntitlements': [_entitlement('spa', 2), _entitlement('bar', 0)],
      if (villa != null) 'villa': villa,
    };

Future<void> _openServices(WidgetTester tester) async {
  await tester.tap(find.text('Services'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('services with units left in the package carry the badge',
      (tester) async {
    await pumpPortal(tester,
        api: FakeGuestApi(stay: _vpoStay(), catalog: fullCatalog()),
        size: const Size(1280, 2400));
    await _openServices(tester);

    expect(find.byKey(const Key('service-included-spa')), findsOneWidget);
    expect(find.text('Included in your package ✓'), findsOneWidget);
    expect(find.byKey(const Key('service-included-bar')), findsNothing,
        reason: 'no units left');

    await tester.tap(find.byKey(const Key('lang-es')));
    await tester.pumpAndSettle();
    expect(find.text('Incluido en tu paquete ✓'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('a standard stay shows no package badge', (tester) async {
    await pumpPortal(tester,
        api: FakeGuestApi(catalog: fullCatalog()),
        size: const Size(1280, 2400));
    await _openServices(tester);
    expect(find.text('Included in your package ✓'), findsNothing);
    await unmount(tester);
  });

  testWidgets('home shows the villa photo and highlights when staff set them',
      (tester) async {
    await pumpPortal(tester,
        api: FakeGuestApi(
          stay: _vpoStay(villa: {
            'heroImage': {
              'storagePath': 'catalog/villas/vip.jpg',
              'url': 'https://img.test/vip.jpg',
              'alt': {'en': 'Roman bath', 'es': 'Baño romano'},
            },
            'highlights': {'en': 'The only 2-bedroom villa', 'es': 'La única'},
          }),
          catalog: fullCatalog(),
        ));

    final hero = find.byKey(const Key('villa-hero'));
    expect(hero, findsOneWidget);
    final images = tester.widgetList<Image>(
        find.descendant(of: hero, matching: find.byType(Image)));
    // Tests have no network: the failed photo falls back to the bundled one
    // inside it, so the staff photo is the outer (first) image.
    final provider = images.first.image as ResizeImage;
    expect((provider.imageProvider as NetworkImage).url,
        'https://img.test/vip.jpg');
    expect(find.bySemanticsLabel('Roman bath'), findsOneWidget);
    expect(find.text('The only 2-bedroom villa'), findsOneWidget);
    await unmount(tester);
  });
}
