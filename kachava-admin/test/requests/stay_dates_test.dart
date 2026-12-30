import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_admin_dashboard/domain/admin_trip.dart';
import 'package:kachava_admin_dashboard/domain/inbox_item.dart';
import 'package:kachava_admin_dashboard/domain/service_request.dart';
import 'package:kachava_admin_dashboard/domain/stay_dates.dart';

void main() {
  const wire = {'checkIn': '2026-11-20', 'checkOut': '2026-11-25'};

  test('stay dates read from the wire; missing or partial: none', () {
    expect(
        StayDates.fromJson(wire), const StayDates('2026-11-20', '2026-11-25'));
    expect(StayDates.fromJson(null), isNull);
    expect(StayDates.fromJson({'checkIn': '2026-11-20'}), isNull);
  });

  test('requests and trips carry their stay dates into the inbox', () {
    final request = ServiceRequest.fromJson({
      'id': 'r1',
      'kind': 'BOOKING',
      'stayId': 's1',
      'serviceName': {'en': 'Yoga', 'es': 'Yoga'},
      'stayDates': wire,
    });
    final trip = AdminTrip.fromJson({
      'id': 't1',
      'stayId': 's1',
      'type': 'ARRIVAL',
      'status': 'REQUESTED',
      'stayDates': wire,
    });
    const dates = StayDates('2026-11-20', '2026-11-25');
    expect(RequestInboxItem(request).stayDates, dates);
    expect(TripInboxItem(trip).stayDates, dates);
    expect(
        RequestInboxItem(request.withStatus(RequestStatusValues.confirmed))
            .stayDates,
        dates);
  });
}
