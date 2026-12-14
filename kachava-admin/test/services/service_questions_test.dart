import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_admin_dashboard/core/admin_theme.dart';
import 'package:kachava_admin_dashboard/domain/admin_service.dart';
import 'package:kachava_admin_dashboard/presentation/services/service_editor.dart';

import '../support/fake_service_catalog.dart';
import '../support/fake_uploads.dart';

void main() {
  group('ServiceQuestionRules.wire', () {
    test('keeps the question and option help texts', () {
      final wire = ServiceQuestionRules.wire({
        ...ServiceQuestionRules.blank(),
        'id': 'substitution',
        'type': 'CHOICE',
        'help': {'en': 'Pick one', 'es': 'Elige una'},
        'options': [
          {
            'id': 'exact',
            'label': {'en': 'Exact', 'es': 'Exacto'},
            'help': {'en': 'Omit it', 'es': 'Omitir'}
          }
        ],
      });
      expect(wire['help'], {'en': 'Pick one', 'es': 'Elige una'});
      expect((wire['options'] as List).single['help'],
          {'en': 'Omit it', 'es': 'Omitir'});
    });

    test('choice keeps trimmed options; blank condition becomes null', () {
      expect(
          ServiceQuestionRules.wire({
            'id': ' hand ',
            'label': {'en': 'Hand ', 'es': 'Mano'},
            'type': 'CHOICE',
            'options': [
              {
                'id': 'left',
                'label': {'en': 'Left', 'es': 'Zurdo'},
                'minVillaBedrooms': '3'
              },
            ],
            'perGuest': true,
            'required': true,
            'showIf': {'questionId': '', 'equals': 'x'},
          }),
          {
            'id': 'hand',
            'label': {'en': 'Hand', 'es': 'Mano'},
            'type': 'CHOICE',
            'options': [
              {
                'id': 'left',
                'label': {'en': 'Left', 'es': 'Zurdo'},
                'minVillaBedrooms': 3,
                'help': null,
              },
            ],
            'perGuest': true,
            'help': null,
            'required': true,
            'showIf': null,
          });
    });

    test('yes/no drops options and keeps its condition', () {
      final wire = ServiceQuestionRules.wire({
        ...ServiceQuestionRules.blank(),
        'id': 'junior',
        'options': [
          {'id': 'x'}
        ],
        'showIf': {'questionId': 'club_rental', 'equals': 'true'},
      });
      expect(wire['options'], isEmpty);
      expect(wire['showIf'], {'questionId': 'club_rental', 'equals': 'true'});
    });
  });

  test('items carry their bookable time window', () {
    final item = ServiceItem.parse({
      'name': {'en': '18 holes · Afternoon'},
      'timeWindow': {'start': '14:00', 'end': '16:00'},
    });
    expect(
        item.toWriteJson()['timeWindow'], {'start': '14:00', 'end': '16:00'});
    expect(ServiceItem.parse({}).toWriteJson()['timeWindow'], isNull);
  });

  testWidgets('the editor adds a question and saves it with the service',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = FakeServiceCatalogRepository();
    final golf = testService(4, kind: ServiceKind.experience);
    repo.seed([golf]);
    await tester.pumpWidget(MaterialApp(
      theme: KachavaAdminTheme.build(),
      home: Scaffold(
        body: SizedBox(
          width: 700,
          child: ServiceEditor(
            deps: fakeCatalogDeps(repo,
                picker: FakeImageFilePicker(pickedImage())),
            service: golf,
            isEs: false,
            onClose: () {},
            onSaved: () {},
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    Future<void> tapKey(String key) async {
      await tester.ensureVisible(find.byKey(Key(key)).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key(key)).first);
      await tester.pumpAndSettle();
    }

    await tapKey('svc-questions');
    await tapKey('svc-question-add');
    await tester.enterText(
        find.byKey(const Key('svc-label.en')), 'Club rental');
    await tester.enterText(
        find.byKey(const Key('svc-label.es')), 'Renta de palos');
    await tester.enterText(find.byKey(const Key('svc-id')), 'club_rental');
    await tapKey('svc-perGuest');
    await tester.tap(find.byKey(const Key('form-save')).first);
    await tester.pumpAndSettle();

    expect(repo.patches.single['questions'], [
      {
        'id': 'club_rental',
        'label': {'en': 'Club rental', 'es': 'Renta de palos'},
        'type': 'YES_NO',
        'options': const [],
        'perGuest': true,
        'help': null,
        'required': true,
        'showIf': null,
      }
    ]);
  });
}
