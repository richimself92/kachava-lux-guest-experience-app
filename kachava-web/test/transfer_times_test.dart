import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_guest_portal/domain/forms.dart';
import 'package:kachava_guest_portal/domain/transfer_times.dart';
import 'package:kachava_guest_portal/domain/trip.dart';

import 'support/fixtures.dart';

const _options = TransferOptions(
  bufferHours: {'CUN': 5, 'TQO': 4},
  domesticSavingHours: 1,
  windowStart: '04:00',
  windowEnd: '22:00',
);

final _transfer = service(
  id: 'trip1',
  section: 'TRANSPORTATION',
  usageType: 'TRIP',
  airportCodes: const ['CUN', 'TQO'],
  items: [
    itemJson('suv',
        nameEn: 'SUV', capacity: const {'passengers': 6, 'luggage': 6}),
    itemJson('hiace',
        nameEn: 'Toyota Hiace',
        capacity: const {'passengers': 10, 'luggage': 10}),
  ],
);

void main() {
  group('TransferOptions.fromJson', () {
    test('reads active airports, the domestic saving and the window', () {
      final o = TransferOptions.fromJson({
        'airports': [
          {'code': 'CUN', 'name': 'Cancún', 'departureBufferHours': 5},
          {'code': 'TQO', 'name': 'Tulum', 'departureBufferHours': 4.5},
        ],
        'domesticSavingHours': 1,
        'pickupWindow': {'start': '04:00', 'end': '22:00'},
      });
      expect(o.bufferHours, {'CUN': 5, 'TQO': 4.5});
      expect(o.domesticSavingHours, 1);
      expect([o.windowStart, o.windowEnd], ['04:00', '22:00']);
    });

    test('missing options mean the resort sets every pickup', () {
      final o = TransferOptions.fromJson(null);
      expect(o.bufferHours, isEmpty);
      expect(pickupTimes(o), isEmpty);
    });
  });

  group('time lists', () {
    test('flight times every 15 minutes, all day', () {
      final times = flightTimes();
      expect(times.first, '00:00');
      expect(times[1], '00:15');
      expect(times.last, '23:45');
      expect(times, hasLength(96));
    });

    test('pickup times every 30 minutes inside the window', () {
      final times = pickupTimes(_options);
      expect(times.first, '04:00');
      expect(times[1], '04:30');
      expect(times.last, '22:00');
      expect(times, hasLength(37));
    });
  });

  group('departure pickup', () {
    TripDraft departure(String time, String airport, {bool domestic = false}) =>
        TripDraft(TripType.departure)
          ..day = DateTime.utc(2026, 12, 4)
          ..time = time
          ..airport = airport
          ..domestic = domestic;

    test('Cancún international: flight minus 5 hours', () {
      expect(suggestedDeparturePickup(departure('14:00', 'CUN'), _options),
          DateTime.utc(2026, 12, 4, 9));
    });

    test('Tulum domestic: flight minus 3 hours', () {
      expect(
          suggestedDeparturePickup(
              departure('14:00', 'TQO', domestic: true), _options),
          DateTime.utc(2026, 12, 4, 11));
    });

    test('rounds down to the 30-minute grid (earlier is safe)', () {
      expect(suggestedDeparturePickup(departure('14:45', 'CUN'), _options),
          DateTime.utc(2026, 12, 4, 9, 30));
    });

    test('unknown airport buffer: no suggestion', () {
      expect(suggestedDeparturePickup(departure('14:00', 'MEX'), _options),
          isNull);
    });

    test('choices: the suggested pickup and up to 3 hours earlier', () {
      final choices =
          departurePickupChoices(DateTime.utc(2026, 12, 4, 9), _options);
      expect(choices.first, DateTime.utc(2026, 12, 4, 9));
      expect(choices.last, DateTime.utc(2026, 12, 4, 6));
      expect(choices, hasLength(7));
    });

    test('choices stay inside the window (none before 4:00 AM)', () {
      final choices =
          departurePickupChoices(DateTime.utc(2026, 12, 4, 5), _options);
      expect(choices.last, DateTime.utc(2026, 12, 4, 4));
      expect(choices, hasLength(3));
      expect(departurePickupChoices(DateTime.utc(2026, 12, 4, 2), _options),
          isEmpty);
    });
  });

  group('vehicles by party size', () {
    test('the largest vehicle sets the passenger limit', () {
      expect(maxTripPassengers(_transfer), 10);
    });

    test('more than 6 passengers hides the SUV', () {
      expect(vehiclesFor(_transfer, 6).map((v) => v.id), ['suv', 'hiace']);
      expect(vehiclesFor(_transfer, 7).map((v) => v.id), ['hiace']);
    });

    test('more than 6 bags hides the SUV', () {
      expect(vehiclesFor(_transfer, 2, bags: 6).map((v) => v.id),
          ['suv', 'hiace']);
      expect(vehiclesFor(_transfer, 2, bags: 7).map((v) => v.id), ['hiace']);
    });

    test('two carry-ons take the room of one large suitcase', () {
      final suburban = service(
        id: 'trip2',
        section: 'TRANSPORTATION',
        usageType: 'TRIP',
        items: [
          itemJson('suburban',
              capacity: const {'passengers': 6, 'luggage': 4, 'carryOn': 4}),
        ],
      );
      List<String> fit(int large, int carryOn) =>
          vehiclesFor(suburban, 6, bags: large, carryOn: carryOn)
              .map((v) => v.id)
              .toList();
      expect(fit(4, 4), ['suburban']);
      expect(fit(6, 0), ['suburban']);
      expect(fit(0, 12), ['suburban']);
      expect(fit(4, 5), isEmpty);
      expect(fit(7, 0), isEmpty);
      expect(suburban.items.single.capacity!.carryOn, 4);
    });

    test('without vehicle capacities there is no limit', () {
      final open = service(
          id: 't', section: 'TRANSPORTATION', usageType: 'TRIP', items: []);
      expect(maxTripPassengers(open), isNull);
    });
  });

  group('payload', () {
    test('a domestic departure with a chosen pickup sends both', () {
      final d = TripDraft(TripType.departure)
        ..day = DateTime.utc(2026, 12, 4)
        ..time = '14:00'
        ..airport = 'CUN'
        ..airline = 'AA'
        ..flightNumber = 'AA 1'
        ..domestic = true
        ..pickupAt = DateTime.utc(2026, 12, 4, 9, 30)
        ..vehicleId = 'suv';
      final body = tripPayload(d, _transfer);
      expect((body['flight'] as Map)['domestic'], isTrue);
      expect(body['pickupAt'], '2026-12-04T09:30');
    });

    test('an arrival never sends a pickup', () {
      final d = TripDraft(TripType.arrival)
        ..day = DateTime.utc(2026, 12, 4)
        ..time = '14:00'
        ..airport = 'CUN'
        ..pickupAt = DateTime.utc(2026, 12, 4, 9, 30);
      expect(tripPayload(d, _transfer).containsKey('pickupAt'), isFalse);
    });

    test('the domestic flag and pickup survive Save & exit', () {
      final d = TripDraft(TripType.departure)
        ..domestic = true
        ..pickupAt = DateTime.utc(2026, 12, 4, 9, 30);
      final back = TripDraft.fromJson(TripType.departure, d.toJson());
      expect(back.domestic, isTrue);
      expect(back.pickupAt, DateTime.utc(2026, 12, 4, 9, 30));
    });
  });
}
