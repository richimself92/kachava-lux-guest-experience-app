import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_guest_portal/domain/catalog.dart';
import 'package:kachava_guest_portal/domain/forms.dart';

import 'support/fixtures.dart';

final _window = StayHours(
  checkIn: DateTime.utc(2026, 12, 30),
  checkOut: DateTime.utc(2027, 1, 3),
  checkInTime: '15:00',
  checkOutTime: '11:00',
);
const _breakfast = [
  TimeSlot('08:00', '09:00'),
  TimeSlot('09:00', '10:00'),
  TimeSlot('10:00', '11:00'),
];
String _starts(List<TimeSlot> slots) => slots.map((s) => s.start).join(',');

void main() {
  group('StayHours: no slot before check-in or from check-out', () {
    test('the arrival day keeps no morning slot', () {
      expect(_window.slots(_breakfast, DateTime.utc(2026, 12, 30)), isEmpty);
    });

    test('the days in between keep every slot', () {
      expect(_starts(_window.slots(_breakfast, DateTime.utc(2026, 12, 31))),
          '08:00,09:00,10:00');
    });

    test('the departure morning keeps the slots before check-out', () {
      expect(_starts(_window.slots(_breakfast, DateTime.utc(2027, 1, 3))),
          '08:00,09:00,10:00');
      expect(
          _starts(_window.slots(
              const [TimeSlot('10:00', '11:00'), TimeSlot('11:00', '12:00')],
              DateTime.utc(2027, 1, 3))),
          '10:00');
    });

    test('without resort hours every slot stays', () {
      final open = StayHours(checkIn: DateTime.utc(2026, 12, 30));
      expect(open.slots(_breakfast, DateTime.utc(2026, 12, 30)), hasLength(3));
    });
  });

  test('a day with no slot left is not offered', () {
    final s = CatalogService.fromJson(
        serviceJson(id: 'b', section: 'DINING', guestForm: const {
      'date': true,
      'time': true
    }, availability: const {
      'timeSlots': [
        {'start': '08:00', 'end': '09:00'},
        {'start': '09:00', 'end': '10:00'},
      ],
    }));
    final stay = DayRange(DateTime.utc(2026, 12, 30), DateTime.utc(2027, 1, 3));
    final days =
        stayDayChoices(s, stay, DateTime.utc(2026, 12, 28, 10), hours: _window);
    expect(days.first.bookable, isFalse, reason: 'arrival day: no breakfast');
    expect(days[1].bookable, isTrue);
  });
}
