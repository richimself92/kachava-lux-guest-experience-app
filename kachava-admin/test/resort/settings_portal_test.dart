import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_admin_dashboard/application/resort_settings_controller.dart';
import 'package:kachava_admin_dashboard/core/admin_theme.dart';
import 'package:kachava_admin_dashboard/domain/admin_settings.dart';
import 'package:kachava_admin_dashboard/presentation/workspaces/settings_workspace.dart';

import '../support/fake_resort_repositories.dart';

const _stored = {
  'checkInTime': '15:00',
  'portalContent': {
    'welcomeTitle': {'en': 'Welcome', 'es': 'Bienvenido'},
    'houseRules': {'en': 'Quiet hours', 'es': 'Silencio'},
    'featuredSlides': [
      {
        'id': 'slide-1',
        'title': {'en': 'Sunset sail', 'es': 'Velero'},
        'subtitle': {'en': '', 'es': ''},
        'imageUrlOrPath': 'https://img.test/sail.jpg',
        'targetServiceId': 'svc_sail',
        'externalUrl': null,
      },
    ],
    'contactAndSocials': {'reservationsEmail': 'stay@resort.test'},
    'welcomeModal': {
      'enabled': false,
      'eyebrow': {'en': 'MORE THAN A STAY', 'es': 'MÁS QUE UNA ESTANCIA'},
      'headline': {
        'en': 'Welcome, {firstName}',
        'es': 'Bienvenida, {firstName}'
      },
      'story': {
        'en': 'A villa is only the beginning.',
        'es': 'Una villa es solo el comienzo.'
      },
      'slides': [
        {
          'id': 'yacht',
          'title': {'en': 'Private yacht', 'es': 'Yate privado'},
          'subtitle': {
            'en': 'Four hours at sea',
            'es': 'Cuatro horas en el mar'
          },
          'imageUrlOrPath': 'catalog/branding/services/yacht/a.jpg',
          'targetServiceId': 'svc_sail',
          'externalUrl': null,
        },
      ],
    },
  },
};

Future<FakeSettingsRepository> _pump(WidgetTester tester,
    {Map<String, dynamic> stored = _stored}) async {
  tester.view.physicalSize = const Size(1440, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repo = FakeSettingsRepository(AdminSettings.fromJson(stored));
  final controller = ResortSettingsController(repo);
  addTearDown(controller.dispose);
  await controller.load();
  await tester.pumpWidget(MaterialApp(
    theme: KachavaAdminTheme.build(),
    home: Scaffold(
      body: SettingsWorkspace(
        settings: controller,
        timeZones: testTimeZones,
        isEs: false,
        loadServiceOptions: () async => const [
          (id: 'svc_sail', name: 'Sunset sail'),
          (id: 'svc_grill', name: 'Grill'),
        ],
      ),
    ),
  ));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('settings-tab-portal')));
  await tester.pumpAndSettle();
  return repo;
}

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(Key(key)).first);
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key(key)).first);
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, Finder field, String text) async {
  await tester.ensureVisible(field);
  await tester.enterText(field, text);
  await tester.pump();
}

Finder _field(String path) => find.byKey(Key('svc-$path'));
Finder _inSlide(int i, String path) => find.descendant(
    of: find.byKey(Key('portal-slide-$i')), matching: _field(path));

Map<String, dynamic> _savedPortal(FakeSettingsRepository repo) =>
    repo.updates.single.toJson()['portalContent'] as Map<String, dynamic>;

