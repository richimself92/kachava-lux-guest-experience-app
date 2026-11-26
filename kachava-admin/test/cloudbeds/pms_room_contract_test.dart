import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kachava_admin_dashboard/data/http_catalog_repositories.dart';
import 'package:kachava_admin_dashboard/data/http_pms_repository.dart';
import 'package:kachava_admin_dashboard/domain/admin_catalog_repositories.dart';
import 'package:kachava_admin_dashboard/domain/admin_villa.dart';
import 'package:kachava_admin_dashboard/domain/pms.dart';

import '../operations/recorded_operations_contract.dart';
import '../support/signed_in_api_client.dart';
import 'pms_fixtures.dart';

MockClient _server(
        Object Function(http.Request) respond, List<http.Request> seen) =>
    MockClient((request) async {
      seen.add(request);
      final body = respond(request);
      if (body is http.Response) return body;
      return http.Response(jsonEncode(body), 200,
          headers: {'content-type': 'application/json'});
    });

http.Response _error(int status, String message) => http.Response(
    jsonEncode({'statusCode': status, 'message': message}), status);

void main() {
  group('PmsRoom', () {
    test('parses, labels "roomName · roomTypeName" and round-trips', () {
      final room = PmsRoom.tryParse(recordedPmsRoom)!;
      expect(room.roomId, '668083-0');
      expect(room.label, "KAN(1) · Villa Ka'an — Heaven");
      expect(room.toJson(), recordedPmsRoom);
      expect(PmsRoom.tryParse(null), isNull);
      expect(PmsRoom.tryParse(const {'roomId': ''}), isNull);
      expect(const PmsRoom(roomId: 'r', roomName: 'A', roomTypeName: '').label,
          'A');
    });

    test('a villa reads pmsRoom and always sends it (null = none)', () {
      final villa = AdminVilla.fromJson(
          {'id': 'v1', 'name': 'V', 'pmsRoom': recordedPmsRoom});
      expect(villa.pmsRoom?.roomId, '668083-0');
      expect(villa.toWriteJson()['pmsRoom'], recordedPmsRoom);
      final none = AdminVilla.fromJson(const {'id': 'v2', 'name': 'W'});
      expect(none.pmsRoom, isNull);
      expect(none.toWriteJson().containsKey('pmsRoom'), isTrue);
      expect(none.toWriteJson()['pmsRoom'], isNull);
    });

    test('inbox rows read roomId, roomName and suggestedVillaId', () {
      final r = PmsReservation.fromJson({
        ...recordedPmsReservation,
        'roomId': '668083-0',
        'roomName': 'KAN(1)',
        'suggestedVillaId': 'villa_3',
      });
      expect(r.roomId, '668083-0');
      expect(r.roomName, 'KAN(1)');
      expect(r.suggestedVillaId, 'villa_3');
      final bare = PmsReservation.fromJson(recordedPmsReservation);
      expect(bare.roomId, isNull);
      expect(bare.suggestedVillaId, isNull);
    });
  });

  group('settings.pms.checkEveryMinutes', () {
    test('defaults to 1440; frequency options are those >= it', () {
      final daily = PmsSettings.fromJson(const {});
      expect(daily.checkEveryMinutes, 1440);
      expect(daily.frequencyOptions, [1440]);
      final hourly = PmsSettings.fromJson(const {'checkEveryMinutes': 60});
      expect(hourly.frequencyOptions, [60, 180, 360, 720, 1440]);
    });

    test('a check slower than every option offers only that value', () {
      expect(
          const PmsSettings(checkEveryMinutes: 2880).frequencyOptions, [2880]);
    });
  });

  group('GET /admin/pms/rooms', () {
    test('returns the Cloudbeds rooms', () async {
      final seen = <http.Request>[];
      final rooms = await HttpPmsRepository(signedInApiClient(
              _server((_) => wrapped([recordedPmsRoom]), seen)))
          .rooms();
      expect(seen.single.method, 'GET');
      expect(seen.single.url.path, '/api/v1/admin/pms/rooms');
      expect(rooms.single.label, "KAN(1) · Villa Ka'an — Heaven");
    });

    test('503 is not configured, 502 carries the message', () async {
      final seen = <http.Request>[];
      await expectLater(
          HttpPmsRepository(signedInApiClient(
                  _server((_) => _error(503, 'not configured'), seen)))
              .rooms(),
          throwsA(isA<PmsNotConfiguredException>()));
      await expectLater(
          HttpPmsRepository(signedInApiClient(
                  _server((_) => _error(502, 'Cloudbeds down'), seen)))
              .rooms(),
          throwsA(isA<PmsSyncFailedException>()
              .having((e) => e.message, 'message', 'Cloudbeds down')));
    });
  });

  group('villa save with a Cloudbeds room', () {
    test('409 on create/update is PmsRoomTakenException with the text',
        () async {
      final seen = <http.Request>[];
      final repo = HttpVillaRepository(signedInApiClient(_server(
          (_) => _error(409, 'Room already linked to Villa 101'), seen)));
      const villa = AdminVilla(id: 'v1', name: 'V');
      await expectLater(
          repo.update(villa),
          throwsA(isA<PmsRoomTakenException>().having((e) => e.message,
              'message', 'Room already linked to Villa 101')));
      await expectLater(
          repo.create(villa), throwsA(isA<PmsRoomTakenException>()));
    });
  });
}
