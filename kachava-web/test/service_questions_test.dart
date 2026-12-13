import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_guest_portal/domain/catalog.dart';
import 'package:kachava_guest_portal/domain/forms.dart';
import 'package:kachava_guest_portal/domain/service_questions.dart';

import 'support/fixtures.dart';

final _questions = [
  for (final q in [
    {'id': 'holes_note', 'type': 'TEXT', 'perGuest': false, 'required': false},
    {'id': 'club_rental', 'type': 'YES_NO', 'perGuest': true, 'required': true},
    {
      'id': 'hand',
      'type': 'CHOICE',
      'perGuest': true,
      'required': true,
      'options': [
        {
          'id': 'right',
          'label': {'en': 'Right', 'es': 'Diestro'}
        },
        {
          'id': 'left',
          'label': {'en': 'Left', 'es': 'Zurdo'}
        },
      ],
      'showIf': {'questionId': 'club_rental', 'equals': 'true'},
    },
  ])
    ServiceQuestion.fromJson({
      'label': {'en': q['id'], 'es': q['id']},
      'options': const [],
      'showIf': null,
      ...q,
    }),
];

void main() {
  test('parses questions and splits them by scope', () {
    expect(_questions.map((q) => q.type), [
      QuestionType.text,
      QuestionType.yesNo,
      QuestionType.choice,
    ]);
    expect(bookingQuestions(_questions).map((q) => q.id), ['holes_note']);
    expect(
        guestQuestions(_questions).map((q) => q.id), ['club_rental', 'hand']);
  });

  test('a follow-up shows only when its condition holds', () {
    final guestQs = guestQuestions(_questions);
    expect(visibleQuestions(guestQs, {}).map((q) => q.id), ['club_rental']);
    expect(visibleQuestions(guestQs, {'club_rental': true}).map((q) => q.id),
        ['club_rental', 'hand']);
  });

  test('missing required answers, only for visible questions', () {
    final guestQs = guestQuestions(_questions);
    expect(missingAnswers(guestQs, {}), {'club_rental'});
    expect(missingAnswers(guestQs, {'club_rental': true}), {'hand'});
    expect(missingAnswers(guestQs, {'club_rental': false}), isEmpty);
  });

  test('hidden answers are dropped before sending', () {
    final guestQs = guestQuestions(_questions);
    expect(cleanAnswers(guestQs, {'club_rental': false, 'hand': 'left'}),
        {'club_rental': false});
  });

  test('bedroom options depend on the villa size', () {
    final q = ServiceQuestion.fromJson({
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
    });
    expect(optionsFor(q, 2).map((o) => o.id), ['master_king', 'queen_suite_1']);
    expect(optionsFor(q, 3), hasLength(3));
    expect(optionsFor(q, null), hasLength(3), reason: 'unknown size: all');
  });

  test('an option window limits the time slots', () {
    final golf = CatalogService.fromJson(serviceJson(
      id: 'golf',
      section: 'EXPERIENCES',
      kind: 'EXPERIENCE',
    )
      ..['availability'] = {
        'timeSlots': [
          {'start': '14:00', 'end': '14:20'},
          {'start': '16:00', 'end': '16:20'},
          {'start': '16:20', 'end': '16:40'},
        ]
      }
      ..['items'] = [
        {
          ...itemJson('pm18', nameEn: '18 holes · Afternoon', price: 209),
          'timeWindow': {'start': '14:00', 'end': '16:00'},
        },
        itemJson('nine', nameEn: '9 holes', price: 166),
      ]);
    expect(slotsFor(golf, 'pm18').map((s) => s.start), ['14:00', '16:00']);
    expect(slotsFor(golf, 'nine'), hasLength(3));
    expect(slotsFor(golf, null), hasLength(3));
  });

  test('payload sends clean booking and per-guest answers', () {
    final golf = CatalogService.fromJson(
        serviceJson(id: 'golf', section: 'EXPERIENCES', kind: 'EXPERIENCE')
          ..['questions'] = [
            {
              'id': 'note',
              'label': {'en': 'n'},
              'type': 'TEXT',
              'perGuest': false
            },
            {
              'id': 'club_rental',
              'label': {'en': 'r'},
              'type': 'YES_NO',
              'perGuest': true,
              'required': true
            },
            {
              'id': 'hand',
              'label': {'en': 'h'},
              'type': 'CHOICE',
              'perGuest': true,
              'required': true,
              'options': [
                {
                  'id': 'left',
                  'label': {'en': 'L'}
                }
              ],
              'showIf': {'questionId': 'club_rental', 'equals': 'true'},
            },
          ]);
    final d = BookingDraft()
      ..day = DateTime.utc(2026, 12, 2)
      ..time = '14:00'
      ..guests = 2
      ..answers = {'note': ''}
      ..guestAnswers = [
        {'club_rental': false, 'hand': 'left'},
        {'club_rental': true, 'hand': 'left'},
      ];
    final metadata = bookingPayload(d, golf)['metadata'] as Map;
    expect(metadata['answers'], isEmpty);
    expect(metadata['guestAnswers'], [
      {'club_rental': false},
      {'club_rental': true, 'hand': 'left'},
    ]);
  });
}
