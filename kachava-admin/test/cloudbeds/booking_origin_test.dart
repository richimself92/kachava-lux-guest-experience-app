import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kachava_admin_dashboard/core/booking_origin_strings.dart';
import 'package:kachava_admin_dashboard/data/http_stay_repositories.dart';
import 'package:kachava_admin_dashboard/domain/list_query.dart';
import 'package:kachava_admin_dashboard/domain/pms.dart';
import 'package:kachava_admin_dashboard/domain/reservation.dart';

import '../operations/recorded_operations_contract.dart';
import '../support/signed_in_api_client.dart';
import 'pms_fixtures.dart';

Map<String, dynamic> _origin(String channel, String label) =>
    {'channel': channel, 'label': label};

void main() {
  group('BookingOrigin.tryParse', () {
    const cases = {
      'OTA': BookingChannel.ota,
      'WEBSITE': BookingChannel.website,
      'VPO': BookingChannel.vpo,
      'AGENCY': BookingChannel.agency,
      'DIRECT': BookingChannel.direct,
      'MANUAL': BookingChannel.manual,
    };
    for (final e in cases.entries) {
      test('${e.key} maps to ${e.value}', () {
        final origin = BookingOrigin.tryParse(_origin(e.key, 'L'))!;
        expect(origin.channel, e.value);
        expect(origin.label, 'L');
        expect(origin.channel.wire, e.key);
      });
    }

    test('null, non-map, unknown or missing channel are null', () {
      expect(BookingOrigin.tryParse(null), isNull);
      expect(BookingOrigin.tryParse('OTA'), isNull);
      expect(BookingOrigin.tryParse(_origin('FAX', 'x')), isNull);
      expect(BookingOrigin.tryParse({'label': 'Expedia'}), isNull);
      expect(BookingOrigin.tryParse({'channel': 7, 'label': 'x'}), isNull);
    });

    test('missing label parses as empty text', () {
      expect(BookingOrigin.tryParse({'channel': 'OTA'})!.label, '');
    });
  });

  group('rows and detail carry the top-level origin', () {
    test('ReservationRow reads origin; ignores pms.origin', () {
      final row = ReservationRow.fromJson({
        ...recordedReservationRow,
        'origin': _origin('OTA', 'Expedia'),
        'pms': {
          'reservationId': 'CB-1',
          'origin': _origin('DIRECT', 'Phone'),
        },
      });
      expect(row.origin!.channel, BookingChannel.ota);
      expect(row.origin!.label, 'Expedia');
    });

    test('origin null or unknown keeps the row', () {
      final none =
          ReservationRow.fromJson({...recordedReservationRow, 'origin': null});
      final odd = ReservationRow.fromJson(
          {...recordedReservationRow, 'origin': _origin('FAX', 'x')});
      expect(none.origin, isNull);
      expect(odd.origin, isNull);
      expect(odd.guestName, 'Ana Ruiz');
    });

    test('StayDetail exposes the row origin (manual stay)', () {
      final detail = StayDetail.fromJson(
          {...recordedStayDetail, 'origin': _origin('MANUAL', 'Kachava')});
      expect(detail.row.origin!.channel, BookingChannel.manual);
    });

    test('PmsReservation reads sourceId and origin', () {
      final r = PmsReservation.fromJson({
        ...recordedPmsReservation,
        'sourceId': 'ss-12',
        'origin': _origin('OTA', 'Booking.com'),
      });
      expect(r.sourceId, 'ss-12');
      expect(r.origin!.label, 'Booking.com');
      final legacy = PmsReservation.fromJson(recordedPmsReservation);
      expect(legacy.sourceId, isNull);
      expect(legacy.origin, isNull);
      expect(legacy.sourceName, 'Booking.com');
    });
  });

  group('BookingOriginStrings', () {
    const en = BookingOriginStrings(false);
    const es = BookingOriginStrings(true);
    BookingOrigin o(BookingChannel c, String label) => BookingOrigin(c, label);

    test('list text per channel', () {
      expect(en.short(o(BookingChannel.ota, 'Expedia')), 'Expedia · OTA');
      expect(en.short(o(BookingChannel.website, 'kachavalux.com')),
          'kachavalux.com');
      expect(en.short(o(BookingChannel.vpo, 'Landing VPO')), 'Landing VPO');
      expect(en.short(o(BookingChannel.direct, 'Walk-In')), 'Walk-In · Direct');
      expect(
          es.short(o(BookingChannel.direct, 'Walk-In')), 'Walk-In · Directo');
      expect(en.short(o(BookingChannel.manual, 'Kachava')), 'Kachava (manual)');
      expect(en.short(o(BookingChannel.agency, 'SAIL')), 'SAIL · Agency');
      expect(es.short(o(BookingChannel.agency, 'SAIL')), 'SAIL · Agencia');
      expect(en.short(null), '—');
    });

    test('detail text per channel', () {
      expect(en.detail(o(BookingChannel.ota, 'Expedia')), 'Expedia (OTA)');
      expect(es.detail(o(BookingChannel.direct, 'Phone')), 'Phone (Directo)');
      expect(
          en.detail(o(BookingChannel.manual, 'Kachava')), 'Kachava (manual)');
      expect(en.detail(o(BookingChannel.vpo, 'Landing VPO')), 'Landing VPO');
      expect(en.detail(null), '—');
    });

    test('empty labels fall back to the channel name', () {
      expect(en.short(o(BookingChannel.website, '')), 'kachavalux.com');
      expect(en.short(o(BookingChannel.manual, '')), 'Kachava (manual)');
      expect(en.short(o(BookingChannel.ota, '')), 'OTA');
      expect(es.short(o(BookingChannel.agency, '')), 'Agencia');
    });

    test('source falls back to sourceName, then a dash', () {
      expect(en.source(o(BookingChannel.ota, 'Expedia'), 'Expedia.com'),
          'Expedia · OTA');
      expect(en.source(null, 'Booking.com'), 'Booking.com');
      expect(en.source(null, null), '—');
    });
  });

  test('GET /stays sends origin= with the other filters', () async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      return http.Response(
          jsonEncode(paged([
            {...recordedReservationRow, 'origin': _origin('VPO', 'Landing VPO')}
          ])),
          200,
          headers: {'content-type': 'application/json'});
    });
    final repo = HttpReservationRepository(signedInApiClient(client));
    final page = await repo.list(const ListQuery(sort: ListSort('checkIn'))
        .withFilter('status', 'PRE_ARRIVAL')
        .withFilter('origin', 'VPO'));
    final params = requests.single.url.queryParameters;
    expect(params['origin'], 'VPO');
    expect(params['status'], 'PRE_ARRIVAL');
    expect(page.items.single.origin!.channel, BookingChannel.vpo);
  });
}
