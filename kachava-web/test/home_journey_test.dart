import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_guest_portal/core/storage/device_prefs.dart';
import 'package:kachava_guest_portal/data/guest_api.dart';
import 'package:kachava_guest_portal/presentation/common/widgets.dart';

import 'support/fake_guest_api.dart';
import 'support/fixtures.dart';

FakeGuestApi _api() => FakeGuestApi(
      stay: stayJson(checkIn: '2026-11-03', checkOut: '2026-11-08'),
      catalog: fullCatalog(),
    );

/// Home scrolls (hero, dates, summary above the journey): bring the row in
/// view before tapping it.
Future<void> _tapVisible(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('step 1 open before arrival with numbered rows and progress',
      (tester) async {
    await pumpPortal(tester, api: _api());
    expect(find.text('Before arrival'), findsOneWidget);
    expect(find.text('Flight & transfer'), findsOneWidget);
    expect(find.text('Preferences'), findsOneWidget);
    expect(find.text('Villa stocking'), findsOneWidget);
    expect(find.text('Massage'), findsOneWidget);
    expect(find.byKey(const Key('progress-1')), findsOneWidget);
    expect(find.text('0 of 4'), findsOneWidget);
    // Later steps never wait for a date: no "Opens …" line anywhere.
    expect(find.textContaining('Opens '), findsNothing);
    expect(
        find.bySemanticsLabel(
            RegExp(r'Step 1 of 3, Before arrival, 0 of 4 done, expanded')),
        findsOneWidget);
    expect(find.text('Next: Flight & transfer'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('during-stay and departure tasks can be filled before arrival',
      (tester) async {
    await pumpPortal(tester, api: _api());
    await _tapVisible(tester, 'step-2');
    expect(find.text('Pool bar'), findsOneWidget);
    final row = tester.widget<InkWell>(find.byKey(const Key('task-2.1')));
    expect(row.onTap, isNotNull);
    await _tapVisible(tester, 'step-3');
    final departure = tester.widget<InkWell>(find.byKey(const Key('task-3.1')));
    expect(departure.onTap, isNotNull);
    await unmount(tester);
  });

  testWidgets('Not now skips the task on the stay, which leaves the count',
      (tester) async {
    final prefs = MemoryDevicePrefs();
    final api = await pumpPortal(tester, api: _api(), prefs: prefs);
    await tester.tap(find.byKey(const Key('journey-not-now')));
    await tester.pumpAndSettle();
    expect(api.writes.single.$1, 'journey');
    expect(api.writes.single.$2, {
      'skippedTaskIds': ['1:core:flight']
    });
    expect(tester.widget<Text>(find.byKey(const Key('progress-1'))).data,
        '0 of 3');
    expect(find.text('Skipped'), findsOneWidget);
    expect(find.text('Next: Preferences'), findsOneWidget);
    expect(prefs.read('kachava_skips_$guestUuid'), isNull,
        reason: 'skips live on the stay, not on the device');
    await unmount(tester);
  });

  testWidgets('skips stored on the stay show on any device', (tester) async {
    await pumpPortal(tester,
        api: FakeGuestApi(
          stay: stayJson(
              checkIn: '2026-11-03',
              checkOut: '2026-11-08',
              skipped: ['1:core:flight']),
          catalog: fullCatalog(),
        ));
    expect(find.text('Skipped'), findsOneWidget);
    expect(find.text('Next: Preferences'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('a failed skip keeps the task pending and says so',
      (tester) async {
    final api = _api()..writeFailure = FailureKind.unreachable;
    await pumpPortal(tester, api: api);
    await tester.tap(find.byKey(const Key('journey-not-now')));
    await tester.pumpAndSettle();
    expect(find.text('Skipped'), findsNothing);
    expect(find.text('Next: Flight & transfer'), findsOneWidget);
    expect(find.text("Couldn't send"), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('done task shows a one-line summary; Next moves on',
      (tester) async {
    final api = _api()..tripsJson = [tripJson('t1')];
    await pumpPortal(tester, api: api);
    expect(
        find.text('Received · Tue Nov 3 · 2:30 PM · AA 1482'), findsOneWidget,
        reason: 'the same status word as My requests');
    expect(
        find.descendant(
            of: find.byKey(const Key('task-1.1')),
            matching: find.byIcon(Icons.check_circle)),
        findsNothing,
        reason: 'no done tick while the Resort Host has not confirmed');
    expect(find.text('1 of 4'), findsOneWidget);
    expect(find.text('Next: Preferences'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('a confirmed request shows Confirmed with the done tick',
      (tester) async {
    final api = _api()..tripsJson = [tripJson('t1', status: 'CONFIRMED')];
    await pumpPortal(tester, api: api);
    expect(
        find.text('Confirmed · Tue Nov 3 · 2:30 PM · AA 1482'), findsOneWidget);
    expect(
        find.descendant(
            of: find.byKey(const Key('task-1.1')),
            matching: find.byIcon(Icons.check_circle)),
        findsOneWidget);
    await unmount(tester);
  });

  testWidgets('section row opens Services filtered and titled; Back returns',
      (tester) async {
    await pumpPortal(tester, api: _api());
    await _tapVisible(tester, 'task-1.3');
    expect(find.byKey(const Key('screen-services')), findsOneWidget);
    expect(find.text('Villa stocking'), findsNWidgets(2),
        reason: 'the screen title and the service card');
    expect(find.text('1 services'), findsNothing);
    expect(find.byKey(const Key('service-card-stock')), findsOneWidget);
    expect(find.byKey(const Key('service-card-spa')), findsNothing);
    await tester.tap(find.byKey(const Key('services-back')));
    await tester.pumpAndSettle();
    expect(find.text('Before arrival'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('another section chip retitles the screen with that section',
      (tester) async {
    await pumpPortal(tester, api: _api());
    await _tapVisible(tester, 'task-1.3');
    await _tapVisible(tester, 'chip-WELLNESS');
    expect(find.text('Villa stocking'), findsNothing,
        reason: 'the header follows the section on screen');
    expect(find.text('Wellness'), findsWidgets);
    await unmount(tester);
  });

  testWidgets('Add-ons opens every service, not the last section visited',
      (tester) async {
    await pumpPortal(tester, api: _api());
    await _tapVisible(tester, 'task-1.3');
    await tester.tap(find.byKey(const Key('services-back')));
    await tester.pumpAndSettle();
    await _tapVisible(tester, 'action-addons');
    expect(find.byKey(const Key('screen-services')), findsOneWidget);
    expect(find.byKey(const Key('services-back')), findsNothing);
    final all = tester.widget<SelectChip>(find.byKey(const Key('chip-all')));
    expect(all.selected, isTrue, reason: 'every section, not In villa');
    await unmount(tester);
  });

  testWidgets('Next opens the core task wizard with the same number',
      (tester) async {
    await pumpPortal(tester, api: _api());
    await tester.tap(find.byKey(const Key('journey-next')));
    await tester.pumpAndSettle();
    expect(find.text('Flight & transfer'), findsOneWidget);
    expect(find.text('Step 1 of 4'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('home offers no Wi-Fi row (removed after the demo)',
      (tester) async {
    await pumpPortal(tester, api: _api());
    expect(find.byKey(const Key('wifi-button')), findsNothing);
    expect(find.textContaining('Wi-Fi'), findsNothing);
    await unmount(tester);
  });

  testWidgets('during stay opens step 2 and its rows are live', (tester) async {
    await pumpPortal(tester, api: _api(), now: DateTime.utc(2026, 11, 4, 9));
    expect(find.text('Next: Pool bar'), findsOneWidget);
    final row = tester.widget<InkWell>(find.byKey(const Key('task-2.1')));
    expect(row.onTap, isNotNull);
    await unmount(tester);
  });

  testWidgets('everything done shows All set and hides Next', (tester) async {
    final api = FakeGuestApi(
      stay: stayJson(status: 'ACTIVE_STAY', dietary: 'None', feedback: const [
        {'feedbackId': 'f1'}
      ]),
      catalog: const [],
    );
    await pumpPortal(tester, api: api);
    // The completion line now sits over the reservation photo (phase 2).
    expect(find.text('All set · Your private villa awaits'), findsOneWidget);
    expect(find.byKey(const Key('journey-next')), findsNothing);
    await unmount(tester);
  });
}
