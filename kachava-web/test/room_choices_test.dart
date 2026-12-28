import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_guest_portal/domain/catalog.dart';
import 'package:kachava_guest_portal/domain/json_read.dart';
import 'package:kachava_guest_portal/domain/room_choices.dart';
import 'package:kachava_guest_portal/domain/stay.dart';

import 'support/fixtures.dart';

Json _question(String type, {String? showIf}) => {
      'id': 'bedroom',
      'type': type,
      'required': true,
      'label': {'en': 'Bedroom', 'es': 'Recámara'},
      'options': [
        {
          'id': 'room-1',
          'label': {'en': 'Room 1', 'es': 'Recámara 1'}
        },
        {
          'id': 'room-2',
          'label': {'en': 'Room 2', 'es': 'Recámara 2'}
        },
      ],
      if (showIf != null) 'showIf': {'questionId': showIf, 'equals': 'true'},
    };

CatalogService _service(List<Json> questions,
        {String usageType = 'PREFERENCE'}) =>
    CatalogService.fromJson({
      ...serviceJson(
        id: 'pillow',
        section: 'IN_VILLA',
        usageType: usageType,
        items: [itemJson('soft'), itemJson('contour')],
      ),
      'questions': questions,
    });

GuestBooking _saved(String id, String itemId, String? room) =>
    GuestBooking.fromJson({
      ...bookingJson(id, 'pillow', usageType: 'PREFERENCE', itemId: itemId),
      'answers': {if (room != null) 'bedroom': room},
    });

void main() {
  group('roomQuestion', () {
    test('a choice with one single-choice question is chosen per answer', () {
      expect(roomQuestion(_service([_question('CHOICE')]))?.id, 'bedroom');
    });

    test('other setups keep the plain choice cards', () {
      expect(roomQuestion(_service([])), isNull);
      expect(roomQuestion(_service([_question('MULTI_CHOICE')])), isNull);
      expect(
          roomQuestion(_service([_question('CHOICE', showIf: 'x')])), isNull);
      expect(
          roomQuestion(_service([_question('CHOICE')], usageType: 'BOOKING')),
          isNull);
    });
  });

  test('a booking carries the guest answers sent by the server', () {
    expect(_saved('b1', 'soft', 'room-2').answers, {'bedroom': 'room-2'});
  });

  test('saved bookings read back as bedroom → pillows', () {
    final q = roomQuestion(_service([_question('CHOICE')]))!;
    final rooms = roomChoicesOf([
      _saved('b1', 'soft', 'room-1'),
      _saved('b2', 'contour', 'room-1'),
      _saved('b3', 'soft', 'room-2'),
      _saved('b4', 'contour', null),
    ], q);
    expect(rooms, {
      'room-1': {'soft', 'contour'},
      'room-2': {'soft'},
    });
  });

  test('changes book the new pairs and withdraw the dropped ones', () {
    final q = roomQuestion(_service([_question('CHOICE')]))!;
    final saved = [
      _saved('b1', 'soft', 'room-1'),
      _saved('b2', 'contour', 'room-2'),
      _saved('b3', 'contour', null),
    ];
    final changes = roomChanges(
        saved,
        {
          'room-1': {'soft', 'contour'},
          'room-2': <String>{},
        },
        q);
    expect(changes.add, [('contour', 'room-1')]);
    expect(changes.withdraw.map((b) => b.id), ['b2', 'b3'],
        reason: 'dropped, and the old choice without a bedroom');
  });

  test('the bedroom label of a booking', () {
    final s = _service([_question('CHOICE')]);
    expect(roomLabelOf(_saved('b1', 'soft', 'room-2'), s)?.en, 'Room 2');
    expect(roomLabelOf(_saved('b1', 'soft', null), s), isNull);
    expect(roomLabelOf(_saved('b1', 'soft', 'room-2'), _service([])), isNull);
  });
}
