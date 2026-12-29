import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kachava_guest_portal/data/guest_api.dart';

import 'support/fake_guest_api.dart';
import 'support/fixtures.dart';

/// Arrives Tue Nov 3, leaves Sun Nov 8; check-in opens Nov 1 (2 days).
FakeGuestApi _api({Map<String, dynamic>? stay}) => FakeGuestApi(
      stay: stay ?? stayJson(checkIn: '2026-11-03', checkOut: '2026-11-08'),
      catalog: fullCatalog(),
    );

Future<void> _tap(WidgetTester tester, String key) async {
  final target = find.byKey(Key(key)).first;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

/// Lead guest (prefilled with the reservation name): nationality, passport
/// number, date of birth typed in the picker and, unless [photo] is false,
/// the passport photo.
Future<void> _fillLead(WidgetTester tester, {bool photo = true}) async {
  expect(
      tester
          .widget<TextField>(find.byKey(const Key('checkin-guest-0-name')))
          .controller!
          .text,
      'Ana Ruiz');
  await tester.enterText(
      find.byKey(const Key('checkin-guest-0-nationality')), 'Mexico');
  await tester.enterText(
      find.byKey(const Key('checkin-guest-0-passport')), 'g123');
  await _tap(tester, 'checkin-guest-0-dob');
  await tester.enterText(find.byType(TextField).last, '04/12/1990');
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
  if (photo) await _tap(tester, 'checkin-guest-0-photo');
}

/// Guest 2 of the reservation: every field and, unless [photo] is false,
/// the passport photo.
Future<void> _fillSecond(WidgetTester tester, {bool photo = true}) async {
  await tester.enterText(
      find.byKey(const Key('checkin-guest-1-name')), 'Leo Ruiz');
  await tester.enterText(
      find.byKey(const Key('checkin-guest-1-nationality')), 'Mexico');
  await tester.enterText(
      find.byKey(const Key('checkin-guest-1-passport')), 'g456');
  await _tap(tester, 'checkin-guest-1-dob');
  await tester.enterText(find.byType(TextField).last, '06/01/2015');
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
  if (photo) await _tap(tester, 'checkin-guest-1-photo');
}

void main() {
  testWidgets('hero: configured welcome over the villa photo', (tester) async {
    await pumpPortal(tester, api: _api());
    expect(find.byKey(const Key('villa-hero')), findsOneWidget);
    expect(find.byKey(const Key('hero-mandala')), findsOneWidget);
    expect(find.text('Welcome to the resort'), findsOneWidget);
    expect(find.text('Expedite your check-in'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('hero: greets the guest by first name, like the welcome modal',
      (tester) async {
    await pumpPortal(tester,
        api: _api(
            stay: stayJson(
                checkIn: '2026-11-03',
                checkOut: '2026-11-08',
                portal: {
              ...portalJson(),
              'welcomeTitle': {
                'en': 'Welcome to Kachava Lux, {firstName}',
                'es': 'Te damos la bienvenida a Kachava Lux, {firstName}',
              },
            })));
    expect(find.text('Welcome to Kachava Lux, Ana'), findsOneWidget);
    expect(find.textContaining('{firstName}'), findsNothing);
    await unmount(tester);
  });

  testWidgets('dates: check-in → check-out with weekday and resort times',
      (tester) async {
    await pumpPortal(tester, api: _api());
    final dates = find.byKey(const Key('stay-dates'));
    for (final text in [
      'Check-In',
      'Check-Out',
      'Nov 03 · Tuesday',
      'Nov 08 · Sunday',
      '3:00 PM',
      '11:00 AM',
    ]) {
      expect(
          find.descendant(of: dates, matching: find.text(text)), findsOneWidget,
          reason: text);
    }
    await tester.tap(find.byKey(const Key('lang-es')));
    await tester.pumpAndSettle();
    expect(find.text('03 nov · martes'), findsOneWidget);
    expect(find.text('3:00 PM'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('check-in is offered any time before arrival, weeks ahead',
      (tester) async {
    await pumpPortal(tester, api: _api(), now: DateTime.utc(2026, 10, 1, 10));
    expect(find.byKey(const Key('checkin-cta')), findsOneWidget);
    expect(find.textContaining('Check-in opens'), findsNothing);
    await unmount(tester);
  });

  testWidgets(
      'Expedite Villa Check-In: confirm, every guest with passport, waiver',
      (tester) async {
    final api = await pumpPortal(tester,
        api: _api(), picker: FakePhotoPicker(samplePhoto));
    expect(find.text('Expedite Villa Check-In'), findsOneWidget);
    await _tap(tester, 'checkin-cta');
    expect(find.byKey(const Key('checkin-sheet')), findsOneWidget);
    // The villa reads by its name, never its number.
    final sheet = find.byKey(const Key('checkin-sheet'));
    expect(
        find.descendant(
            of: sheet, matching: find.text('Private 3-Bedroom Villa')),
        findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.text('Casa Ceiba')),
        findsNothing);

    await _tap(tester, 'checkin-confirm');
    await _tap(tester, 'checkin-next');
    // One card per person on the reservation (2), the lead guest first.
    expect(find.byKey(const Key('checkin-guest-0')), findsOneWidget);
    expect(find.byKey(const Key('checkin-guest-1')), findsOneWidget);
    expect(find.byKey(const Key('checkin-guest-2')), findsNothing);
    await _fillLead(tester);
    await _fillSecond(tester);
    await _tap(tester, 'checkin-next');
    expect(find.text('I release the resort'), findsOneWidget);
    await tester.enterText(
        find.byKey(const Key('checkin-waiver-name')), 'Ana Ruiz');
    await _tap(tester, 'checkin-submit');

    expect(api.writes.map((w) => w.$1),
        ['release-waiver', 'id-upload', 'id-upload', 'digital-checkin']);
    const photo = '/private/stays/s1/concierge/identity-document/leak.jpg';
    expect(api.writes.last.$2, {
      'partyGuests': [
        {
          'fullName': 'Ana Ruiz',
          'nationality': 'Mexico',
          'dateOfBirth': '1990-04-12',
          'passportNumber': 'G123',
          'passportPhotoPath': photo,
        },
        {
          'fullName': 'Leo Ruiz',
          'nationality': 'Mexico',
          'dateOfBirth': '2015-06-01',
          'passportNumber': 'G456',
          'passportPhotoPath': photo,
        },
      ]
    });
    expect(find.byKey(const Key('checkin-sheet')), findsNothing);
    expect(find.text('Villa Check-In Complete ✓'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('every guest on the reservation needs their passport',
      (tester) async {
    final api = await pumpPortal(tester,
        api: _api(), picker: FakePhotoPicker(samplePhoto));
    await _tap(tester, 'checkin-cta');
    FilledButton next() =>
        tester.widget<FilledButton>(find.byKey(const Key('checkin-next')));
    expect(next().onPressed, isNull);
    await _tap(tester, 'checkin-confirm');
    await _tap(tester, 'checkin-next');
    expect(next().onPressed, isNull, reason: 'lead guest still empty');
    await _fillLead(tester, photo: false);
    expect(next().onPressed, isNull, reason: 'the resort asks for a passport');
    await _tap(tester, 'checkin-guest-0-photo');
    expect(next().onPressed, isNull, reason: 'guest 2 is still empty');
    await _fillSecond(tester, photo: false);
    expect(next().onPressed, isNull, reason: "guest 2's passport photo");
    await _tap(tester, 'checkin-guest-1-photo');
    expect(next().onPressed, isNotNull, reason: 'both passports are in');
    await _tap(tester, 'checkin-next');
    final submit =
        tester.widget<FilledButton>(find.byKey(const Key('checkin-submit')));
    expect(submit.onPressed, isNull, reason: 'the waiver name is missing');
    expect(api.writes, isEmpty);
    await unmount(tester);
  });

  testWidgets('a failed check-in keeps the sheet open and says so',
      (tester) async {
    final api = _api()..writeFailure = FailureKind.unreachable;
    await pumpPortal(tester, api: api, picker: FakePhotoPicker(samplePhoto));
    await _tap(tester, 'checkin-cta');
    await _tap(tester, 'checkin-confirm');
    await _tap(tester, 'checkin-next');
    await _fillLead(tester);
    await _fillSecond(tester);
    await _tap(tester, 'checkin-next');
    await tester.enterText(
        find.byKey(const Key('checkin-waiver-name')), 'Ana Ruiz');
    await _tap(tester, 'checkin-submit');
    expect(find.byKey(const Key('checkin-sheet')), findsOneWidget);
    expect(find.text("Couldn't send"), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('express check-out on the departure day, in house',
      (tester) async {
    final api = await pumpPortal(tester,
        api: _api(
            stay: stayJson(
                status: 'ACTIVE_STAY',
                checkIn: '2026-11-03',
                checkOut: '2026-11-08')),
        now: DateTime.utc(2026, 11, 8, 8));
    expect(find.text('Check-Out'), findsWidgets);
    await _tap(tester, 'checkout-cta');
    await _tap(tester, 'checkout-confirm');
    expect(api.writes.single.$1, 'express-checkout');
    expect(find.text('Check-out requested ✓'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('villa summary: name, category, party, reservation and VPO',
      (tester) async {
    await pumpPortal(tester,
        api: _api(
            stay: stayJson(
                checkIn: '2026-11-03',
                checkOut: '2026-11-08',
                ratePlan: 'VPO')));
    final panel = find.byKey(const Key('villa-summary'));
    expect(
        find.descendant(of: panel, matching: find.textContaining('Casa Ceiba')),
        findsNothing,
        reason: 'the villa assigned can change: guests see only its category');
    for (final text in [
      'Private 3-Bedroom Villa',
      'VPO Package',
      '5 nights',
      '2 adults',
      '1 child under 3',
      'KL-4821',
    ]) {
      expect(find.descendant(of: panel, matching: find.textContaining(text)),
          findsWidgets,
          reason: text);
    }
    expect(find.byKey(const Key('home-strip')), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('quick actions: waiver, add-ons, map and directory',
      (tester) async {
    final links = RecordingLinkOpener();
    final api = await pumpPortal(tester, api: _api(), links: links);

    await _tap(tester, 'action-waiver');
    await tester.enterText(find.byKey(const Key('waiver-name')), 'Ana Ruiz');
    await _tap(tester, 'waiver-sign');
    expect(api.writes.single.$1, 'release-waiver');
    expect(api.writes.single.$2, {'fullName': 'Ana Ruiz'});
    expect(find.text('✓ Signed'), findsOneWidget);

    await _tap(tester, 'action-map');
    expect(find.text('Gate 1, coastal road'), findsOneWidget);
    expect(find.text('20.6296 N, 87.0739 W'), findsOneWidget);
    await _tap(tester, 'map-open');
    expect(links.opened.single.toString(), 'https://maps.test/resort');
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await _tap(tester, 'action-directory');
    for (final text in [
      'Check-In Instructions',
      'Villa Information',
      'House Rules & Policies',
      'Quiet hours 11 PM to 7 AM',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await _tap(tester, 'action-addons');
    expect(find.byKey(const Key('screen-services')), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('guest information: FAQ answers open; emergency numbers call',
      (tester) async {
    final portal = portalJson()
      ..['faq'] = [
        {
          'question': {'en': 'Is the pool heated?', 'es': '¿Climatizada?'},
          'answer': {'en': 'Yes, all year.', 'es': 'Sí, todo el año.'},
        }
      ]
      ..['emergencyContacts'] = [
        {
          'label': {'en': 'Red Cross', 'es': 'Cruz Roja'},
          'phone': '065',
        }
      ];
    final links = RecordingLinkOpener();
    await pumpPortal(tester,
        api: _api(
            stay: stayJson(
                checkIn: '2026-11-03', checkOut: '2026-11-08', portal: portal)),
        links: links);

    await _tap(tester, 'action-directory');
    expect(find.text('Frequent questions'), findsOneWidget);
    expect(find.text('Yes, all year.'), findsNothing);
    await tester.tap(find.text('Is the pool heated?'));
    await tester.pumpAndSettle();
    expect(find.text('Yes, all year.'), findsOneWidget);
    expect(find.text('Emergency numbers'), findsOneWidget);
    await _tap(tester, 'emergency-0');
    expect(links.opened.single, Uri.parse('tel:065'));
    await unmount(tester);
  });

  testWidgets('featured: a slide opens its service or its external page',
      (tester) async {
    final links = RecordingLinkOpener();
    await pumpPortal(tester, api: _api(), links: links);
    expect(find.text('Spa day'), findsOneWidget);
    await _tap(tester, 'featured-slide-slide-1');
    expect(find.byKey(const Key('detail-primary')), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await tester.drag(
        find.byKey(const Key('featured-carousel')), const Offset(-300, 0));
    await tester.pumpAndSettle();
    await _tap(tester, 'featured-slide-slide-2');
    expect(links.opened.single.toString(), 'https://journal.test');
    await unmount(tester);
  });

  testWidgets('contact: message the Resort Host, email and circled socials',
      (tester) async {
    final links = RecordingLinkOpener();
    await pumpPortal(tester, api: _api(), links: links);
    expect(find.text('© The resort'), findsOneWidget);
    expect(find.byKey(const Key('social-tiktok')), findsNothing);
    await _tap(tester, 'contact-email');
    await _tap(tester, 'social-instagram');
    expect(links.opened.map((u) => u.toString()), [
      'mailto:stay@resort.test',
      'https://instagram.test/resort',
    ]);
    await _tap(tester, 'contact-message-host');
    expect(find.byKey(const Key('screen-host')), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('an unconfigured portal hides its blocks, inventing nothing',
      (tester) async {
    await pumpPortal(tester,
        api: _api(
            stay: stayJson(
                checkIn: '2026-11-03',
                checkOut: '2026-11-08',
                portal: const {})));
    expect(find.text('Welcome'), findsOneWidget);
    for (final key in [
      'featured-carousel',
      'action-map',
      'action-directory',
      'contact-email',
      'social-instagram',
    ]) {
      expect(find.byKey(Key(key)), findsNothing, reason: key);
    }
    expect(find.byKey(const Key('wifi-button')), findsNothing);
    await unmount(tester);
  });
}
