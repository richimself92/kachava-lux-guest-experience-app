import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kachava_admin_dashboard/data/http_catalog_repositories.dart';
import 'package:kachava_admin_dashboard/data/http_pms_repository.dart';
import 'package:kachava_admin_dashboard/domain/admin_settings.dart';
import 'package:kachava_admin_dashboard/domain/list_query.dart';
import 'package:kachava_admin_dashboard/domain/pms.dart';
import 'package:kachava_admin_dashboard/domain/reservation.dart';

import '../operations/recorded_operations_contract.dart';
import '../support/signed_in_api_client.dart';
import 'pms_fixtures.dart';

class _Server {
  _Server(this.respond);

  final Object Function(http.Request request) respond;
  final List<http.Request> requests = [];

  late final MockClient client = MockClient((request) async {
    requests.add(request);
    final body = respond(request);
    if (body is http.Response) return body;
    return http.Response(jsonEncode(body), 200,
        headers: {'content-type': 'application/json'});
  });

  http.Request get last => requests.last;
  String get target =>
      '${last.method} ${last.url.path}'.replaceFirst('/api/v1/admin', '');
}

http.Response _error(int status, String message) => http.Response(
    jsonEncode({'statusCode': status, 'message': message}), status);

void main() {
  group('POST /admin/pms/sync', () {
    test('returns the summary and lastSyncAt', () async {
      final server = _Server((_) => wrapped(recordedSyncResult));
      final summary =
          await HttpPmsRepository(signedInApiClient(server.client)).sync();
      expect(server.target, 'POST /pms/sync');
      expect(summary.fetched, 6);
      expect(summary.newPending, 3);
      expect(summary.updated, 2);
      expect(summary.cancelled, 1);
      expect(summary.conflicts, 0);
      expect(summary.dismissed, 1);
      expect(summary.lastSyncAt, DateTime.utc(2026, 11, 25, 15, 0));
    });

    test('503 becomes PmsNotConfiguredException', () async {
      final server = _Server((_) => _error(503, 'Cloudbeds is not configured'));
      await expectLater(
          HttpPmsRepository(signedInApiClient(server.client)).sync(),
          throwsA(isA<PmsNotConfiguredException>()));
    });

    test('502 carries the server message', () async {
      final server = _Server((_) => _error(502, 'Cloudbeds: invalid key'));
      await expectLater(
          HttpPmsRepository(signedInApiClient(server.client)).sync(),
          throwsA(isA<PmsSyncFailedException>()
              .having((e) => e.message, 'message', 'Cloudbeds: invalid key')));
    });
  });

  group('GET /admin/pms/reservations', () {
    test('asks for PENDING with q, sort and page; parses rows', () async {
      final server = _Server((_) => paged([recordedPmsReservation], total: 7));
      final page = await HttpPmsRepository(signedInApiClient(server.client))
          .pending(const ListQuery(q: 'ana', sort: ListSort('checkIn')));
      expect(server.target, 'GET /pms/reservations');
      expect(server.last.url.queryParameters, {
        'inboxStatus': 'PENDING',
        'q': 'ana',
        'sort': 'checkIn:asc',
        'page': '1',
        'pageSize': '25',
      });
      expect(page.total, 7);
      final r = page.items.single;
      expect(r.reservationId, 'CB-1001');
      expect(r.guestName, 'Ana Ruiz');
      expect(r.email, 'ana@example.com');
      expect(r.phone, isNull);
      expect(r.adults, 2);
      expect(r.children, 1);
      expect(r.checkIn, '2026-12-01');
      expect(r.checkOut, '2026-12-05');
      expect(r.roomTypeName, 'Ocean Villa');
      expect(r.sourceName, 'Booking.com');
      expect(r.status, 'confirmed');
      expect(r.isPending, isTrue);
    });
  });

  group('POST /admin/pms/reservations/:id/assign', () {
    test('sends villaId and returns the created stay id', () async {
      final server = _Server((_) => wrapped({
            'stay': {'stayId': 'stay_9'},
            'magicLinkUrl': 'https://guest.test/?guestId=stay_9',
          }));
      final id = await HttpPmsRepository(signedInApiClient(server.client))
          .assign('CB 1001', 'villa_2');
      expect(server.target, 'POST /pms/reservations/CB%201001/assign');
      expect(jsonDecode(server.last.body), {'villaId': 'villa_2'});
      expect(id, 'stay_9');
    });

    test('409 with a message shows that message', () async {
      final server =
          _Server((_) => _error(409, 'Villa is booked on those nights'));
      await expectLater(
          HttpPmsRepository(signedInApiClient(server.client)).assign('a', 'v'),
          throwsA(isA<ReservationRejectedException>().having(
              (e) => e.reason, 'reason', 'Villa is booked on those nights')));
    });

    test('409 without a message is VillaUnavailableException', () async {
      final server = _Server((_) => http.Response('', 409));
      await expectLater(
          HttpPmsRepository(signedInApiClient(server.client)).assign('a', 'v'),
          throwsA(isA<VillaUnavailableException>()));
    });
  });

  group('settings.pms', () {
    test('parses every field; absent pms is null', () {
      final s = AdminSettings.fromJson({'pms': recordedPmsSettings});
      final pms = s.pms!;
      expect(pms.autoSync, isTrue);
      expect(pms.intervalMinutes, 180);
      expect(pms.lastSyncAt, DateTime.utc(2026, 11, 25, 15, 0));
      expect(pms.lastSyncStatus, 'ERROR');
      expect(pms.lastError, 'Cloudbeds HTTP 500');
      expect(pms.configured, isTrue);
      expect(pms.lastSyncSummary?.newPending, 3);
      expect(pms.vpoRule.ratePlanNames, ['VPO Owners']);
      expect(pms.vpoRule.promoCodes, ['VPO2026', 'OWNER']);
      expect(const AdminSettings().pms, isNull);
      expect(AdminSettings.fromJson(const {}).pms, isNull);
    });

    test('vpoRule defaults to empty lists when absent or malformed', () {
      for (final raw in [
        <String, dynamic>{},
        {'vpoRule': 'x'}
      ]) {
        final rule = PmsSettings.fromJson(raw).vpoRule;
        expect(rule.ratePlanNames, isEmpty);
        expect(rule.promoCodes, isEmpty);
      }
      expect(const PmsSettings().vpoRule.isEmpty, isTrue);
    });

    test('VpoRule.lines keeps one trimmed, non-blank entry per line', () {
      expect(VpoRule.lines(' VPO Owners \n\n  Friends rate\n'),
          ['VPO Owners', 'Friends rate']);
      expect(VpoRule.lines(''), isEmpty);
    });

    test('PATCH /settings sends vpoRule with both lists when given', () async {
      final server = _Server((_) => wrapped({'pms': recordedPmsSettings}));
      final saved =
          await HttpSettingsRepository(signedInApiClient(server.client))
              .updatePms(const PmsSettingsPatch(
                  autoSync: true,
                  intervalMinutes: 30,
                  vpoRule: VpoRule(
                      ratePlanNames: ['VPO Owners'], promoCodes: ['VPO2026'])));
      expect(jsonDecode(server.last.body), {
        'pms': {
          'autoSync': true,
          'intervalMinutes': 30,
          'vpoRule': {
            'ratePlanNames': ['VPO Owners'],
            'promoCodes': ['VPO2026'],
          },
        }
      });
      expect(saved.pms?.vpoRule.promoCodes, ['VPO2026', 'OWNER']);
    });

    test('the general save never sends pms', () {
      final s = AdminSettings.fromJson({'pms': recordedPmsSettings});
      expect(s.toJson().containsKey('pms'), isFalse);
    });

    test('PATCH /settings sends only {pms:{autoSync, intervalMinutes}}',
        () async {
      final server = _Server((_) => wrapped({'pms': recordedPmsSettings}));
      final saved =
          await HttpSettingsRepository(signedInApiClient(server.client))
              .updatePms(
                  const PmsSettingsPatch(autoSync: true, intervalMinutes: 30));
      expect(server.target, 'PATCH /settings');
      expect(jsonDecode(server.last.body), {
        'pms': {'autoSync': true, 'intervalMinutes': 30}
      });
      expect(saved.pms?.configured, isTrue);
    });
  });

  group('stay.pms and folio', () {
    test('StayDetail reads pms link and conflict', () {
      final detail = StayDetail.fromJson({
        'id': 'stay_1',
        'pms': {
          'provider': 'CLOUDBEDS',
          'reservationId': 'CB-1001',
          'syncedAt': '2026-11-25T15:00:00.000Z',
          'conflict': 'DATES_OVERLAP',
        },
      });
      expect(detail.pms?.reservationId, 'CB-1001');
      expect(detail.pms?.hasDatesConflict, isTrue);
      expect(detail.pms?.childrenToConfirm, 0);
      expect(detail.pms?.hasChildrenToConfirm, isFalse);
      expect(StayDetail.fromJson({'id': 's'}).pms, isNull);
    });

    test('StayPmsLink reads childrenToConfirm', () {
      final link = StayPmsLink.tryParse({
        'provider': 'CLOUDBEDS',
        'reservationId': 'CB-1',
        'childrenToConfirm': 2,
        'party': {'adults': 2, 'children': 2},
      });
      expect(link?.childrenToConfirm, 2);
      expect(link?.hasChildrenToConfirm, isTrue);
    });

    test('StayFolio reads pmsIntegrated (false by default)', () {
      expect(StayFolio.fromJson({'pmsIntegrated': true}).pmsIntegrated, isTrue);
      expect(StayFolio.fromJson(const {}).pmsIntegrated, isFalse);
    });
  });
}
