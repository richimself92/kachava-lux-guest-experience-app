import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_guest_portal/application/portal_controller.dart';
import 'package:kachava_guest_portal/core/storage/device_prefs.dart';
import 'package:kachava_guest_portal/core/theme/kachava_theme.dart';
import 'package:kachava_guest_portal/data/guest_api.dart';
import 'package:kachava_guest_portal/domain/catalog.dart';
import 'package:kachava_guest_portal/domain/journey.dart';
import 'package:kachava_guest_portal/domain/trip.dart';
import 'package:kachava_guest_portal/domain/json_read.dart';
import 'package:kachava_guest_portal/presentation/common/widgets.dart';
import 'package:kachava_guest_portal/presentation/forms/booking_form.dart';
import 'package:kachava_guest_portal/presentation/forms/form_scaffold.dart'
    show ChoiceCard;
import 'package:kachava_guest_portal/presentation/forms/order_form.dart';
import 'package:kachava_guest_portal/presentation/forms/preference_forms.dart';
import 'package:kachava_guest_portal/presentation/forms/trip_wizard.dart';

import 'support/fake_guest_api.dart';
import 'support/fixtures.dart';

Future<PortalController> _controller(FakeGuestApi api,
    {MemoryDevicePrefs? prefs}) async {
  final c = PortalController(
    api: api,
    prefs: prefs ?? MemoryDevicePrefs(),
    initialUri: portalUri(),
    clock: clockAt(DateTime.utc(2026, 11, 1, 10)),
  );
  await c.refresh();
  return c;
}

CatalogService _svc(PortalController c, String id) =>
    c.catalog.firstWhere((s) => s.id == id);