void main() {
  testWidgets('the Guest portal tab shows the stored content', (tester) async {
    await _pump(tester);
    expect(find.text('Guest portal'), findsWidgets);
    for (final label in [
      'Welcome banner',
      'Villa & Guest Directory',
      'VILLA INFORMATION',
      'Map & Directions',
      'Featured',
      'Contact & socials',
    ]) {
      expect(find.text(label), findsWidgets, reason: label);
    }
    expect(find.text('Welcome'), findsOneWidget);
    expect(find.text("{firstName} becomes the guest's first name."),
        findsNWidgets(2),
        reason: 'banner title and modal headline both greet by name');
    expect(find.text('Quiet hours'), findsOneWidget);
    expect(find.text('stay@resort.test'), findsOneWidget);
    expect(find.byKey(const Key('portal-slide-0')), findsOneWidget);
  });

  testWidgets('edits, a new slide and socials save as one portalContent block',
      (tester) async {
    final repo = await _pump(tester);
    await _type(tester, _field('welcomeSubtitle.en'), 'Expedite your check-in');
    await _type(tester, _field('contactAndSocials.instagram'),
        'https://instagram.test/resort');
    await _tap(tester, 'portal-slide-add');
    await _type(tester, _inSlide(1, 'title.en'), 'Our journal');
    await _type(tester, _inSlide(1, 'imageUrlOrPath'),
        'assets/brand/kachava-composition.png');
    await _type(tester, _inSlide(1, 'externalUrl'), 'https://journal.test');
    await _tap(tester, 'portal-save');

    final saved = _savedPortal(repo);
    expect(saved['welcomeTitle'], {'en': 'Welcome', 'es': 'Bienvenido'});
    expect((saved['welcomeSubtitle'] as Map)['en'], 'Expedite your check-in');
    expect((saved['contactAndSocials'] as Map)['instagram'],
        'https://instagram.test/resort');
    final slides = saved['featuredSlides'] as List;
    expect(slides, hasLength(2));
    expect(slides[0], containsPair('targetServiceId', 'svc_sail'));
    expect(slides[1], containsPair('externalUrl', 'https://journal.test'));
    expect((slides[1] as Map)['id'], isNot(isEmpty));
    expect(find.text('Settings saved'), findsOneWidget);
  });

  testWidgets('guest information: an FAQ entry and an emergency number save',
      (tester) async {
    final repo = await _pump(tester);
    await _tap(tester, 'portal-faq-add');
    await _type(tester, find.byKey(const Key('svc-question.en')).last,
        'Is the pool heated?');
    await _type(
        tester, find.byKey(const Key('svc-answer.en')).last, 'Yes, all year.');
    await _tap(tester, 'portal-emergency-add');
    await _type(
        tester, find.byKey(const Key('svc-label.en')).last, 'Red Cross');
    await _type(tester, find.byKey(const Key('svc-phone')).last, '065');
    await _tap(tester, 'portal-save');

    final saved = _savedPortal(repo);
    expect(saved['faq'], [
      {
        'question': {'en': 'Is the pool heated?', 'es': ''},
        'answer': {'en': 'Yes, all year.', 'es': ''},
      }
    ]);
    expect(saved['emergencyContacts'], [
      {
        'label': {'en': 'Red Cross', 'es': ''},
        'phone': '065',
      }
    ]);
  });

  testWidgets('the Resort Host urgent line and reply time save with contacts',
      (tester) async {
    final repo = await _pump(tester);
    await _type(
        tester, _field('contactAndSocials.urgentPhone'), '+52 984 000 0000');
    await _type(tester, _field('contactAndSocials.responseTime.en'),
        'Usually within 15 minutes');
    await _tap(tester, 'portal-save');

    final contacts = _savedPortal(repo)['contactAndSocials'] as Map;
    expect(contacts['urgentPhone'], '+52 984 000 0000');
    expect(
        (contacts['responseTime'] as Map)['en'], 'Usually within 15 minutes');
  });

  testWidgets('a slide can link to a catalog service from the list',
      (tester) async {
    final repo = await _pump(tester);
    await _tap(tester, 'portal-slide-target-0');
    await tester.tap(find.text('Grill').last);
    await tester.pumpAndSettle();
    await _tap(tester, 'portal-save');
    final slide = (_savedPortal(repo)['featuredSlides'] as List).single;
    expect(slide, containsPair('targetServiceId', 'svc_grill'));
  });

  testWidgets('removing a slide drops it from the block', (tester) async {
    final repo = await _pump(tester);
    await _tap(tester, 'portal-slide-remove-0');
    await _tap(tester, 'portal-save');
    expect(_savedPortal(repo)['featuredSlides'], isEmpty);
  });

  testWidgets('bad links, a bad email or a slide without image block saving',
      (tester) async {
    final repo = await _pump(tester);
    await _type(tester, _field('contactAndSocials.instagram'), 'instagram');
    await _type(tester, _field('contactAndSocials.reservationsEmail'), 'x');
    await _type(tester, _inSlide(0, 'imageUrlOrPath'), '');
    await _tap(tester, 'portal-save');
    expect(repo.updates, isEmpty);
    expect(find.text('Use a full https:// link'), findsWidgets);
    expect(find.text('Enter a valid email'), findsOneWidget);
    expect(find.text('Required'), findsWidgets);
  });

  Finder inWelcome(int i, String path) => find.descendant(
      of: find.byKey(Key('welcome-slide-$i')), matching: _field(path));

  testWidgets('the welcome modal saves its switch, story and slides',
      (tester) async {
    final repo = await _pump(tester);
    await _tap(tester, 'svc-welcomeModal.enabled');
    await _type(tester, _field('welcomeModal.story.en'), 'More than a villa.');
    await _tap(tester, 'welcome-slide-add');
    await _type(tester, inWelcome(1, 'title.en'), 'Rooftop grill');
    await _type(tester, inWelcome(1, 'imageUrlOrPath'),
        'catalog/branding/services/grill/a.jpg');
    await _tap(tester, 'portal-save');

    final modal = _savedPortal(repo)['welcomeModal'] as Map;
    expect(modal['enabled'], isTrue);
    expect((modal['story'] as Map)['en'], 'More than a villa.');
    expect((modal['headline'] as Map)['en'], 'Welcome, {firstName}');
    final slides = modal['slides'] as List;
    expect(slides, hasLength(2));
    expect(slides[0], containsPair('targetServiceId', 'svc_sail'));
    expect((slides[1] as Map)['title'], containsPair('en', 'Rooftop grill'));
    expect(_savedPortal(repo)['featuredSlides'], hasLength(1));
  });

  testWidgets('the welcome modal saves its copy for package stays (ADR-015)',
      (tester) async {
    final repo = await _pump(tester);
    expect(find.text('Package stays (VPO)'), findsOneWidget);
    await _type(
        tester, _field('welcomeModal.packageCopy.eyebrow.en'), 'YOUR PACKAGE');
    await _type(tester, _field('welcomeModal.packageCopy.story.en'),
        'Everything is arranged.');
    await _tap(tester, 'portal-save');

    final copy = (_savedPortal(repo)['welcomeModal'] as Map)['packageCopy'];
    expect((copy as Map)['eyebrow'], containsPair('en', 'YOUR PACKAGE'));
    expect(copy['story'], containsPair('en', 'Everything is arranged.'));
  });

  testWidgets('welcome slides open services only (no external link field)',
      (tester) async {
    await _pump(tester);
    expect(find.byKey(const Key('welcome-slide-0')), findsOneWidget);
    expect(inWelcome(0, 'externalUrl'), findsNothing);
    expect(find.byKey(const Key('portal-slide-0')), findsOneWidget);
  });

  testWidgets('a welcome slide without image blocks saving', (tester) async {
    final repo = await _pump(tester);
    await _tap(tester, 'welcome-slide-add');
    await _tap(tester, 'portal-save');
    expect(repo.updates, isEmpty);
  });

  testWidgets('saving General keeps the guest portal content untouched',
      (tester) async {
    final repo = await _pump(tester);
    await _tap(tester, 'settings-tab-general');
    await _tap(tester, 'settings-save');
    expect(repo.updates.single.toJson().containsKey('portalContent'), isFalse);
  });
}
