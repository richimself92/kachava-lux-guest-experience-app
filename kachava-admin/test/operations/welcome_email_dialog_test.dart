import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_admin_dashboard/core/admin_theme.dart';
import 'package:kachava_admin_dashboard/core/html_preview_stub.dart';
import 'package:kachava_admin_dashboard/core/resort_time.dart';
import 'package:kachava_admin_dashboard/domain/reservation.dart';
import 'package:kachava_admin_dashboard/presentation/operations/reservations/reservation_detail_panel.dart';

import '../support/fake_operations.dart';

Finder _k(String name) => find.byKey(Key('welcome-email-$name'));

WelcomeEmailRecord _record(WelcomeEmailStatus status,
        {bool linkOutdated = false}) =>
    WelcomeEmailRecord(
      status: status,
      to: 'ana@example.com',
      language: 'en',
      by: 'Lucia Host',
      at: DateTime.utc(2026, 12, 17, 15, 32),
      linkOutdated: linkOutdated,
    );

WelcomePreview _email(
        {String html = '<p>Hi</p>',
        String to = 'ana@example.com',
        bool configured = true,
        OfficeHours? officeHours,
        bool notConfirmed = false,
        String? language,
        WelcomeBlocker? blocker}) =>
    WelcomePreview(
      channel: WelcomeChannel.email,
      to: to,
      subject: 'Welcome',
      html: html,
      text: '',
      configured: configured,
      blocker: blocker,
      language: language,
      officeHours: officeHours,
      notConfirmed: notConfirmed,
    );

const _ota = WelcomePreview(
  channel: WelcomeChannel.otaMessage,
  to: 'relay@ota.com',
  subject: '',
  html: '',
  text: 'Hello from Booking',
  configured: true,
  blocker: WelcomeBlocker.otaStay,
);