/// Opens [form] from a host page so pop + toast behave like the app.
Future<void> _open(WidgetTester tester, Widget form,
    {Size size = const Size(390, 844)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(MaterialApp(
    theme: KachavaTheme.buildTheme(),
    home: Scaffold(
      body: Builder(
        builder: (ctx) => TextButton(
          onPressed: () => Navigator.of(ctx)
              .push(MaterialPageRoute<void>(builder: (_) => form)),
          child: const Text('open'),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

Future<void> _primary(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('form-primary')));
  await tester.pumpAndSettle();
}

/// Picks [value] from a dropdown, scrolling its menu when needed.
Future<void> _pickFromMenu(WidgetTester tester, Key field, String value) async {
  await tester.tap(find.byKey(field));
  await tester.pumpAndSettle();
  final item = find.text(value);
  await tester.scrollUntilVisible(item, 200,
      scrollable: find.byType(Scrollable).last);
  await tester.tap(item.last);
  await tester.pumpAndSettle();
}

/// Taps the stay day `YYYY-MM-DD` of a booking form.
Future<void> _pickStayDay(WidgetTester tester, String isoDay) async {
  await tester.ensureVisible(find.byKey(Key('booking-day-$isoDay')));
  await tester.tap(find.byKey(Key('booking-day-$isoDay')));
  await tester.pumpAndSettle();
}

Future<void> _pickDay(WidgetTester tester, Key field, String day) async {
  await tester.tap(find.byKey(field));
  await tester.pumpAndSettle();
  await tester.tap(find.text(day));
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
      'experiences list the reservation days, even across a month change',
      (tester) async {
    final api = FakeGuestApi(
        stay: stayJson(checkIn: '2026-12-31', checkOut: '2027-01-04'),
        catalog: [
          serviceJson(id: 'fire', section: 'EXPERIENCES', guestForm: const {
            'date': true,
            'time': true,
            'guests': true
          }, availability: const {
            'minLeadHours': 24,
            'timeSlots': [
              {'start': '18:00', 'end': '21:00'}
            ],
          }),
        ]);
    final c = PortalController(
      api: api,
      prefs: MemoryDevicePrefs(),
      initialUri: portalUri(),
      clock: clockAt(DateTime.utc(2026, 12, 19, 10)),
    );
    await c.refresh();
    await _open(tester,
        BookingForm(controller: c, service: _svc(c, 'fire'), title: 'Fire'));

    for (final day in [
      '2026-12-31',
      '2027-01-01',
      '2027-01-02',
      '2027-01-03',
      '2027-01-04'
    ]) {
      expect(find.byKey(Key('booking-day-$day')), findsOneWidget);
    }
    expect(find.byKey(const Key('booking-day-2026-12-30')), findsNothing);
    expect(find.text('Thu Dec 31'), findsOneWidget);
    await _pickStayDay(tester, '2027-01-02');
    final chosen = tester
        .widget<ChoiceChip>(find.byKey(const Key('booking-day-2027-01-02')));
    expect(chosen.selected, isTrue);
  });

  group('quoted ORDER (Villa Pre-Stocking: no prices)', () {
    testWidgets(
        'no money anywhere; count, substitution with help, quote note, answers',
        (tester) async {
      final catalog = fullCatalog()
        ..add(serviceJson(
          id: 'prestock-official',
          section: 'IN_VILLA',
          usageType: 'ORDER',
          kind: 'VILLA_STOCKING',
          pricing: const {
            'mode': 'ON_REQUEST',
            'amount': null,
            'currency': 'USD',
            'note': {
              'en': 'No payment is charged now.',
              'es': 'No se realiza ningún cargo en este momento.'
            },
          },
          items: [
            {
              ...itemJson('chips', nameEn: 'Potato crisps'),
              'priceUSD': null,
              'category': 'Snacks & Sweet Treats | Snacks y dulces',
            },
          ],
        )
          ..['categoryCovers'] = [
            {
              'category': 'Snacks & Sweet Treats | Snacks y dulces',
              'image': {
                'storagePath':
                    'catalog/branding/services/prestocking/snacks.jpg',
                'url': 'https://img.test/snacks.jpg',
                'alt': {'en': 'Popcorn', 'es': 'Palomitas'},
              },
            },
          ]
          ..['questions'] = [
            {
              'id': 'substitution',
              'label': {'en': 'Substitution preference', 'es': 'Preferencia'},
              'type': 'CHOICE',
              'perGuest': false,
              'required': true,
              'options': [
                {
                  'id': 'exact',
                  'label': {'en': 'Exact products only', 'es': 'Solo exactos'},
                  'help': {
                    'en': 'Omit the item if it is unavailable.',
                    'es': 'Omitir.'
                  },
                },
                {
                  'id': 'contact',
                  'label': {'en': 'Contact me first', 'es': 'Contáctame'},
                },
              ],
            },
            {
              'id': 'special_requests',
              'label': {'en': 'Special requests', 'es': 'Solicitudes'},
              'type': 'TEXT',
              'perGuest': false,
              'required': false,
              'help': {
                'en': 'All medications are excluded.',
                'es': 'Sin medicamentos.'
              },
            },
          ]);
      final api = FakeGuestApi(catalog: catalog);
      final c = await _controller(api);
      await _open(
          tester,
          OrderForm(
              controller: c,
              service: _svc(c, 'prestock-official'),
              title: 'Pre-stocking'));

      expect(find.textContaining(' | '), findsNothing,
          reason: 'a bilingual category never shows raw');
      expect(
          find.byKey(
              const Key('order-cover-Snacks & Sweet Treats | Snacks y dulces')),
          findsOneWidget,
          reason: 'the category cover heads its items');
      await tester.tap(find.byTooltip('+ Potato crisps'));
      await tester.pump();
      expect(find.text('1 items selected'), findsOneWidget);
      expect(find.textContaining(r'$'), findsNothing);

      await _primary(tester);
      expect(find.textContaining(r'$'), findsNothing, reason: 'review');
      expect(find.text('No payment is charged now.'), findsOneWidget);
      expect(find.text('Omit the item if it is unavailable.'), findsOneWidget);
      expect(find.text('All medications are excluded.'), findsOneWidget);
      await _primary(tester);
      expect(api.writes, isEmpty,
          reason: 'the substitution preference is required');

      await tester.tap(find.byKey(const Key('q-substitution-contact')));
      await tester.pump();
      await _primary(tester);
      expect((api.writes.single.$2! as Map)['answers'],
          {'substitution': 'contact'});
    });
  });

  group('ORDER', () {
    testWidgets(
        'steppers, sticky total, review, age check, Order after server OK',
        (tester) async {
      final api = FakeGuestApi(catalog: fullCatalog());
      final c = await _controller(api);
      await _open(
          tester,
          OrderForm(
              controller: c, service: _svc(c, 'bar'), title: '2.1 Pool bar'));
      expect(find.text('0 items · \$0 USD'), findsOneWidget);
      await tester.tap(find.byTooltip('+ Mojito'));
      await tester.pump();
      await tester.tap(find.byTooltip('+ Mojito'));
      await tester.pump();
      expect(find.text('2 items · \$28 USD'), findsOneWidget);
      await _primary(tester); // Review
      expect(find.text('Step 2 of 2'), findsOneWidget);
      await _primary(tester); // Order without age check
      expect(find.text('Confirm your age'), findsOneWidget);
      expect(api.writes, isEmpty);
      await tester.tap(find.byKey(const Key('age-check')));
      await _primary(tester);
      expect(api.writes.single.$1, 'order');
      expect(api.writes.single.$2, {
        'serviceId': 'bar',
        'items': [
          {'itemId': 'mojito', 'quantity': 2}
        ],
      });
      expect(find.text('Order sent'), findsOneWidget);
      expect(find.text('open'), findsOneWidget, reason: 'form closed');
    });

    testWidgets('Lux Bar: each bottle includes 6 mixers of the guest\'s choice',
        (tester) async {
      final api = FakeGuestApi(catalog: [
        serviceJson(
          id: 'luxbar',
          section: 'IN_VILLA',
          usageType: 'ORDER',
          kind: 'BAR',
          nameEn: 'Lux Bar',
          bar: const {'mixersPerBottle': 6},
          items: [
            itemJson('vodka', nameEn: 'Vodka', price: 92.71, category: 'Gin'),
            itemJson('tonic',
                nameEn: 'Tonic water', price: 0, category: 'Mixers'),
          ],
        ),
      ]);
      final c = await _controller(api);
      await _open(
          tester,
          OrderForm(
              controller: c, service: _svc(c, 'luxbar'), title: 'Lux Bar'));
      expect(
          find.text('Each bottle includes 6 mixers of your choice, '
              'at no extra cost.'),
          findsOneWidget);
      expect(find.text('0 of 0 selected'), findsOneWidget);
      expect(find.text('\$0 USD'), findsNothing,
          reason: 'mixers show no price');

      await tester.tap(find.byTooltip('+ Tonic water'));
      await tester.pump();
      expect(find.text('0 of 0 selected'), findsOneWidget,
          reason: 'no bottle yet, no mixer');

      await tester.tap(find.byTooltip('+ Vodka'));
      await tester.pump();
      await tester.tap(find.byTooltip('+ Tonic water'));
      await tester.pump();
      await tester.tap(find.byTooltip('+ Tonic water'));
      await tester.pump();
      expect(find.text('2 of 6 selected'), findsOneWidget);
      expect(find.text('1 bottle · 2 mixers included · \$92.71 USD'),
          findsOneWidget);
    });

    testWidgets('server error keeps the cart and offers Retry', (tester) async {
      final api = FakeGuestApi(catalog: fullCatalog())
        ..writeFailure = FailureKind.unreachable;
      final c = await _controller(api);
      await _open(
          tester,
          OrderForm(
              controller: c,
              service: _svc(c, 'stock'),
              title: '1.3 Villa stocking'));
      await tester.tap(find.byTooltip('+ Water'));
      await tester.pump();
      await _primary(tester);
      await _primary(tester);
      expect(find.text("Couldn't send"), findsOneWidget);
      expect(find.text('Order sent'), findsNothing);
      expect(find.text('1 × Water'), findsOneWidget);
      api.writeFailure = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Order sent'), findsOneWidget);
    });

    testWidgets('Save & exit keeps a draft per guest', (tester) async {
      final prefs = MemoryDevicePrefs();
      final c =
          await _controller(FakeGuestApi(catalog: fullCatalog()), prefs: prefs);
      await _open(tester,
          OrderForm(controller: c, service: _svc(c, 'stock'), title: '1.3'));
      await tester.tap(find.byTooltip('+ Coffee'));
      await tester.pump();
      await tester.tap(find.text('Save & exit'));
      await tester.pumpAndSettle();
      expect(
          c.journey!.taskById(1, 'section:IN_VILLA')!.state, TaskState.draft);
      await _open(tester,
          OrderForm(controller: c, service: _svc(c, 'stock'), title: '1.3'));
      expect(find.text('1 items · \$12 USD'), findsOneWidget);
    });
  });

  group('BOOKING', () {
    testWidgets(
        'breakfast: a dish per guest, then a time; full times are blocked',
        (tester) async {
      Json dish(String id, String name, String desc) => {
            ...itemJson(id, nameEn: name, price: 24),
            'description': {'en': desc, 'es': desc},
            'image': {
              'storagePath': 'catalog/items/$id.jpg',
              'url': 'https://img.test/$id.jpg',
              'alt': {'en': name, 'es': name},
              'usageRightsConfirmed': true,
            },
          };
      final api = FakeGuestApi(stay: stayJson(checkIn: '2026-11-03'), catalog: [
        serviceJson(
          id: 'brk',
          section: 'DINING',
          usageType: 'BOOKING',
          kind: 'BREAKFAST',
          nameEn: 'In-villa breakfast',
          pricing: const {'mode': 'FIXED'},
          guestForm: const {'date': true, 'time': true, 'notes': true},
          availability: const {
            'timeSlots': [
              {'start': '08:00', 'end': '09:00'},
              {'start': '09:00', 'end': '10:00'},
            ],
            'maxBookingsPerSlot': 2,
          },
          items: [
            dish('chilaquiles', 'Kachava Chilaquiles',
                'Crisp tortillas in salsa verde with crema and queso fresco.'),
            dish('benedict', 'Yucatán Benedict',
                'Poached eggs over cochinita pibil with hollandaise.'),
          ],
        ),
      ])
        ..fullSlots['2026-11-04'] = ['08:00'];
      final c = await _controller(api);
      await _open(
          tester,
          BookingForm(
              controller: c, service: _svc(c, 'brk'), title: 'Breakfast'));
      expect(
          find.text(
              'Crisp tortillas in salsa verde with crema and queso fresco.'),
          findsOneWidget);
      expect(
          tester
              .getSize(find.descendant(
                  of: find.byKey(const Key('dish-chilaquiles')),
                  matching: find.byType(ServicePhoto)))
              .width,
          greaterThanOrEqualTo(112));
      expect(find.text('0 of 2 dishes'), findsOneWidget);
      await _primary(tester);
      expect(find.text('Choose at least one dish'), findsOneWidget);
      await tester.tap(find.byTooltip('+ Kachava Chilaquiles'));
      await tester.pump();
      await tester.tap(find.byTooltip('+ Kachava Chilaquiles'));
      await tester.pump();
      expect(find.text('2 of 2 dishes'), findsOneWidget);
      final plusBenedict = tester.widget<IconButton>(find
          .ancestor(
              of: find.byTooltip('+ Yucatán Benedict'),
              matching: find.byType(IconButton))
          .first);
      expect(plusBenedict.onPressed, isNull, reason: 'one dish per guest');
      await _primary(tester);
      await _pickDay(tester, const Key('booking-date'), '4');
      await tester.pumpAndSettle();
      final eight =
          tester.widget<ChoiceChip>(find.byKey(const Key('slot-08:00')));
      expect(eight.onSelected, isNull, reason: 'two villas already at 8');
      expect(find.text('Fully booked'), findsOneWidget);
      await tester.tap(find.byKey(const Key('slot-09:00')));
      await tester.pump();
      await _primary(tester);
      expect(find.text('2 × Kachava Chilaquiles'), findsOneWidget);
      await _primary(tester);
      final body = api.writes.single.$2! as Map;
      expect(body['items'], [
        {'itemId': 'chilaquiles', 'quantity': 2}
      ]);
      expect(body.containsKey('itemId'), isFalse);
      expect(body['scheduledTimeSlot'], '09:00');
    });

    testWidgets('no date asked: date to be confirmed by the Resort Host',
        (tester) async {
      final api = FakeGuestApi(stay: stayJson(checkIn: '2026-11-03'), catalog: [
        serviceJson(
          id: 'tour',
          section: 'EXPERIENCES',
          usageType: 'BOOKING',
          kind: 'EXPERIENCE',
          nameEn: 'Sunset sail',
          guestForm: const {'guests': true, 'notes': true},
        ),
      ]);
      final c = await _controller(api);
      await _open(
          tester,
          BookingForm(
              controller: c, service: _svc(c, 'tour'), title: 'Sunset sail'));
      expect(find.byKey(const Key('booking-date')), findsNothing);
      await _primary(tester);
      expect(find.textContaining('Date to be confirmed'), findsOneWidget);
      await _primary(tester);
      final body = api.writes.single.$2! as Map;
      expect(body['scheduledDate'], '2026-11-03', reason: 'arrival day');
      expect((body['metadata'] as Map)['dateToConfirm'], isTrue);
    });

    testWidgets('date → slot → people → notes → Review → Book', (tester) async {
      final api = FakeGuestApi(catalog: fullCatalog());
      final c = await _controller(api);
      await _open(
          tester,
          BookingForm(
              controller: c, service: _svc(c, 'spa'), title: '1.4 Massage'));
      await _primary(tester);
      expect(find.text('Required'), findsNWidgets(2), reason: 'date and time');
      await _pickDay(tester, const Key('booking-date'), '3');
      await tester.tap(find.byKey(const Key('slot-16:00')));
      await tester.enterText(
          find.byKey(const Key('booking-notes')), 'Anniversary');
      await _primary(tester);
      expect(find.text('Nov 3 · 4:00 PM · 2 guests'), findsOneWidget);
      await _primary(tester);
      expect(api.writes.single.$2, {
        'serviceId': 'spa',
        'scheduledDate': '2026-11-03',
        'scheduledTimeSlot': '16:00',
        'partySize': 2,
        'metadata': {'notes': 'Anniversary'},
      });
      expect(find.text('Booking sent'), findsOneWidget);
    });
  });

  group('service questions', () {
    testWidgets('golf: afternoon 18 holes, tee time menu, answers per player',
        (tester) async {
      final catalog = fullCatalog();
      final spa = catalog.firstWhere((s) => s['serviceId'] == 'spa');
      spa
        ..['availability'] = {
          ...spa['availability'] as Map,
          'timeSlots': [
            for (final t in [
              '07:00',
              '07:20',
              '07:40',
              '08:00',
              '14:00',
              '14:20',
              '15:40',
              '16:00',
              '16:20',
              '18:20'
            ])
              {'start': t, 'end': t}
          ],
        }
        ..['items'] = [
          {
            ...itemJson('pm18', nameEn: '18 holes · Afternoon', price: 209),
            'timeWindow': {'start': '14:00', 'end': '16:00'},
          },
        ]
        ..['questions'] = [
          {
            'id': 'club_rental',
            'label': {'en': 'Club rental', 'es': 'Renta'},
            'type': 'YES_NO',
            'perGuest': true,
            'required': true
          },
          {
            'id': 'hand',
            'label': {'en': 'Hand', 'es': 'Mano'},
            'type': 'CHOICE',
            'perGuest': true,
            'required': true,
            'options': [
              {
                'id': 'right',
                'label': {'en': 'Right-handed', 'es': 'Diestro'}
              },
              {
                'id': 'left',
                'label': {'en': 'Left-handed', 'es': 'Zurdo'}
              },
            ],
            'showIf': {'questionId': 'club_rental', 'equals': 'true'},
          },
        ];
      final api = FakeGuestApi(catalog: catalog);
      final c = await _controller(api);
      await _open(tester,
          BookingForm(controller: c, service: _svc(c, 'spa'), title: 'Golf'));
      await tester.tap(find.byKey(const Key('option-pm18')));
      await tester.pump();
      await _primary(tester);
      await _pickDay(tester, const Key('booking-date'), '3');
      expect(find.byKey(const Key('slot-07:00')), findsNothing,
          reason: 'morning tee times are not the afternoon option');
      expect(find.byKey(const Key('slot-16:20')), findsNothing,
          reason: 'after 4:00 PM');
      await tester.tap(find.byKey(const Key('slot-16:00')));
      await tester.pumpAndSettle();
      while (find.byKey(const Key('booking-guest-1')).evaluate().isEmpty) {
        await _primary(tester);
      }
      expect(find.text('Guest 1 of 2'), findsOneWidget);
      await _primary(tester);
      expect(find.text('Required'), findsOneWidget, reason: 'club rental');
      await tester.tap(find.text('Yes'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('g1-hand-left')));
      await tester.pump();
      await _primary(tester);
      expect(find.text('Guest 2 of 2'), findsOneWidget);
      await tester.tap(find.text('No'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('g2-hand')), findsNothing);
      await _primary(tester);
      await _primary(tester);
      final body = api.writes.single.$2! as Map;
      expect(body['scheduledTimeSlot'], '16:00');
      expect((body['metadata'] as Map)['guestAnswers'], [
        {'club_rental': true, 'hand': 'left'},
        {'club_rental': false},
      ]);
    });

    testWidgets('pillow: the bedroom, limited to the villa size',
        (tester) async {
      final catalog = fullCatalog();
      catalog.firstWhere((s) => s['serviceId'] == 'pillow')['questions'] = [
        {
          'id': 'bedrooms',
          'label': {'en': 'Bedroom', 'es': 'Recámara'},
          'type': 'MULTI_CHOICE',
          'perGuest': false,
          'required': true,
          'options': [
            {
              'id': 'master_king',
              'label': {'en': 'Master King', 'es': 'Master King'}
            },
            {
              'id': 'queen_suite_1',
              'label': {'en': 'Queen Suite 1', 'es': 'Queen Suite 1'},
              'minVillaBedrooms': 2
            },
            {
              'id': 'queen_suite_2',
              'label': {'en': 'Queen Suite 2', 'es': 'Queen Suite 2'},
              'minVillaBedrooms': 3
            },
          ],
        },
      ];
      final api = FakeGuestApi(stay: {
        ...stayJson(checkIn: '2026-11-03'),
        'villa': {'bedrooms': 2},
      }, catalog: catalog);
      final c = await _controller(api);
      await _open(
          tester,
          PreferenceForm(
              controller: c, service: _svc(c, 'pillow'), title: 'Pillow menu'));
      expect(find.text('Queen Suite 2'), findsNothing, reason: '2 bedrooms');
      await tester.tap(find.byKey(const Key('choice-firm')));
      await tester.pump();
      await _primary(tester);
      expect(api.writes, isEmpty, reason: 'the bedroom is required');
      expect(
          find.descendant(
              of: find.byKey(const Key('choice-firm')),
              matching: find.text('Queen Suite 1')),
          findsOneWidget,
          reason: 'the bedroom is asked inside the chosen pillow');
      await tester
          .tap(find.byKey(const Key('choice-firm-bedrooms-queen_suite_1')));
      await tester.pump();
      await _primary(tester);
      expect((api.writes.single.$2! as Map)['metadata'], {
        'answers': {
          'bedrooms': ['queen_suite_1']
        }
      });
    });
  });

  group('PREFERENCE', () {
    testWidgets('choice cards → Save sends one booking per choice',
        (tester) async {
      final api = FakeGuestApi(
          stay: stayJson(checkIn: '2026-11-03'), catalog: fullCatalog());
      final c = await _controller(api);
      await _open(
          tester,
          PreferenceForm(
              controller: c, service: _svc(c, 'pillow'), title: 'Pillow menu'));
      expect(find.text('Change until Nov 2, 12:00 AM'), findsOneWidget);
      await tester.tap(find.byKey(const Key('choice-firm')));
      await tester.pump();
      await _primary(tester);
      expect(api.writes.single.$2, {
        'serviceId': 'pillow',
        'itemId': 'firm',
        'scheduledDate': '2026-11-03'
      });
      expect(find.text('Choice saved'), findsOneWidget);
    });

    testWidgets('choice photos are medium squares and descriptions read whole',
        (tester) async {
      const desc = 'Warm amber and pink pepper layered over rose, jasmine, '
          'cardamom, vanilla, and incense—an enveloping, sensual evening ritual.';
      final api = FakeGuestApi(stay: stayJson(checkIn: '2026-11-03'), catalog: [
        serviceJson(
          id: 'aroma',
          section: 'IN_VILLA',
          usageType: 'PREFERENCE',
          kind: 'PREFERENCE',
          nameEn: 'Sleep Well Aromatherapy',
          pricing: const {'mode': 'INCLUDED'},
          preference: const {'selection': 'SINGLE'},
          items: [
            {
              ...itemJson('moon', nameEn: 'Moon Ritual'),
              'description': const {'en': desc, 'es': desc},
              'image': const {
                'storagePath': 'catalog/items/moon.jpg',
                'url': 'https://img.test/moon.jpg',
                'alt': {'en': 'Amber and rose', 'es': 'Ámbar y rosa'},
                'usageRightsConfirmed': true,
              },
            },
          ],
        ),
      ]);
      final c = await _controller(api);
      await _open(
          tester,
          PreferenceForm(
              controller: c,
              service: _svc(c, 'aroma'),
              title: 'Sleep Well Aromatherapy'));
      final photo = tester.getSize(find.descendant(
          of: find.byKey(const Key('choice-moon')),
          matching: find.byType(ServicePhoto)));
      expect(photo.width, greaterThanOrEqualTo(112));
      expect(photo.height, greaterThanOrEqualTo(112));
      expect(tester.widget<Text>(find.text(desc)).maxLines,
          greaterThanOrEqualTo(4));
    });

    testWidgets('changing a single choice replaces the saved one',
        (tester) async {
      final api = FakeGuestApi(
          stay: stayJson(checkIn: '2026-11-03', bookings: [
            bookingJson('b-soft', 'pillow',
                usageType: 'PREFERENCE', section: 'IN_VILLA', itemId: 'soft'),
          ]),
          catalog: fullCatalog());
      final c = await _controller(api);
      await _open(
          tester,
          PreferenceForm(
              controller: c, service: _svc(c, 'pillow'), title: 'Pillow menu'));
      await tester.tap(find.byKey(const Key('choice-firm')));
      await tester.pump();
      await _primary(tester);
      expect(api.writes.map((w) => w.$1), ['booking', 'cancelBooking'],
          reason: 'Firm is booked, then the earlier Soft choice is withdrawn');
      expect(api.writes.last.$2, 'b-soft');
      expect(find.text('Choice saved'), findsOneWidget);
    });

    testWidgets('pillows per bedroom: both types in every bedroom',
        (tester) async {
      final api = FakeGuestApi(stay: {
        ...stayJson(checkIn: '2026-11-03', bookings: [
          {
            ...bookingJson('b-soft', 'pillow',
                usageType: 'PREFERENCE', section: 'IN_VILLA', itemId: 'soft'),
            'answers': {'bedroom': 'room-1'},
          },
        ]),
        'villa': {'bedrooms': 2},
      }, catalog: [
        {
          ...fullCatalog().firstWhere((s) => s['id'] == 'pillow'),
          'questions': [
            {
              'id': 'bedroom',
              'type': 'CHOICE',
              'required': true,
              'label': {'en': 'Bedroom', 'es': 'Recámara'},
              'options': [
                {
                  'id': 'room-1',
                  'label': {'en': 'Room 1', 'es': 'Recámara 1'}
                },
                {
                  'id': 'room-2',
                  'label': {'en': 'Room 2', 'es': 'Recámara 2'},
                  'minVillaBedrooms': 2
                },
                {
                  'id': 'room-3',
                  'label': {'en': 'Room 3', 'es': 'Recámara 3'},
                  'minVillaBedrooms': 3
                },
              ],
            },
          ],
        },
      ]);
      final c = await _controller(api);
      await _open(
          tester,
          PreferenceForm(
              controller: c, service: _svc(c, 'pillow'), title: 'Pillow menu'));
      expect(find.text('Room 1'), findsOneWidget);
      expect(find.text('Room 2'), findsOneWidget);
      expect(find.text('Room 3'), findsNothing, reason: '2 bedrooms');
      expect(find.text('Soft'), findsNWidgets(2), reason: 'every bedroom');
      expect(find.text('Firm'), findsNWidgets(2));
      Finder card(String room, String item) =>
          find.byKey(Key('room-$room-$item'));
      expect(tester.widget<ChoiceCard>(card('room-1', 'soft')).selected, isTrue,
          reason: 'the saved pillow of Room 1');
      await tester.tap(card('room-1', 'firm'));
      await tester.pump();
      await tester.ensureVisible(card('room-2', 'firm'));
      await tester.tap(card('room-2', 'firm'));
      await tester.pump();
      expect(tester.widget<ChoiceCard>(card('room-1', 'firm')).selected, isTrue,
          reason: 'a bedroom keeps its own choice');
      await tester.ensureVisible(card('room-1', 'soft'));
      await tester.tap(card('room-1', 'soft'));
      await tester.pump();
      await _primary(tester);
      final booked = [
        for (final w in api.writes.where((w) => w.$1 == 'booking'))
          '${(w.$2! as Map)['itemId']} '
              '${((w.$2! as Map)['metadata'] as Map)['answers']}'
      ];
      expect(booked, ['firm {bedroom: room-1}', 'firm {bedroom: room-2}']);
      expect(api.writes.last, ('cancelBooking', 'b-soft'));
    });

    Future<void> chooseDiet(WidgetTester tester, String label) async {
      await tester.tap(find.byKey(const Key('diet-select')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
    }

    Future<FakeGuestApi> openPreferences(WidgetTester tester) async {
      final api = FakeGuestApi(catalog: fullCatalog());
      final c = await _controller(api);
      await _open(
          tester,
          PreferencesWizard(
              controller: c,
              services: [_svc(c, 'pillow')],
              title: '1.2 Preferences'));
      return api;
    }

    testWidgets('1.2 diet is a dropdown and allergies are tap-to-select chips',
        (tester) async {
      final api = await openPreferences(tester);
      expect(find.byKey(const Key('diet-field')), findsNothing);
      expect(find.byKey(const Key('allergies-field')), findsNothing);
      await chooseDiet(tester, 'Pescatarian');
      await tester.tap(find.byKey(const Key('allergy-peanuts')));
      await tester.tap(find.byKey(const Key('allergy-shellfish')));
      await tester.pump();
      await _primary(tester);
      expect(api.writes.first.$2, {
        'dietary': 'Pescatarian',
        'allergies': ['Peanuts', 'Shellfish'],
      });
    });

    testWidgets('1.2 Other diet and Other allergy open a short text field',
        (tester) async {
      final api = await openPreferences(tester);
      expect(find.byKey(const Key('diet-other')), findsNothing);
      await chooseDiet(tester, 'Other');
      await _primary(tester);
      expect(find.text('Required'), findsOneWidget, reason: 'Other is empty');
      await tester.enterText(find.byKey(const Key('diet-other')), 'Raw food');
      await tester.tap(find.byKey(const Key('allergy-other')));
      await tester.pump();
      await tester.enterText(find.byKey(const Key('allergies-other')), 'Kiwi');
      await _primary(tester);
      expect(api.writes.first.$2, {
        'dietary': 'Raw food',
        'allergies': ['Kiwi'],
      });
    });

    testWidgets(
        '1.2 wizard: diet, celebration, pets, then one page per service',
        (tester) async {
      final api = await openPreferences(tester);
      expect(find.text('Step 1 of 4'), findsOneWidget);
      await _primary(tester);
      expect(find.text('Required'), findsOneWidget);
      await chooseDiet(tester, 'No restrictions');
      await _primary(tester);
      expect(api.writes.first.$1, 'preferences');
      expect(api.writes.first.$2, {'dietary': 'None', 'allergies': <String>[]});

      expect(find.text('Step 2 of 4'), findsOneWidget);
      expect(find.text('Celebrating something?'), findsOneWidget);
      await _primary(tester);
      expect(find.text('Required'), findsOneWidget, reason: 'pick one');
      await tester.tap(find.byKey(const Key('celebration-BIRTHDAY')));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byKey(const Key('celebration-honoree')), 'Ana');
      await _primary(tester);
      expect(api.writes.last.$2, {
        'celebration': {
          'type': 'BIRTHDAY',
          'date': null,
          'honoree': 'Ana',
          'note': ''
        }
      });

      expect(find.text('Step 3 of 4'), findsOneWidget);
      await tester.tap(find.text('Yes'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('pet-0-CAT')), findsNothing,
          reason: 'cats are not offered');
      expect(find.byKey(const Key('pet-0-OTHER')), findsNothing,
          reason: 'the resort accepts dogs only');
      expect(find.byKey(const Key('pet-0-DOG')), findsNothing,
          reason: 'a single species needs no choice');
      await _primary(tester);
      expect(find.text('Step 3 of 4'), findsOneWidget,
          reason: 'the pet needs a name and weight');
      await tester.enterText(find.byKey(const Key('pet-0-name')), 'Luna');
      await tester.enterText(find.byKey(const Key('pet-0-weight')), '12');
      await tester.pump();
      await _primary(tester);
      expect(api.writes.last.$2, {
        'pets': {
          'travelling': true,
          'pets': [
            {'species': 'DOG', 'name': 'Luna', 'weightLbs': 12.0}
          ],
          'note': '',
        }
      });

      expect(find.text('Step 4 of 4'), findsOneWidget);
      await tester.tap(find.byKey(const Key('choice-soft')));
      await tester.pump();
      await _primary(tester);
      expect(api.writes.last.$1, 'booking');
      expect(find.text('Preferences saved'), findsOneWidget);
    });
  });

  group('TRIP wizard', () {
    Future<(FakeGuestApi, PortalController)> openTrip(WidgetTester tester,
        {CoreTask? core}) async {
      final api = FakeGuestApi(catalog: fullCatalog());
      final c = await _controller(api);
      await _open(
          tester,
          TripWizard(
              controller: c,
              service: _svc(c, 'trip1'),
              title: '1.1 Flight & transfer',
              presetType: TripType.arrival,
              core: core ?? CoreTask.flight));
      return (api, c);
    }

    testWidgets('VPO stays get the included SUV instead of the paid one',
        (tester) async {
      final catalog = fullCatalog();
      final trip = catalog.firstWhere((s) => s['serviceId'] == 'trip1');
      trip['items'] = [
        ...trip['items'] as List,
        {
          ...itemJson('suv-vpo',
              nameEn: 'SUV', capacity: const {'passengers': 6, 'luggage': 6}),
          'priceUSD': null,
          'includedIn': ['VPO'],
          'includedInSources': ['DIRECT_VPO'],
        },
      ];
      final api = FakeGuestApi(stay: {
        ...stayJson(),
        'ratePlan': 'VPO',
        'reservationSource': 'DIRECT_VPO',
        'experienceMode': 'PACKAGE',
      }, catalog: catalog);
      final c = await _controller(api);
      await _open(
          tester,
          TripWizard(
              controller: c,
              service: _svc(c, 'trip1'),
              title: '1.1 Flight & transfer',
              presetType: TripType.arrival,
              core: CoreTask.flight));
      await _pickDay(tester, const Key('trip-date'), '3');
      await _pickFromMenu(tester, const Key('trip-time'), '2:30 PM');
      await _primary(tester);
      await tester.enterText(find.byKey(const Key('trip-airline')), 'AA');
      await tester.enterText(find.byKey(const Key('trip-flight')), 'AA 1482');
      await _primary(tester);

      expect(find.byKey(const Key('vehicle-suv')), findsNothing);
      expect(find.byKey(const Key('vehicle-suv-vpo')), findsOneWidget);
      expect(find.textContaining('Included in your package ✓'), findsOneWidget);
    });

    testWidgets(
        'a stay whose inclusion covers the transfer sees its priced vehicles '
        'as included', (tester) async {
      final api = FakeGuestApi(stay: {
        ...stayJson(ratePlan: 'VPO'),
        'reservationSource': 'DIRECT_VPO',
        'experienceMode': 'PACKAGE',
        'packageEntitlements': [
          {
            'serviceId': 'trip1',
            'itemId': null,
            'includedQuantity': 2,
            'usedQuantity': 0,
            'remainingQuantity': 2,
          },
        ],
      }, catalog: fullCatalog());
      final c = await _controller(api);
      await _open(
          tester,
          TripWizard(
              controller: c,
              service: _svc(c, 'trip1'),
              title: '1.1 Flight & transfer',
              presetType: TripType.arrival,
              core: CoreTask.flight));
      await _pickDay(tester, const Key('trip-date'), '3');
      await _pickFromMenu(tester, const Key('trip-time'), '2:30 PM');
      await _primary(tester);
      await tester.enterText(find.byKey(const Key('trip-airline')), 'AA');
      await tester.enterText(find.byKey(const Key('trip-flight')), 'AA 1482');
      await _primary(tester);

      final suv = find.byKey(const Key('vehicle-suv'));
      expect(
          find.descendant(
              of: suv,
              matching: find.textContaining('Included in your package')),
          findsOneWidget);
      expect(find.textContaining('\$85 USD'), findsNothing);

      await tester.tap(suv);
      await tester.pump();
      await _primary(tester);
      expect(find.text('Step 4 of 4'), findsOneWidget);
      expect(find.text('Included in your package ✓'), findsOneWidget);
      expect(find.text('\$85 USD'), findsNothing);
    });

    testWidgets('1.1 opens with the transfer photo, only on the first page',
        (tester) async {
      await openTrip(tester);
      expect(find.byKey(const Key('trip-hero')), findsOneWidget);
      expect(find.bySemanticsLabel('Photo trip1'), findsOneWidget);
      await _pickDay(tester, const Key('trip-date'), '3');
      await _pickFromMenu(tester, const Key('trip-time'), '2:30 PM');
      await _primary(tester);
      expect(find.text('Step 2 of 4'), findsOneWidget);
      expect(find.byKey(const Key('trip-hero')), findsNothing);
    });

    testWidgets('4 pages with inline validation, Review, Send', (tester) async {
      final (api, _) = await openTrip(tester);
      expect(find.text('Step 1 of 4'), findsOneWidget);
      await _primary(tester);
      expect(find.text('Required'), findsNWidgets(2));
      await _pickDay(tester, const Key('trip-date'), '3');
      await _pickFromMenu(tester, const Key('trip-time'), '2:30 PM');
      await _primary(tester);
      expect(find.text('Step 2 of 4'), findsOneWidget);
      expect(find.text('CUN'), findsOneWidget,
          reason: 'single Settings airport is preselected');
      await _primary(tester);
      expect(find.text('Required'), findsNWidgets(2));
      await tester.enterText(find.byKey(const Key('trip-airline')), 'AA');
      await tester.enterText(find.byKey(const Key('trip-flight')), 'AA 1482');
      await _primary(tester);
      expect(find.text('Step 3 of 4'), findsOneWidget);
      await _primary(tester);
      expect(find.text('Required'), findsOneWidget, reason: 'vehicle');
      await tester.tap(find.byKey(const Key('vehicle-suv')));
      await tester.pump();
      await _primary(tester);
      expect(find.text('Step 4 of 4'), findsOneWidget);
      expect(find.text('Nov 3 · 2:30 PM · CUN'), findsOneWidget);
      expect(find.text('\$85 USD'), findsOneWidget);
      await _primary(tester);
      expect(api.writes.single.$1, 'trip');
      final body = api.writes.single.$2! as Map;
      expect(body['flight'], {
        'airline': 'AA',
        'number': 'AA 1482',
        'scheduledAt': '2026-11-03T14:30'
      });
      expect(body['itemId'], 'suv');
      expect(find.text('Trip sent'), findsOneWidget);
    });

    testWidgets('child seats: yes/no under the party, then how many',
        (tester) async {
      final (api, _) = await openTrip(tester);
      await _pickDay(tester, const Key('trip-date'), '3');
      await _pickFromMenu(tester, const Key('trip-time'), '2:30 PM');
      await _primary(tester);
      await tester.enterText(find.byKey(const Key('trip-airline')), 'AA');
      await tester.enterText(find.byKey(const Key('trip-flight')), 'AA 1');
      await _primary(tester);
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.byTooltip('+ Passengers'));
        await tester.pump();
      }
      expect(find.text('CHILD SEATS?'), findsOneWidget);
      expect(find.byKey(const Key('trip-child-seat-count')), findsNothing);
      await tester.ensureVisible(find.byKey(const Key('trip-child-seats')));
      await tester.tap(find.descendant(
          of: find.byKey(const Key('trip-child-seats')),
          matching: find.text('Yes')));
      await tester.pump();
      await tester
          .ensureVisible(find.byKey(const Key('trip-child-seat-count')));
      await tester.tap(find.byTooltip('+ Child seats'));
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('vehicle-suv')));
      await tester.tap(find.byKey(const Key('vehicle-suv')));
      await tester.pump();
      await _primary(tester);
      expect(find.textContaining('2 child seats'), findsOneWidget);
      await _primary(tester);
      final body = api.writes.single.$2! as Map;
      expect(body['passengers'], 4);
      expect(body['childSeats'], 2);
    });

    testWidgets('luggage: large and carry-ons apart; none fits → Resort Host',
        (tester) async {
      final (api, _) = await openTrip(tester);
      await _pickDay(tester, const Key('trip-date'), '3');
      await _pickFromMenu(tester, const Key('trip-time'), '2:30 PM');
      await _primary(tester);
      await tester.enterText(find.byKey(const Key('trip-airline')), 'AA');
      await tester.enterText(find.byKey(const Key('trip-flight')), 'AA 1');
      await _primary(tester);
      expect(find.text('LARGE SUITCASES'), findsOneWidget);
      expect(find.text('CARRY-ONS'), findsOneWidget);
      Future<void> tap(String tooltip, int times) async {
        for (var i = 0; i < times; i++) {
          await tester.ensureVisible(find.byTooltip(tooltip));
          await tester.tap(find.byTooltip(tooltip));
          await tester.pump();
        }
      }

      await tap('+ Large suitcases', 5);
      await tap('+ Carry-ons', 2);
      expect(find.byKey(const Key('vehicle-suv')), findsOneWidget,
          reason: '5 large + 2 carry-ons = 6 large: the SUV holds 6');
      await tap('+ Carry-ons', 1);
      expect(find.byKey(const Key('vehicle-suv')), findsNothing);
      expect(find.byKey(const Key('trip-bags-no-fit')), findsOneWidget);
      await tap('− Carry-ons', 1);
      await tester.ensureVisible(find.byKey(const Key('vehicle-suv')));
      await tester.tap(find.byKey(const Key('vehicle-suv')));
      await tester.pump();
      await _primary(tester);
      expect(find.textContaining('5 large · 2 carry-ons'), findsOneWidget);
      await _primary(tester);
      final body = api.writes.single.$2! as Map;
      expect(body['luggage'], 5);
      expect(body['carryOn'], 2);
    });

    testWidgets('passengers stop at the largest vehicle; Host for more',
        (tester) async {
      await openTrip(tester);
      await _pickDay(tester, const Key('trip-date'), '3');
      await _pickFromMenu(tester, const Key('trip-time'), '2:30 PM');
      await _primary(tester);
      await tester.enterText(find.byKey(const Key('trip-airline')), 'AA');
      await tester.enterText(find.byKey(const Key('trip-flight')), 'AA 1');
      await _primary(tester);
      for (var i = 0; i < 10; i++) {
        await tester.tap(find.byTooltip('+ Passengers'));
        await tester.pump();
      }
      expect(find.text('6'), findsOneWidget, reason: 'the SUV seats 6');
      final plus = tester.widget<IconButton>(find
          .ancestor(
              of: find.byTooltip('+ Passengers'),
              matching: find.byType(IconButton))
          .first);
      expect(plus.onPressed, isNull);
      expect(find.byKey(const Key('vehicle-suv')), findsOneWidget);
    });

    testWidgets('departure: domestic flight and an earlier villa pickup',
        (tester) async {
      final api = FakeGuestApi(stay: {
        ...stayJson(),
        'transferOptions': {
          'airports': [
            {'code': 'CUN', 'name': 'Cancún', 'departureBufferHours': 5}
          ],
          'domesticSavingHours': 1,
          'pickupWindow': {'start': '04:00', 'end': '22:00'},
        },
      }, catalog: fullCatalog());
      final c = await _controller(api);
      await _open(
          tester,
          TripWizard(
              controller: c,
              service: _svc(c, 'trip1'),
              title: '3.1 Departure transfer',
              presetType: TripType.departure));
      expect(find.text('FLIGHT TIME'), findsOneWidget);
      await _pickDay(tester, const Key('trip-date'), '8');
      await _pickFromMenu(tester, const Key('trip-time'), '2:00 PM');
      await _primary(tester);
      await tester.enterText(find.byKey(const Key('trip-airline')), 'AA');
      await tester.enterText(find.byKey(const Key('trip-flight')), 'AA 2');
      expect(find.text('9:00 AM'), findsOneWidget, reason: 'CUN: flight − 5 h');
      await tester.tap(find.text('Domestic'));
      await tester.pumpAndSettle();
      expect(find.text('10:00 AM'), findsOneWidget, reason: 'domestic: − 4 h');
      await _pickFromMenu(tester, const Key('trip-pickup'), '9:30 AM');
      await _primary(tester);
      await tester.tap(find.byKey(const Key('vehicle-suv')));
      await tester.pump();
      await _primary(tester);
      expect(find.text('Pickup at your villa · 9:30 AM'), findsOneWidget);
      await _primary(tester);
      final body = api.writes.single.$2! as Map;
      expect(body['pickupAt'], '2026-11-08T09:30');
      expect((body['flight'] as Map)['domestic'], isTrue);
    });

    testWidgets('flight & transfer offers every airport; Tulum books its own',
        (tester) async {
      final tulum = serviceJson(
        id: 'trip2',
        section: 'TRANSPORTATION',
        usageType: 'TRIP',
        kind: 'TRANSPORT',
        offeredWhen: 'BOTH',
        nameEn: 'Tulum transfer',
        airportCodes: const ['TQO'],
        items: [
          itemJson('van',
              nameEn: 'Van',
              price: 70,
              capacity: const {'passengers': 9, 'luggage': 9}),
        ],
      );
      final api = FakeGuestApi(stay: {
        ...stayJson(),
        'transferOptions': {
          'airports': [
            {'code': 'CUN', 'name': 'Cancún', 'departureBufferHours': 3},
            {'code': 'TQO', 'name': 'Tulum', 'departureBufferHours': 3},
          ],
          'pickupWindow': {'start': '04:00', 'end': '22:00'},
        },
      }, catalog: [
        ...fullCatalog(),
        tulum
      ]);
      final c = await _controller(api);
      await _open(
          tester,
          TripWizard(
              controller: c,
              service: _svc(c, 'trip1'),
              alternatives: [_svc(c, 'trip1'), _svc(c, 'trip2')],
              title: '3.1 Departure transfer',
              presetType: TripType.departure));
      await _pickDay(tester, const Key('trip-date'), '8');
      await _pickFromMenu(tester, const Key('trip-time'), '2:00 PM');
      await _primary(tester);
      await tester.tap(find.byKey(const Key('trip-airport')));
      await tester.pumpAndSettle();
      expect(find.text('Cancún (CUN)').last, findsOneWidget);
      await tester.tap(find.text('Tulum (TQO)').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('trip-airline')), 'AA');
      await tester.enterText(find.byKey(const Key('trip-flight')), 'AA 2');
      await _primary(tester);
      expect(find.byKey(const Key('vehicle-suv')), findsNothing);
      await tester.tap(find.byKey(const Key('vehicle-van')));
      await tester.pump();
      await _primary(tester);
      await _primary(tester);
      final body = api.writes.single.$2! as Map;
      expect(body['serviceId'], 'trip2');
      expect(body['airportCode'], 'TQO');
      expect(body['itemId'], 'van');
    });

    testWidgets('"I arrange my own" completes 1.1 on the stay, without a trip',
        (tester) async {
      final (api, c) = await openTrip(tester);
      await tester.tap(find.byKey(const Key('trip-own')));
      await tester.pumpAndSettle();
      expect(api.writes.single.$1, 'journey');
      expect(api.writes.single.$2, {
        'completedTaskIds': ['core:flight']
      });
      final task = c.journey!.taskById(1, 'core:flight')!;
      expect(task.state, TaskState.done);
      expect(task.ownArrangement, isTrue);
    });
  });

  testWidgets('3.2 Rate your stay sends 1-5 stars', (tester) async {
    final api = FakeGuestApi();
    final c = await _controller(api);
    await _open(tester, RatingForm(controller: c, title: '3.2 Rate your stay'));
    await tester.tap(find.byKey(const Key('star-4')));
    await tester.pump();
    await _primary(tester);
    expect(api.writes.single.$1, 'rating');
    expect(api.writes.single.$2, {'rating': 4, 'note': ''});
    expect(find.text('Thanks for rating'), findsOneWidget);
  });
}
