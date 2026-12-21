import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_guest_portal/core/i18n/l10n.dart';
import 'package:kachava_guest_portal/domain/catalog.dart';
import 'package:kachava_guest_portal/domain/service_questions.dart';
import 'package:kachava_guest_portal/presentation/forms/preference_picker.dart';

import 'support/fixtures.dart';

const _l10n = L10n(Lang.en);

Map<String, dynamic> _room(String id, String label, [int? min]) => {
      'id': id,
      'label': {'en': label, 'es': label},
      if (min != null) 'minVillaBedrooms': min,
    };

final _pillows = CatalogService.fromJson({
  ...serviceJson(
    id: 'pillow',
    section: 'IN_VILLA',
    usageType: 'PREFERENCE',
    preference: const {'selection': 'SINGLE'},
    items: [
      itemJson('soft', nameEn: 'Soft'),
      itemJson('contour', nameEn: 'Contour'),
    ],
  ),
  'questions': [
    {
      'id': 'bedroom',
      'type': 'CHOICE',
      'required': true,
      'label': {'en': 'Select the bedroom', 'es': 'Selecciona la habitación'},
      'options': [
        _room('room-1', 'Room 1'),
        _room('room-2', 'Room 2', 2),
        _room('room-3', 'Room 3', 3),
      ],
    },
  ],
});

Future<void> _pump(WidgetTester tester,
    {required Set<String> selected,
    Answers answers = const {},
    ValueChanged<Answers>? onAnswers}) {
  return tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: PreferencePicker(
          l10n: _l10n,
          service: _pillows,
          selected: selected,
          onChanged: (_) {},
          answers: answers,
          onAnswers: onAnswers ?? (_) {},
          bedrooms: 2,
        ),
      ),
    ),
  ));
}

void main() {
  testWidgets('the chosen pillow asks its bedroom inside its card',
      (tester) async {
    Answers? sent;
    await _pump(tester, selected: {'contour'}, onAnswers: (a) => sent = a);

    final card = find.byKey(const Key('choice-contour'));
    expect(find.descendant(of: card, matching: find.text('Select the bedroom')),
        findsOneWidget);
    expect(find.descendant(of: card, matching: find.text('Room 1')),
        findsOneWidget);
    expect(find.text('Room 3'), findsNothing,
        reason: 'a 2-bedroom villa has no third room');
    expect(
        find.descendant(
            of: find.byKey(const Key('choice-soft')),
            matching: find.text('Room 1')),
        findsNothing);

    await tester.tap(find.byKey(const Key('choice-contour-bedroom-room-2')));
    expect(sent, {'bedroom': 'room-2'});
  });

  testWidgets('nothing chosen asks no bedroom yet', (tester) async {
    await _pump(tester, selected: const {});
    expect(find.text('Select the bedroom'), findsNothing);
  });
}
