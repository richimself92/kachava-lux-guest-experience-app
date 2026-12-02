import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kachava_guest_portal/core/platform/photo_picker.dart';
import 'package:kachava_guest_portal/data/guest_api.dart';
import 'package:kachava_guest_portal/data/upload_ticket.dart';
import 'package:kachava_guest_portal/domain/stay.dart';
import 'package:kachava_guest_portal/domain/stay_checkin.dart';

final _photo = PickedPhoto(
    fileName: 'passport.jpg',
    contentType: 'image/jpeg',
    bytes: Uint8List.fromList([1, 2, 3]));

UploadTicket _ticket([String method = 'PUT']) => UploadTicket.fromJson({
      'uploadUrl': 'https://storage.test/upload',
      'method': method,
      'headers': {'Content-Type': 'image/jpeg'},
      'storagePath': '/private/stays/s1/concierge/identity-document/p.jpg',
      'maxBytes': 5242880,
    })!;

void main() {
  group('StayCheckIn edge cases', () {
    test('without the resort options nothing is offered (never invented)', () {
      final f = StayCheckIn.fromJson(const {});
      expect(f.opensOn, isNull);
      expect(f.canCheckIn(DateTime.utc(2030), StayPhase.preArrival), isFalse);
      expect(f.needsWaiver, isFalse);
      expect(
          f.canCheckOut(DateTime.utc(2026, 12, 7), StayPhase.inStay,
              DateTime.utc(2026, 12, 7)),
          isFalse);
    });

    test('the opening day counts from any time of that day', () {
      final f = StayCheckIn.fromJson({
        'checkInOptions': {'opensOn': '2026-12-01'}
      });
      expect(f.canCheckIn(DateTime.utc(2026, 12, 1, 23, 59), StayPhase.preArrival),
          isTrue);
      expect(f.canCheckIn(DateTime.utc(2026, 11, 30, 23, 59), StayPhase.preArrival),
          isFalse);
    });

    test('check-in is never offered after arrival or for closed stays', () {
      final f = StayCheckIn.fromJson({
        'checkInOptions': {'opensOn': '2026-12-01'}
      });
      for (final phase in StayPhase.values.where((p) => p != StayPhase.preArrival)) {
        expect(f.canCheckIn(DateTime.utc(2026, 12, 2), phase), isFalse,
            reason: '$phase');
      }
    });

    test('express check-out needs a departure day', () {
      final f = StayCheckIn.fromJson({
        'checkInOptions': {'allowSelfCheckOut': true}
      });
      expect(f.canCheckOut(DateTime.utc(2026, 12, 7), StayPhase.inStay, null),
          isFalse);
      expect(
          f.canCheckOut(DateTime.utc(2026, 12, 7, 22), StayPhase.inStay,
              DateTime.utc(2026, 12, 7)),
          isTrue);
    });

    test('a required waiver is needed until it is signed', () {
      Map<String, Object> json(bool signed) => {
            'checkInOptions': {'requireReleaseWaiver': true},
            'releaseWaiver': {'signed': signed},
          };
      expect(StayCheckIn.fromJson(json(false)).needsWaiver, isTrue);
      expect(StayCheckIn.fromJson(json(true)).needsWaiver, isFalse);
    });
  });

  group('UploadTicket', () {
    test('incomplete or unknown tickets are rejected, never guessed', () {
      final complete = {
        'uploadUrl': 'https://storage.test/upload',
        'method': 'PUT',
        'storagePath': '/private/x.jpg',
        'maxBytes': 10,
      };
      expect(UploadTicket.fromJson(complete), isNotNull);
      for (final key in ['uploadUrl', 'storagePath', 'maxBytes']) {
        expect(UploadTicket.fromJson({...complete}..remove(key)), isNull,
            reason: key);
      }
      expect(UploadTicket.fromJson({...complete, 'method': 'PATCH'}), isNull);
      expect(UploadTicket.fromJson({...complete, 'method': ''}), isNull);
    });

    test('the method is normalised and header values become text', () {
      final ticket = UploadTicket.fromJson({
        'uploadUrl': 'https://storage.test/upload',
        'method': 'post',
        'headers': {'x-goog-content-length-range': 5, 'Content-Type': 'image/jpeg'},
        'storagePath': '/private/x.jpg',
        'maxBytes': 10,
      })!;
      expect(ticket.method, 'POST');
      expect(ticket.headers['x-goog-content-length-range'], '5');
    });
  });

  group('SignedUploader', () {
    const timeout = Duration(milliseconds: 50);

    test('sends the bytes with the signed method and headers', () async {
      late http.Request sent;
      final uploader = SignedUploader(MockClient((request) async {
        sent = request;
        return http.Response('', 200);
      }), timeout);

      final result = await uploader.put(_ticket('POST'), _photo);

      expect(result, isA<ApiOk<String>>());
      expect((result as ApiOk<String>).value, endsWith('/p.jpg'));
      expect(sent.method, 'POST');
      expect(sent.headers['Content-Type'], startsWith('image/jpeg'));
      expect(sent.bodyBytes, [1, 2, 3]);
    });

    test('a rejected upload (4xx/5xx) is a failure, never a stored path',
        () async {
      for (final status in [403, 413, 500, 503]) {
        final uploader = SignedUploader(
            MockClient((_) async => http.Response('no', status)), timeout);
        expect(await uploader.put(_ticket(), _photo), isA<ApiFailed<String>>(),
            reason: '$status');
      }
    });

    test('timeouts and network errors are failures', () async {
      final slow = SignedUploader(
          MockClient((_) => Completer<http.Response>().future), timeout);
      expect(await slow.put(_ticket(), _photo), isA<ApiFailed<String>>());
      final offline = SignedUploader(
          MockClient((_) async => throw http.ClientException('offline')),
          timeout);
      expect(await offline.put(_ticket(), _photo), isA<ApiFailed<String>>());
    });
  });
}
