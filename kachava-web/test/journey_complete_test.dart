import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_guest_portal/application/portal_controller.dart';
import 'package:kachava_guest_portal/core/storage/device_prefs.dart';

import 'support/fake_guest_api.dart';
import 'support/fixtures.dart';

/// In house with nothing pending anywhere: the journey is All set.
FakeGuestApi _allSet() => FakeGuestApi(
      stay: stayJson(
        status: 'ACTIVE_STAY',
        checkIn: '2026-11-03',
        checkOut: '2026-11-08',
        dietary: 'None',
        feedback: const [
          {'feedbackId': 'f1'}
        ],
      ),
      catalog: const [],
    );

double _heroRatio(WidgetTester tester) => tester
    .widget<AspectRatio>(find
        .descendant(
            of: find.byKey(const Key('villa-hero')),
            matching: find.byType(AspectRatio))
        .first)
    .aspectRatio;

void main() {
  testWidgets('phone: the reservation photo becomes a 4:5 card with the stay',
      (tester) async {
    await pumpPortal(tester, api: _allSet());
    final hero = find.byKey(const Key('villa-hero'));
    expect(_heroRatio(tester), closeTo(4 / 5, 0.001));
    final allSet = find.byKey(const Key('journey-all-set'));
    expect(find.descendant(of: hero, matching: allSet), findsOneWidget);
    expect(tester.widget<Text>(allSet).data,
        'All set · Your private villa awaits');
    expect(find.descendant(of: hero, matching: find.text('Casa Ceiba')),
        findsNothing,
        reason: 'guests see the villa category, not the villa assigned');
    for (final text in [
      'Private 3-Bedroom Villa',
      'Check-In · Nov 03 · Tuesday'
    ]) {
      expect(
          find.descendant(of: hero, matching: find.text(text)), findsOneWidget,
          reason: text);
    }
    await unmount(tester);
  });

  testWidgets('wider screens keep the 16:10 hero', (tester) async {
    await pumpPortal(tester, api: _allSet(), size: const Size(1024, 900));
    expect(_heroRatio(tester), closeTo(16 / 10, 0.001));
    expect(find.byKey(const Key('journey-all-set')), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('completed steps start collapsed and still open on tap',
      (tester) async {
    await pumpPortal(tester, api: _allSet());
    expect(find.byIcon(Icons.expand_more), findsNothing);
    final step = find.byKey(const Key('step-3'));
    await tester.ensureVisible(step);
    await tester.pumpAndSettle();
    await tester.tap(step);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.expand_more), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('reads in Spanish', (tester) async {
    await pumpPortal(tester,
        api: _allSet(),
        prefs: MemoryDevicePrefs(seed: {PortalController.langKey: 'es'}));
    expect(tester.widget<Text>(find.byKey(const Key('journey-all-set'))).data,
        'Todo listo · Tu villa privada te espera');
    await unmount(tester);
  });

  testWidgets('while tasks are pending the hero stays 16:10 without the line',
      (tester) async {
    await pumpPortal(tester,
        api: FakeGuestApi(
            stay: stayJson(checkIn: '2026-11-03', checkOut: '2026-11-08'),
            catalog: fullCatalog()));
    expect(_heroRatio(tester), closeTo(16 / 10, 0.001));
    expect(find.byKey(const Key('journey-all-set')), findsNothing);
    await unmount(tester);
  });
}
