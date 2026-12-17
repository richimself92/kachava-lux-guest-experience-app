import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kachava_admin_dashboard/data/admin_api_client.dart';
import 'package:kachava_admin_dashboard/data/http_stay_repositories.dart';
import 'package:kachava_admin_dashboard/domain/reservation.dart';

import '../support/signed_in_api_client.dart';
import 'recorded_operations_contract.dart';

const _emailPreview = {
  'channel': 'EMAIL',
  'to': 'ana@example.com',
  'subject': 'A personal welcome to Kachava Lux',
  'html': '<p>Dear Ana</p>',
  'text': null,
  'configured': true,
  'blocker': null,
};
const _sentView = {
  'status': 'SENT',
  'to': 'ana@example.com',
  'language': 'en',
  'by': 'Lucia Host',
  'at': '2026-12-17T15:32:00.000Z',
  'linkOutdated': false,
};

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status,
        headers: {'content-type': 'application/json'});

http.Response _apiError(int status, String message) =>
    _json({'statusCode': status, 'message': message}, status);

void main() {
  late List<http.Request> requests;
  late FutureOr<http.Response> Function(http.Request) respond;
  late HttpReservationRepository repo;

  setUp(() {
    requests = [];
    final client = MockClient((request) async {
      requests.add(request);
      return respond(request);
    });
    repo = HttpReservationRepository(signedInApiClient(client));
  });

  Map<String, dynamic> lastBody() =>
      jsonDecode(requests.last.body) as Map<String, dynamic>;

  Future<WelcomeEmailRecord> send({bool resend = false}) =>
      repo.sendWelcomeEmail(
          'stay_a',
          const WelcomeDraft(
              language: 'en', title: GuestTitle.mrs, addressName: ' '),
          to: 'ana@example.com',
          resend: resend);

  Matcher failsWith(WelcomeSendFailure failure) => throwsA(
      isA<WelcomeSendException>().having((e) => e.failure, 'failure', failure));

  group('stay detail', () {
    test('null welcomeEmail = never sent', () {
      expect(
          StayDetail.fromJson({...recordedStayDetail, 'welcomeEmail': null})
              .welcomeEmail,
          isNull);
      expect(StayDetail.fromJson(recordedStayDetail).welcomeEmail, isNull);
    });

    test('maps the last attempt', () {
      final record = StayDetail.fromJson({
        ...recordedStayDetail,
        'welcomeEmail': {..._sentView, 'linkOutdated': true},
      }).welcomeEmail!;
      expect(record.status, WelcomeEmailStatus.sent);
      expect(record.to, 'ana@example.com');
      expect(record.language, 'en');
      expect(record.by, 'Lucia Host');
      expect(record.at, DateTime.utc(2026, 12, 17, 15, 32));
      expect(record.linkOutdated, isTrue);
    });

    test('an unknown status is never read as sent nor as never sent', () {
      final record = WelcomeEmailRecord.tryParse({..._sentView, 'status': 'X'});
      expect(record?.status, WelcomeEmailStatus.unconfirmed);
    });
  });

  group('preview', () {
    test('POSTs the greeting and maps the email', () async {
      respond = (_) => _json(wrapped(_emailPreview));
      final preview = await repo.previewWelcomeEmail(
          'stay_a',
          const WelcomeDraft(
              language: 'es', title: GuestTitle.mr, addressName: ' Ruiz '));
      expect(requests.single.method, 'POST');
      expect(requests.single.url.path,
          endsWith('/admin/stays/stay_a/welcome-email/preview'));
      expect(
          lastBody(), {'language': 'es', 'title': 'MR', 'addressName': 'Ruiz'});
      expect(preview.channel, WelcomeChannel.email);
      expect(preview.html, '<p>Dear Ana</p>');
      expect(preview.configured, isTrue);
      expect(preview.canSend, isTrue);
      expect(preview.language, isNull);
      expect(preview.officeHours, isNull);
    });

    test('maps the language used and the office hours', () async {
      respond = (_) => _json(wrapped({
            ..._emailPreview,
            'language': 'es',
            'suggestedLanguage': 'es',
            'officeHours': {'start': '09:00', 'end': '18:00', 'open': false},
            'notConfirmed': true,
          }));
      final preview =
          await repo.previewWelcomeEmail('stay_a', const WelcomeDraft());
      expect(preview.language, 'es');
      expect(preview.notConfirmed, isTrue);
      expect(preview.canSend, isTrue);
      expect(preview.officeHours?.open, isFalse);
      expect(preview.officeHours?.end, '18:00');
    });

    test('OTA: the letter is sent and the text is mapped', () async {
      respond = (_) => _json(wrapped({
            ..._emailPreview,
            'channel': 'OTA_MESSAGE',
            'subject': null,
            'html': null,
            'text': 'Dear Ana',
            'blocker': 'OTA_STAY',
          }));
      final preview = await repo.previewWelcomeEmail(
          'stay_a', const WelcomeDraft(otaLetter: '04'));
      expect(lastBody(), {'title': null, 'otaLetter': '04'},
          reason: 'no language: the server suggests it');
      expect(preview.channel, WelcomeChannel.otaMessage);
      expect(preview.text, 'Dear Ana');
      expect(preview.blocker, WelcomeBlocker.otaStay);
      expect(preview.canSend, isFalse);
    });

    test('an unknown blocker or an email without html is an error', () async {
      respond = (_) => _json(wrapped({..._emailPreview, 'blocker': 'NEW'}));
      await expectLater(
          repo.previewWelcomeEmail('stay_a', const WelcomeDraft()),
          throwsFormatException);
      respond = (_) => _json(wrapped({..._emailPreview, 'html': null}));
      await expectLater(
          repo.previewWelcomeEmail('stay_a', const WelcomeDraft()),
          throwsFormatException);
    });
  });

  group('mark, email and queue', () {
    const mark = {
      'mark': 'CONTACT_REQUESTED',
      'by': 'Lucia Host',
      'at': '2026-12-17T15:32:00.000Z',
    };

    test('marks, and clears with REOPEN', () async {
      respond = (_) => _json(wrapped({'welcomeMark': mark}));
      final stored =
          await repo.markWelcome('stay_a', WelcomeMarkKind.contactRequested);
      expect(requests.last.url.path,
          endsWith('/admin/stays/stay_a/welcome-email/mark'));
      expect(lastBody(), {'mark': 'CONTACT_REQUESTED'});
      expect(stored?.kind, WelcomeMarkKind.contactRequested);
      expect(stored?.by, 'Lucia Host');
      respond = (_) => _json(wrapped({'welcomeMark': null}));
      expect(await repo.markWelcome('stay_a', null), isNull);
      expect(lastBody(), {'mark': 'REOPEN'});
    });

    test('the stay detail carries the mark and who set the email', () {
      final detail = StayDetail.fromJson({
        ...recordedStayDetail,
        'source': {'source': 'OTA'},
        'welcomeMark': mark,
        'emailSetByStaff': true,
      });
      expect(detail.welcomeMark?.kind, WelcomeMarkKind.contactRequested);
      expect(detail.isOtaContact, isFalse);
      final old = StayDetail.fromJson(recordedStayDetail);
      expect((old.welcomeMark, old.emailSetByStaff), (null, false));
      expect(const ReservationPatch(email: ' a@b.co ').toJson(),
          {'email': 'a@b.co'});
    });

    test('reads the queue', () async {
      respond = (_) => _json(wrapped({
            'officeHours': {'start': '09:00', 'end': '18:00', 'open': true},
            'rows': [
              {
                'stayId': 'stay_a',
                'guestName': 'Ana',
                'villaName': 'Ceiba',
                'checkIn': '2026-12-20',
                'checkOut': '2026-12-24',
                'source': {'source': 'OTA', 'otaChannel': 'BOOKING_COM'},
                'state': 'ASK_CONTACT',
                'notConfirmed': true,
                'since': '2026-12-17T15:32:00.000Z',
              },
              {'stayId': 'stay_b', 'state': 'SOMETHING_NEW'},
            ],
          }));
      final queue = await repo.welcomeQueue();
      expect(requests.single.url.path, endsWith('/admin/welcome-emails'));
      expect(queue.officeHours?.open, isTrue);
      expect(queue.rows.first.state, WelcomeQueueState.askContact);
      expect(queue.rows.first.source.otaChannel, OtaChannel.bookingCom);
      expect(queue.rows.map((r) => r.notConfirmed), [true, false]);
      expect(queue.rows.last.state, WelcomeQueueState.toApprove);
    });

    test('a queue without rows is an error, not "nothing to do"', () async {
      respond = (_) => _json(wrapped({'officeHours': null}));
      await expectLater(repo.welcomeQueue(), throwsFormatException);
    });
  });

  group('send', () {
    test('POSTs the previewed address and returns the server record', () async {
      respond = (_) => _json(wrapped({'welcomeEmail': _sentView}));
      final record = await send();
      expect(requests.single.url.path,
          endsWith('/admin/stays/stay_a/welcome-email/send'));
      expect(lastBody(),
          {'language': 'en', 'title': 'MRS', 'to': 'ana@example.com'});
      expect(record.status, WelcomeEmailStatus.sent);
    });

    test('a resend says so', () async {
      respond = (_) => _json(wrapped({'welcomeEmail': _sentView}));
      await send(resend: true);
      expect(lastBody()['resend'], isTrue);
    });

    final byStatus = {
      400: WelcomeSendFailure.notSent,
      401: WelcomeSendFailure.notSent,
      403: WelcomeSendFailure.notSent,
      404: WelcomeSendFailure.notSent,
      409: WelcomeSendFailure.conflict,
      422: WelcomeSendFailure.blocked,
      500: WelcomeSendFailure.unconfirmed,
      502: WelcomeSendFailure.rejected,
      503: WelcomeSendFailure.notConfigured,
      504: WelcomeSendFailure.unconfirmed,
    };
    byStatus.forEach((status, failure) {
      test('HTTP $status -> ${failure.name}, one request', () async {
        respond = (_) => _apiError(status, 'An unexpected error occurred.');
        await expectLater(send(), failsWith(failure));
        expect(requests, hasLength(1));
      });
    });

    test('a 503 "busy" may come after the send: unconfirmed', () async {
      respond =
          (_) => _apiError(503, 'The service is busy. Please retry shortly.');
      await expectLater(send(), failsWith(WelcomeSendFailure.unconfirmed));
    });

    test('502/503 not written by the API are unconfirmed', () async {
      for (final status in [502, 503]) {
        respond = (_) => http.Response('<html>Bad gateway</html>', status);
        await expectLater(send(), failsWith(WelcomeSendFailure.unconfirmed));
      }
    });

    test('a lost connection is unconfirmed and is not retried', () async {
      respond = (_) => throw http.ClientException('Failed to fetch');
      await expectLater(send(), failsWith(WelcomeSendFailure.unconfirmed));
      expect(requests, hasLength(1));
    });

    test('a 200 that does not confirm SENT is unconfirmed', () async {
      for (final body in [
        'not json',
        jsonEncode(wrapped({'welcomeEmail': null})),
        jsonEncode(wrapped({
          'welcomeEmail': {..._sentView, 'status': 'SENDING'}
        })),
      ]) {
        respond = (_) => http.Response(body, 200);
        await expectLater(send(), failsWith(WelcomeSendFailure.unconfirmed));
      }
    });

    test('a failed sign-in before the send: nothing was sent', () async {
      respond = (_) => throw http.ClientException('offline');
      final signedOut = HttpReservationRepository(
          AdminApiClient(httpClient: MockClient((r) async {
        requests.add(r);
        return respond(r);
      })));
      await expectLater(
          signedOut.sendWelcomeEmail('stay_a', const WelcomeDraft(),
              to: 'a@b.c'),
          failsWith(WelcomeSendFailure.notSent));
      expect(requests.single.url.path, endsWith('/auth/login'));
    });

    testWidgets('waits past 30 s, then gives up as unconfirmed',
        (tester) async {
      final answer = Completer<http.Response>();
      respond = (_) => answer.future;
      Object? result;
      unawaited(send().then((r) => result = r));
      await tester.pump(const Duration(seconds: 40));
      expect(result, isNull);
      answer.complete(_json(wrapped({'welcomeEmail': _sentView})));
      await tester.pump();
      expect(result, isA<WelcomeEmailRecord>());

      respond = (_) => Completer<http.Response>().future;
      Object? error;
      unawaited(send().then((_) {}, onError: (Object e) => error = e));
      await tester.pump(const Duration(seconds: 61));
      expect((error as WelcomeSendException).failure,
          WelcomeSendFailure.unconfirmed);
    });
  });

  test('Spanish offers no "Ms": the choice becomes Mrs', () {
    const draft = WelcomeDraft(title: GuestTitle.ms);
    expect(draft.withLanguage('es').title, GuestTitle.mrs);
    expect(GuestTitle.forLanguage('es'), [GuestTitle.mr, GuestTitle.mrs]);
    expect(GuestTitle.forLanguage('en'), GuestTitle.values);
  });
}
