import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_guest_portal/application/portal_controller.dart';
import 'package:kachava_guest_portal/core/i18n/l10n.dart';
import 'package:kachava_guest_portal/core/i18n/welcome_l10n.dart';
import 'package:kachava_guest_portal/core/storage/device_prefs.dart';
import 'package:kachava_guest_portal/domain/journey.dart';
import 'package:kachava_guest_portal/domain/json_read.dart';
import 'package:kachava_guest_portal/domain/portal_content.dart';

import 'support/fake_guest_api.dart';
import 'support/fixtures.dart';

Json _slide(String id, String en, String es, String image) => {
      'id': id,
      'title': {'en': en, 'es': es},
      'subtitle': {'en': '$en caption', 'es': '$es leyenda'},
      'imageUrl': image,
      'targetServiceId': 'svc-$id',
      'externalUrl': null,
    };

Json _welcome({bool enabled = true, List<Json>? slides}) => {
      'enabled': enabled,
      'eyebrow': {'en': 'MORE THAN A STAY', 'es': 'MÁS QUE UNA ESTANCIA'},
      'headline': {
        'en': 'Welcome to Kachava Lux, {firstName}',
        'es': 'Te damos la bienvenida a Kachava Lux, {firstName}',
      },
      'story': {
        'en': 'A villa is only the beginning.',
        'es': 'Una villa es solo el comienzo.'
      },
      'slides': slides ??
          [
            _slide('ride', 'Private ride', 'Traslado privado',
                'assets/brand/kachava-villa-hero.jpg'),
            _slide('sea', 'Day at sea', 'Día en el mar',
                'assets/brand/kachava-composition.png'),
            _slide('grill', 'Rooftop grill', 'Asador',
                'assets/brand/kachava-botanical-sun.png'),
          ],
    };

FakeGuestApi _api({Json? welcome, String status = 'PRE_ARRIVAL'}) =>
    FakeGuestApi(
      stay: stayJson(
        status: status,
        checkIn: '2026-11-03',
        checkOut: '2026-11-08',
        portal: {...portalJson(), 'welcomeModal': welcome ?? _welcome()},
      ),
      catalog: fullCatalog(),
    );

Finder _modal() => find.byKey(const Key('welcome-modal'));

