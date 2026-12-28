import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_admin_dashboard/domain/admin_trip.dart';
import 'package:kachava_admin_dashboard/domain/service_item.dart';

void main() {
  test('a vehicle keeps its carry-on room apart from large suitcases', () {
    final c = VehicleCapacity.fromJson(
        {'passengers': 6, 'luggage': 4, 'carryOn': 4})!;
    expect([c.passengers, c.luggage, c.carryOn], [6, 4, 4]);
    expect(c.toJson(), {'passengers': 6, 'luggage': 4, 'carryOn': 4});
  });

  test('an older vehicle without carry-on room reads 0', () {
    final c = VehicleCapacity.fromJson({'passengers': 6, 'luggage': 6})!;
    expect(c.carryOn, 0);
  });

  test('a trip reads its carry-ons (older trips: none)', () {
    expect(AdminTrip.fromJson(_trip({'carryOn': 3})).carryOn, 3);
    expect(AdminTrip.fromJson(_trip({})).carryOn, 0);
  });
}

Map<String, dynamic> _trip(Map<String, dynamic> extra) => {
      'tripId': 't1',
      'id': 't1',
      'stayId': 's1',
      'type': 'ARRIVAL',
      'status': 'REQUESTED',
      'passengers': 2,
      'luggage': 2,
      ...extra,
    };