void main() {
  late FakeReservationRepository repo;
  late List<String> clipboard;
  const desktop = Size(1440, 1000);

  setUp(() {
    repo = FakeReservationRepository()
      ..rows.add(testRow('stay_a'))
      ..onPreview = (_) async => _email();
    clipboard = [];
  });

  void stay({WelcomeEmailRecord? record, String? language = 'en'}) => repo
          .details['stay_a'] =
      testDetail(testRow('stay_a'), welcomeEmail: record, language: language);

  Future<void> pump(WidgetTester tester,
      {Size size = desktop, bool isEs = false}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        clipboard.add((call.arguments as Map)['text'] as String);
      }
      return null;
    });
    addTearDown(() =>
        messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpWidget(MaterialApp(
      theme: KachavaAdminTheme.build(),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: size.width < 420 ? size.width : 420,
            child: ReservationDetailPanel(
              row: repo.rows.first,
              reservations: repo,
              guests: FakeGuestRepository(),
              staff: const [testStaff],
              resortTime: const ResortTime(
                  timeZone: 'America/Cancun',
                  resolver: FixedOffsetResolver(Duration(hours: -5))),
              onClose: () {},
              onChanged: () {},
              isEs: isEs,
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester) async {
    await tester.tap(_k('open'));
    await tester.pumpAndSettle();
  }

  bool sendEnabled(WidgetTester tester) =>
      tester.widget<FilledButton>(_k('send')).onPressed != null;

  Future<void> tapSend(WidgetTester tester) async {
    await tester.tap(_k('send'));
    await tester.pumpAndSettle();
  }

  group('section', () {
    testWidgets('never sent: the button, no status line', (tester) async {
      await pump(tester);
      expect(_k('section'), findsOneWidget);
      expect(find.text('Preview & send'), findsOneWidget);
      expect(_k('status'), findsNothing);
    });

    testWidgets('sent: chip, resort time and address; outdated link',
        (tester) async {
      stay(record: _record(WelcomeEmailStatus.sent, linkOutdated: true));
      await pump(tester);
      expect(find.text('Sent'), findsOneWidget);
      expect(
          find.text('Sent Dec 17 · 10:32 to ana@example.com'), findsOneWidget);
      expect(find.text('Resend'), findsOneWidget);
      expect(_k('link-outdated'), findsOneWidget);
    });

    testWidgets('failed offers a normal send; unconfirmed a resend',
        (tester) async {
      stay(record: _record(WelcomeEmailStatus.failed));
      await pump(tester);
      expect(find.text('Failed'), findsOneWidget);
      expect(find.text('Preview & send'), findsOneWidget);

      stay(record: _record(WelcomeEmailStatus.unconfirmed));
      await tester.pumpWidget(const SizedBox());
      await pump(tester);
      expect(find.text('Unconfirmed'), findsOneWidget);
      expect(find.text('Resend'), findsOneWidget);
    });

    testWidgets('fits a 320px phone in Spanish', (tester) async {
      stay(record: _record(WelcomeEmailStatus.unconfirmed, linkOutdated: true));
      await pump(tester, size: const Size(320, 700), isEs: true);
      expect(tester.takeException(), isNull);
      await open(tester);
      expect(tester.takeException(), isNull);
      expect(_k('send'), findsOneWidget);
    });
  });

  group('preview', () {
    testWidgets('opens in the stay language, no title, with the address',
        (tester) async {
      stay(language: 'es');
      await pump(tester);
      await open(tester);
      expect(repo.previews.single.toJson(), {'language': 'es', 'title': null});
      expect(
          find.descendant(of: _k('to'), matching: find.text('ana@example.com')),
          findsOneWidget);
      expect(tester.widget<StubHtmlPreview>(find.byType(StubHtmlPreview)).html,
          '<p>Hi</p>');
      expect(sendEnabled(tester), isTrue);
    });

    testWidgets('no staff language: the server suggests it, staff see it',
        (tester) async {
      for (final language in [null, 'fr']) {
        stay(language: language);
        repo
          ..previews.clear()
          ..onPreview = (_) async => _email(language: 'es');
        await tester.pumpWidget(const SizedBox());
        await pump(tester);
        await open(tester);
        expect(repo.previews.single.toJson(), {'title': null});
        expect(_k('title-ms'), findsNothing, reason: 'ES is selected');
        await tester.tap(_k('title-mr'));
        await tester.pumpAndSettle();
        expect(repo.previews.last.language, 'es');
        await tester.tap(_k('cancel'));
        await tester.pumpAndSettle();
      }
    });

    testWidgets('an older server sends no language: English', (tester) async {
      stay(language: null);
      await pump(tester);
      await open(tester);
      repo.onSend = (_) async => _record(WelcomeEmailStatus.sent);
      await tapSend(tester);
      expect(repo.sends.single.draft.language, 'en');
    });

    testWidgets('Send waits until the letter itself is on screen',
        (tester) async {
      await pump(tester);
      final answer = Completer<WelcomePreview>();
      repo.onPreview = (_) => answer.future;
      await open(tester);
      expect(_k('preview-loading'), findsOneWidget);
      expect(sendEnabled(tester), isFalse);
      answer.complete(_email());
      await tester.idle();
      await tester.pump();
      expect(_k('preview'), findsOneWidget);
      expect(_k('preview-loading'), findsOneWidget, reason: 'still painting');
      expect(sendEnabled(tester), isFalse);
      await tester.pump();
      expect(_k('preview-loading'), findsNothing);
      expect(sendEnabled(tester), isTrue);
    });

    for (final isEs in [false, true]) {
      testWidgets('language and title options side by side (es: $isEs)',
          (tester) async {
        await pump(tester, size: const Size(1280, 800), isEs: isEs);
        await open(tester);
        double top(String key) => tester.getTopLeft(_k(key)).dy;
        expect(top('language-en'), top('language-es'));
        expect(top('title-mr'), top('title-mrs'));
        expect(tester.getTopLeft(_k('title-mr')).dx,
            lessThan(tester.getTopLeft(_k('title-mrs')).dx));
      });
    }

    testWidgets('not confirmed in Cloudbeds: a warning, and Send still works',
        (tester) async {
      repo.onPreview = (_) async => _email(notConfirmed: true);
      await pump(tester);
      await open(tester);
      expect(find.text('Not confirmed in Cloudbeds.'), findsOneWidget);
      expect(sendEnabled(tester), isTrue);
    });

    testWidgets('outside office hours: a line, and Send still works',
        (tester) async {
      repo.onPreview = (_) async => _email(
          officeHours:
              const OfficeHours(start: '09:00', end: '18:00', open: false));
      await pump(tester);
      await open(tester);
      expect(find.text('Outside office hours (09:00-18:00)'), findsOneWidget);
      expect(sendEnabled(tester), isTrue);
      await tester.tap(_k('cancel'));
      await tester.pumpAndSettle();
      repo.onPreview = (_) async =>
          _email(officeHours: const OfficeHours(start: '09:00', end: '18:00'));
      await open(tester);
      expect(_k('office-hours'), findsNothing);
    });

    testWidgets('Spanish hides Ms and turns it into Mrs', (tester) async {
      await pump(tester);
      await open(tester);
      await tester.tap(_k('title-ms'));
      await tester.pumpAndSettle();
      expect(repo.previews.last.title, GuestTitle.ms);
      await tester.tap(_k('language-es'));
      await tester.pumpAndSettle();
      expect(_k('title-ms'), findsNothing);
      expect(repo.previews.last.title, GuestTitle.mrs);
    });

    testWidgets('typing is debounced; Send waits for the new preview',
        (tester) async {
      await pump(tester);
      await open(tester);
      for (final text in ['R', 'Ru', 'Ruiz']) {
        await tester.enterText(_k('name'), text);
        await tester.pump(const Duration(milliseconds: 100));
        expect(sendEnabled(tester), isFalse);
      }
      expect(repo.previews, hasLength(1));
      await tester.pumpAndSettle(const Duration(milliseconds: 300));
      expect(repo.previews, hasLength(2));
      expect(repo.previews.last.addressName, 'Ruiz');
      expect(sendEnabled(tester), isTrue);
    });

    testWidgets('a late answer never replaces a newer one', (tester) async {
      await pump(tester);
      await open(tester);
      final answers = <Completer<WelcomePreview>>[];
      repo.onPreview = (_) {
        answers.add(Completer());
        return answers.last.future;
      };
      await tester.enterText(_k('name'), 'Old');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.enterText(_k('name'), 'New');
      await tester.pump(const Duration(milliseconds: 350));
      expect(answers, hasLength(2));
      answers[0].complete(_email(html: 'old'));
      await tester.pump();
      expect(sendEnabled(tester), isFalse);
      answers[1].complete(_email(html: 'new'));
      await tester.pumpAndSettle();
      expect(tester.widget<StubHtmlPreview>(find.byType(StubHtmlPreview)).html,
          'new');
    });

    testWidgets('a failed preview blocks Send until Retry works',
        (tester) async {
      repo.onPreview = (_) async => throw Exception('500');
      await pump(tester);
      await open(tester);
      expect(find.text('Could not load the preview.'), findsOneWidget);
      expect(sendEnabled(tester), isFalse);
      repo.onPreview = (_) async => _email();
      await tester.tap(_k('retry'));
      await tester.pumpAndSettle();
      expect(sendEnabled(tester), isTrue);
    });

    testWidgets('blocked and not configured: reason shown, no Send',
        (tester) async {
      repo.onPreview =
          (_) async => _email(to: '', blocker: WelcomeBlocker.noEmail);
      await pump(tester);
      await open(tester);
      expect(_k('blocker'), findsOneWidget);
      expect(find.text('No guest email.'), findsOneWidget);
      expect(sendEnabled(tester), isFalse);
      await tester.tap(_k('cancel'));
      await tester.pumpAndSettle();

      repo.onPreview = (_) async => _email(configured: false);
      await open(tester);
      expect(_k('not-configured'), findsOneWidget);
      expect(find.byType(StubHtmlPreview), findsOneWidget);
      expect(sendEnabled(tester), isFalse);
    });

    testWidgets('OTA: copyable text, two letters, no Send', (tester) async {
      repo.onPreview = (draft) async => WelcomePreview(
            channel: WelcomeChannel.otaMessage,
            to: 'relay@ota.com',
            subject: '',
            html: '',
            text: 'Letter ${draft.otaLetter ?? '04'}',
            configured: false,
            blocker: WelcomeBlocker.otaStay,
          );
      await pump(tester);
      await open(tester);
      expect(_k('send'), findsNothing);
      expect(_k('name'), findsNothing);
      expect(_k('not-configured'), findsNothing);
      expect(find.text('Letter 04'), findsOneWidget);
      await tester.tap(_k('ota-letter-03'));
      await tester.pumpAndSettle();
      await tester.tap(_k('copy'));
      await tester.pumpAndSettle();
      expect(clipboard, ['Letter 03']);
      expect(repo.marks, [WelcomeMarkKind.contactRequested]);
      expect(find.text('Copied'), findsOneWidget);
    });
  });

  group('guest email', () {
    void otaStay() {
      repo.rows[0] = testRow('stay_a',
          source: const StaySource(source: ReservationSource.ota));
      repo.onPreview = (_) async => repo.patches.isEmpty
          ? _ota
          : _email(to: repo.patches.last.$2['email'] as String);
    }

    testWidgets('OTA: Save turns the dialog into the normal email',
        (tester) async {
      otaStay();
      await pump(tester);
      await open(tester);
      expect(tester.getTopLeft(_k('to-field')).dy,
          greaterThan(tester.getBottomLeft(_k('ota-text')).dy));
      await tester.enterText(_k('to-field'), 'not an email');
      await tester.tap(_k('to-save'));
      await tester.pumpAndSettle();
      expect(find.text('Check the email'), findsOneWidget);
      expect(repo.patches, isEmpty);

      await tester.enterText(_k('to-field'), ' real@example.com ');
      await tester.tap(_k('to-save'));
      await tester.pumpAndSettle();
      expect(repo.patches.single.$2, {'email': 'real@example.com'});
      expect(_k('ota-text'), findsNothing);
      expect(_k('to-field'), findsNothing);
      expect(find.text('real@example.com'), findsOneWidget);
      expect(sendEnabled(tester), isTrue);
    });

    testWidgets('a refused email changes nothing on screen', (tester) async {
      otaStay();
      repo.updateError = Exception('500');
      await pump(tester);
      await open(tester);
      await tester.enterText(_k('to-field'), 'real@example.com');
      await tester.tap(_k('to-save'));
      await tester.pumpAndSettle();
      expect(find.text('Email not saved. Try again.'), findsOneWidget);
      expect(find.text('real@example.com'), findsOneWidget);
      expect(_k('ota-text'), findsOneWidget);
    });

    testWidgets('the pencil edits "To"; Send waits for the new address',
        (tester) async {
      await pump(tester);
      await open(tester);
      await tester.tap(_k('to-edit'));
      await tester.pumpAndSettle();
      expect(sendEnabled(tester), isFalse);
      await tester.tap(_k('to-cancel'));
      await tester.pumpAndSettle();
      expect(sendEnabled(tester), isTrue);
      await tester.tap(_k('to-edit'));
      await tester.pumpAndSettle();
      repo.onPreview = (_) async => _email(to: 'new@example.com');
      await tester.enterText(_k('to-field'), 'new@example.com');
      await tester.tap(_k('to-save'));
      await tester.pumpAndSettle();
      expect(find.text('new@example.com'), findsOneWidget);
      repo.onSend = (_) async => _record(WelcomeEmailStatus.sent);
      await tapSend(tester);
      expect(repo.sends.single.to, 'new@example.com');
    });

    testWidgets('no email: the field is there at once; closed stay: never',
        (tester) async {
      repo.onPreview =
          (_) async => _email(to: '', blocker: WelcomeBlocker.noEmail);
      await pump(tester);
      await open(tester);
      expect(_k('to-field'), findsOneWidget);
      expect(_k('to-cancel'), findsNothing);

      repo.rows[0] = testRow('stay_a', status: StayValues.checkedOut);
      repo.onPreview = (_) async => _email(blocker: WelcomeBlocker.stayClosed);
      await tester.pumpWidget(const SizedBox());
      await pump(tester);
      await open(tester);
      expect(_k('to-edit'), findsNothing);
      expect(_k('to-field'), findsNothing);
    });

    testWidgets('OTA on a 320px phone in Spanish fits', (tester) async {
      otaStay();
      await pump(tester, size: const Size(320, 700), isEs: true);
      await open(tester);
      expect(tester.takeException(), isNull);
      expect(_k('to-field'), findsOneWidget);
    });

    testWidgets('copied but not marked: says so, never "Copied"',
        (tester) async {
      otaStay();
      repo.markError = Exception('500');
      await pump(tester);
      await open(tester);
      await tester.tap(_k('copy'));
      await tester.pumpAndSettle();
      expect(clipboard, ['Hello from Booking']);
      expect(find.text('Copied'), findsNothing);
      expect(find.text('Copied, but not saved as requested. Copy again.'),
          findsOneWidget);
    });
  });

  group('already welcomed', () {
    testWidgets('asks first, then shows the mark with Undo', (tester) async {
      await pump(tester);
      await tester.tap(_k('handled'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm-dialog-cancel')));
      await tester.pumpAndSettle();
      expect(repo.marks, isEmpty);
      await tester.tap(_k('handled'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm-dialog-confirm')));
      await tester.pumpAndSettle();
      expect(repo.marks, [WelcomeMarkKind.handled]);
      expect(_k('handled'), findsNothing);
      expect(_k('mark'), findsOneWidget);
      await tester.tap(_k('undo'));
      await tester.pumpAndSettle();
      expect(repo.marks, [WelcomeMarkKind.handled, null]);
      expect(_k('mark'), findsNothing);
      expect(_k('handled'), findsOneWidget);
    });

    testWidgets('a refused mark is told and not shown', (tester) async {
      repo.markError = Exception('500');
      await pump(tester);
      await tester.tap(_k('handled'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm-dialog-confirm')));
      await tester.pumpAndSettle();
      expect(_k('mark'), findsNothing);
      expect(find.text('Could not save. Try again.'), findsOneWidget);
    });

    testWidgets('not offered once sent or in house', (tester) async {
      stay(record: _record(WelcomeEmailStatus.sent));
      await pump(tester);
      expect(_k('handled'), findsNothing);
      repo.details.clear();
      repo.rows[0] = testRow('stay_a', status: StayValues.inHouse);
      await tester.pumpWidget(const SizedBox());
      await pump(tester);
      expect(_k('handled'), findsNothing);
    });
  });

  group('send', () {
    testWidgets('success: closes, toast, reloads, keeps unsaved edits',
        (tester) async {
      await pump(tester);
      await tester.scrollUntilVisible(
          find.byKey(const Key('reservation-notes')), 200,
          scrollable: find
              .descendant(
                  of: find.byKey(const Key('reservation-summary')),
                  matching: find.byType(Scrollable))
              .first);
      await tester.enterText(
          find.byKey(const Key('reservation-notes')), 'Unsaved');
      await tester.scrollUntilVisible(_k('open'), -200,
          scrollable: find
              .descendant(
                  of: find.byKey(const Key('reservation-summary')),
                  matching: find.byType(Scrollable))
              .first);
      await tester.pumpAndSettle();
      await open(tester);
      repo.onSend = (_) async {
        stay(record: _record(WelcomeEmailStatus.sent));
        return _record(WelcomeEmailStatus.sent);
      };
      final gets = repo.gets;
      await tapSend(tester);
      expect(repo.sends.single.to, 'ana@example.com');
      expect(repo.sends.single.resend, isFalse);
      expect(_k('dialog'), findsNothing);
      expect(find.text('Welcome email sent'), findsOneWidget);
      expect(repo.gets, gets + 1);
      expect(_k('status'), findsOneWidget);
      expect(find.text('Unsaved', skipOffstage: false), findsOneWidget);
    });

    testWidgets('a double click sends once', (tester) async {
      await pump(tester);
      await open(tester);
      final answer = Completer<WelcomeEmailRecord>();
      repo.onSend = (_) => answer.future;
      await tester.tap(_k('send'));
      await tester.tap(_k('send'));
      await tester.pump();
      expect(find.text('Sending…'), findsOneWidget);
      expect(sendEnabled(tester), isFalse);
      answer.complete(_record(WelcomeEmailStatus.sent));
      await tester.pumpAndSettle();
      expect(repo.sends, hasLength(1));
    });

    testWidgets('a resend is confirmed first', (tester) async {
      stay(record: _record(WelcomeEmailStatus.sent));
      await pump(tester);
      await open(tester);
      await tester.tap(_k('send'));
      await tester.tap(_k('send'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('confirm-dialog')), findsOneWidget);
      expect(find.text('Resend to ana@example.com?'), findsOneWidget);
      expect(
          tester
              .widget<StubHtmlPreview>(find.byType(StubHtmlPreview))
              .interactive,
          isFalse);
      await tester.tap(find.byKey(const Key('confirm-dialog-cancel')));
      await tester.pumpAndSettle();
      expect(repo.sends, isEmpty);
      await tapSend(tester);
      await tester.tap(find.byKey(const Key('confirm-dialog-confirm')));
      await tester.pumpAndSettle();
      expect(repo.sends.single.resend, isTrue);
    });

    const copies = {
      WelcomeSendFailure.conflict:
          'Already sent, or the email changed. Review and try again.',
      WelcomeSendFailure.blocked: 'This email cannot be sent now.',
      WelcomeSendFailure.rejected: 'Not sent: the mail service refused it.',
      WelcomeSendFailure.notConfigured:
          'Not sent: email sending is not set up.',
      WelcomeSendFailure.notSent: 'Could not send. Try again.',
      WelcomeSendFailure.unconfirmed:
          'Not confirmed. Check the Sent folder before resending.',
    };
    copies.forEach((failure, copy) {
      testWidgets('${failure.name}: stays open, says why, reloads the stay',
          (tester) async {
        await pump(tester);
        await open(tester);
        repo.onSend = (_) async => throw WelcomeSendException(failure);
        final gets = repo.gets;
        await tapSend(tester);
        expect(_k('dialog'), findsOneWidget);
        expect(find.descendant(of: _k('send-error'), matching: find.text(copy)),
            findsOneWidget);
        expect(find.text('Welcome email sent'), findsNothing);
        expect(repo.gets, gets + 1);
      });
    });

    testWidgets('after a conflict the next send asks to confirm the resend',
        (tester) async {
      await pump(tester);
      await open(tester);
      repo.onSend = (_) async {
        stay(record: _record(WelcomeEmailStatus.sent));
        throw const WelcomeSendException(WelcomeSendFailure.conflict);
      };
      await tapSend(tester);
      expect(repo.previews, hasLength(2));
      await tapSend(tester);
      expect(find.byKey(const Key('confirm-dialog')), findsOneWidget);
    });

    testWidgets('closing while sending does not cancel; the result is told',
        (tester) async {
      await pump(tester);
      await open(tester);
      final answer = Completer<WelcomeEmailRecord>();
      repo.onSend = (_) => answer.future;
      await tester.tap(_k('send'));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(_k('dialog'), findsOneWidget);
      await tester.tap(_k('cancel'));
      await tester.pumpAndSettle();
      expect(_k('dialog'), findsNothing);
      expect(find.text('Sending'), findsOneWidget);
      await open(tester);
      expect(sendEnabled(tester), isFalse);
      await tester.tap(_k('cancel'));
      await tester.pumpAndSettle();
      answer.completeError(
          const WelcomeSendException(WelcomeSendFailure.unconfirmed));
      await tester.pumpAndSettle();
      expect(
          find.text('Not confirmed. Check the Sent folder before resending.'),
          findsOneWidget);
    });

    testWidgets('an answer while the dialog is closing keeps the page',
        (tester) async {
      await pump(tester);
      await open(tester);
      final answer = Completer<WelcomeEmailRecord>();
      repo.onSend = (_) => answer.future;
      await tester.tap(_k('send'));
      await tester.pump();
      await tester.tap(_k('cancel'));
      await tester.pump(const Duration(milliseconds: 20));
      answer.complete(_record(WelcomeEmailStatus.sent));
      await tester.pumpAndSettle();
      expect(_k('section'), findsOneWidget);
      expect(find.text('Welcome email sent'), findsOneWidget);
    });

    testWidgets('a failed reload never hides the confirmed send',
        (tester) async {
      await pump(tester);
      await open(tester);
      repo.onSend = (_) async {
        repo.getError = Exception('offline');
        return _record(WelcomeEmailStatus.sent);
      };
      await tapSend(tester);
      expect(
          find.text('Sent Dec 17 · 10:32 to ana@example.com'), findsOneWidget);
    });
  });
}