/// Scrolls the target into view first, as the guest would.
Future<void> _tap(WidgetTester tester, String key) async {
  final target = find.byKey(Key(key));
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  group('WelcomeModal model', () {
    test('headline greets by first name, or drops the placeholder', () {
      final modal = WelcomeModal.fromJson(_welcome());
      expect(modal.headlineFor(modal.headline.en, 'Ana'),
          'Welcome to Kachava Lux, Ana');
      expect(
          modal.headlineFor(modal.headline.en, ''), 'Welcome to Kachava Lux');
    });

    test('the primary label follows the stay stage (its next task)', () {
      JourneyTask task(int step, {CoreTask? core}) => JourneyTask(
          id: 'x', step: step, slot: 1, state: TaskState.pending, core: core);
      const en = L10n(Lang.en), es = L10n(Lang.es);
      expect(en.welcomePrimaryFor(task(1)), 'Plan my arrival');
      expect(en.welcomePrimaryFor(task(2)), 'Plan my stay');
      expect(en.welcomePrimaryFor(task(3, core: CoreTask.departure)),
          'Prepare my departure');
      expect(
          en.welcomePrimaryFor(task(3, core: CoreTask.rating)), 'Rate my stay',
          reason: 'a past stay must not promise to personalize it');
      expect(en.welcomePrimaryFor(null), 'See my stay');
      expect(es.welcomePrimaryFor(task(3, core: CoreTask.rating)),
          'Calificar mi estancia');
    });

    test('only enabled modals with slides can show', () {
      expect(WelcomeModal.fromJson(_welcome()).canShow, isTrue);
      expect(WelcomeModal.fromJson(_welcome(enabled: false)).canShow, isFalse);
      expect(WelcomeModal.fromJson(_welcome(slides: [])).canShow, isFalse);
      expect(WelcomeModal.fromJson(null).canShow, isFalse);
    });
  });

  testWidgets('opens on the first visit with the story and the first slide',
      (tester) async {
    await pumpPortal(tester, api: _api());
    expect(_modal(), findsOneWidget);
    expect(find.text('MORE THAN A STAY'), findsOneWidget);
    expect(find.text('Welcome to Kachava Lux, Ana'), findsOneWidget);
    expect(find.text('A villa is only the beginning.'), findsOneWidget);
    expect(find.text('Private ride'), findsOneWidget);
    expect(find.text('1 / 3'), findsOneWidget);
    // Three clear ways forward (Edgar, item 1).
    expect(find.text('Plan my arrival'), findsOneWidget);
    expect(find.text('Explore experiences'), findsOneWidget);
    expect(find.text('Contact my Resort Host'), findsOneWidget);
    await unmount(tester);
  });

  for (final size in const [
    Size(320, 568),
    Size(375, 667),
    Size(390, 844),
    Size(360, 740)
  ]) {
    testWidgets(
        'a ${size.width.toInt()}×${size.height.toInt()} phone shows story, photo and the three actions without scrolling',
        (tester) async {
      const story = 'Your private villa in the Riviera Maya jungle is only the '
          'beginning. From the moment you land until your last sunset, our '
          'team curates every detail around you.';
      final welcome = _welcome()..['story'] = const {'en': story, 'es': story};
      await pumpPortal(tester, api: _api(welcome: welcome), size: size);
      expect(tester.takeException(), isNull, reason: 'no overflow');
      final screen = Offset.zero & size;
      for (final finder in [
        find.text('Welcome to Kachava Lux, Ana'),
        find.text(story),
        find.byKey(const Key('welcome-carousel')),
        find.byKey(const Key('welcome-modal-primary')),
        find.byKey(const Key('welcome-modal-experiences')),
        find.byKey(const Key('welcome-modal-host')),
      ]) {
        final rect = tester.getRect(finder);
        expect(
            screen.contains(rect.topLeft) && rect.bottom <= size.height, isTrue,
            reason: '$finder is on screen ($rect)');
      }
      expect(tester.getSize(find.byKey(const Key('welcome-carousel'))).height,
          greaterThanOrEqualTo(150),
          reason: 'the photo stays meaningful');
      final vertical = find.descendant(
          of: _modal(),
          matching: find.byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down));
      expect(vertical, findsNothing, reason: 'nothing to scroll on a phone');
      await unmount(tester);
    });
  }

  testWidgets('reads in Spanish', (tester) async {
    await pumpPortal(tester,
        api: _api(),
        prefs: MemoryDevicePrefs(seed: {PortalController.langKey: 'es'}));
    expect(find.text('MÁS QUE UNA ESTANCIA'), findsOneWidget);
    expect(
        find.text('Te damos la bienvenida a Kachava Lux, Ana'), findsOneWidget);
    expect(find.text('Traslado privado'), findsOneWidget);
    expect(find.text('Planear mi llegada'), findsOneWidget);
    expect(find.text('Explorar experiencias'), findsOneWidget);
    expect(find.text('Contactar a mi Resort Host'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('next, previous and swipe move through the slides',
      (tester) async {
    await pumpPortal(tester, api: _api());
    await _tap(tester, 'welcome-next');
    expect(find.text('2 / 3'), findsOneWidget);
    expect(find.text('Day at sea'), findsOneWidget);
    await _tap(tester, 'welcome-previous');
    expect(find.text('1 / 3'), findsOneWidget);
    final carousel = find.byKey(const Key('welcome-carousel'));
    await tester.ensureVisible(carousel);
    await tester.pumpAndSettle();
    await tester.drag(carousel, const Offset(-400, 0));
    await tester.pumpAndSettle();
    expect(find.text('2 / 3'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('it opens again every time the app opens', (tester) async {
    final prefs = MemoryDevicePrefs();
    await pumpPortal(tester, api: _api(), prefs: prefs);
    await _tap(tester, 'welcome-modal-close');
    expect(_modal(), findsNothing);
    expect(find.byKey(const Key('screen-home')), findsOneWidget);

    await pumpPortal(tester, api: _api(), prefs: prefs);
    expect(_modal(), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('once closed it stays closed while the app is open',
      (tester) async {
    await pumpPortal(tester, api: _api());
    await _tap(tester, 'welcome-modal-close');
    await tester.tap(find.text('Services'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(_modal(), findsNothing);
    await unmount(tester);
  });

  testWidgets('the primary action opens the next pending journey task',
      (tester) async {
    await pumpPortal(tester, api: _api());
    await _tap(tester, 'welcome-modal-primary');
    expect(_modal(), findsNothing);
    expect(find.text('Flight & transfer'), findsOneWidget);
    expect(find.text('Step 1 of 4'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('"Explore experiences" opens the Experiences section',
      (tester) async {
    await pumpPortal(tester, api: _api());
    await _tap(tester, 'welcome-modal-experiences');
    expect(_modal(), findsNothing);
    expect(
        find.byKey(const Key('services-back')).hitTestable(), findsOneWidget);
    expect(find.text('Experiences').hitTestable(), findsWidgets);
    await unmount(tester);
  });

  testWidgets('"Contact my Resort Host" opens the conversation',
      (tester) async {
    await pumpPortal(tester, api: _api());
    await _tap(tester, 'welcome-modal-host');
    expect(_modal(), findsNothing);
    expect(find.byKey(const Key('host-input')).hitTestable(), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('the replay trigger on Home opens it again', (tester) async {
    await pumpPortal(tester, api: _api());
    await _tap(tester, 'welcome-modal-close');
    final replay = find.byKey(const Key('welcome-modal-replay'));
    await tester.ensureVisible(replay);
    await tester.pumpAndSettle();
    await tester.tap(replay);
    await tester.pumpAndSettle();
    expect(_modal(), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('a slide whose photo fails is skipped', (tester) async {
    final slides = [
      _slide('ride', 'Private ride', 'Traslado',
          'assets/brand/kachava-villa-hero.jpg'),
      _slide(
          'lost', 'Lost photo', 'Foto perdida', 'https://img.test/missing.jpg'),
      _slide('grill', 'Rooftop grill', 'Asador',
          'assets/brand/kachava-botanical-sun.png'),
    ];
    await pumpPortal(tester, api: _api(welcome: _welcome(slides: slides)));
    await tester.pumpAndSettle();
    expect(find.text('1 / 2'), findsOneWidget);
    expect(find.text('Lost photo'), findsNothing);
    await unmount(tester);
  });

  for (final (label, api) in [
    ('disabled', () => _api(welcome: _welcome(enabled: false))),
    ('without slides', () => _api(welcome: _welcome(slides: []))),
    ('after check-out', () => _api(status: 'CHECKED_OUT')),
  ]) {
    testWidgets('never opens when $label', (tester) async {
      await pumpPortal(tester, api: api());
      expect(_modal(), findsNothing);
      expect(find.byKey(const Key('welcome-modal-replay')), findsNothing);
      await unmount(tester);
    });
  }
}
