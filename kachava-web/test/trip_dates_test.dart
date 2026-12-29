import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_guest_portal/domain/catalog.dart';
import 'package:kachava_guest_portal/domain/forms.dart';
import 'package:kachava_guest_portal/domain/trip.dart';

import 'support/fixtures.dart';

final _today = DateTime.utc(2026, 12, 28);
final _in = DateTime.utc(2026, 12, 30);
final _out = DateTime.utc(2027, 1, 3);

void main() {
  group('tripDayRange: trips follow the stay dates', () {
    test('an arrival lands on the check-in day', () {
      final r =
          tripDayRange(TripType.arrival, _today, checkIn: _in, checkOut: _out);
      expect([r.first, r.last], [_in, _in]);
    });

    test('a departure leaves on the check-out day', () {
      final r = tripDayRange(TripType.departure, _today,
          checkIn: _in, checkOut: _out);
      expect([r.first, r.last], [_out, _out]);
    });

    test('a local trip is any day of the stay from today', () {
      final r = tripDayRange(TripType.local, DateTime.utc(2026, 12, 31),
          checkIn: _in, checkOut: _out);
      expect([r.first, r.last], [DateTime.utc(2026, 12, 31), _out]);
    });

    test('without stay dates: from today for a year', () {
      final r = tripDayRange(TripType.arrival, _today);
      expect([r.first, r.last], [_today, DateTime.utc(2027, 12, 28)]);
    });
  });

  group('tripTypesFor: no local trip inside airport transfers', () {
    test('an airport service offers arrival and departure only', () {
      final s = CatalogService.fromJson(serviceJson(
          id: 't',
          section: 'TRANSPORTATION',
          usageType: 'TRIP',
          airportCodes: const ['CUN']));
      expect(tripTypesFor(s), [TripType.arrival, TripType.departure]);
    });

    test('a local service offers local trips only', () {
      final s = CatalogService.fromJson(
          serviceJson(id: 'l', section: 'TRANSPORTATION', usageType: 'TRIP'));
      expect(tripTypesFor(s), [TripType.local]);
    });
  });
}
