import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_admin_dashboard/core/admin_theme.dart';
import 'package:kachava_admin_dashboard/core/auth_strings.dart';
import 'package:kachava_admin_dashboard/presentation/auth/sign_in_screen.dart';

const _photo = Key('sign-in-photo');
const _panel = Key('sign-in-panel');
const _button = Key('sign-in-microsoft');

Future<void> _pump(WidgetTester tester, Size size,
    {double textScale = 1,
    bool isEs = false,
    bool checking = false,
    bool busy = false,
    String? error,
    VoidCallback? onSignIn}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    // Desktop browsers use the compact density.
    theme: KachavaAdminTheme.build()
        .copyWith(visualDensity: VisualDensity.compact),
    builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!),
    home: SignInScreen(
        strings: AuthStrings(isEs),
        checking: checking,
        busy: busy,
        error: error,
        onSignIn: onSignIn ?? () {}),
  ));
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  testWidgets('desktop: full-height photo, sign-in panel on the right',
      (tester) async {
    await _pump(tester, const Size(1440, 900));

    final photo = tester.getRect(find.byKey(_photo));
    expect(photo, const Rect.fromLTWH(0, 0, 960, 900));
    final panel = tester.getRect(find.byKey(_panel));
    expect(panel.left, greaterThanOrEqualTo(photo.right));
    expect(panel.center.dy, closeTo(450, 1));
    expect(tester.getSize(find.byKey(_button)).height, 48);
  });

  testWidgets('phone: photo on top, the button visible without scrolling',
      (tester) async {
    await _pump(tester, const Size(375, 812));

    final photo = tester.getRect(find.byKey(_photo));
    expect(photo.width, 375);
    expect(tester.getRect(find.byKey(_panel)).top,
        greaterThanOrEqualTo(photo.bottom));
    expect(tester.getRect(find.byKey(_button)).bottom, lessThan(812));
  });

  for (final (size, scale) in const [
    (Size(320, 568), 1.0),
    (Size(812, 375), 1.0),
    (Size(375, 812), 2.0),
    (Size(1280, 500), 2.0),
  ]) {
    testWidgets('no overflow at $size, text x$scale: the button is reachable',
        (tester) async {
      var taps = 0;
      await _pump(tester, size,
          textScale: scale,
          isEs: true,
          error: const AuthStrings(true).notRegistered,
          onSignIn: () => taps++);

      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.byKey(_button));
      await tester.tap(find.byKey(_button));
      expect(taps, 1);
    });
  }

  testWidgets('checking: progress only; busy: the button is disabled',
      (tester) async {
    await _pump(tester, const Size(1440, 900), checking: true);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byKey(_button), findsNothing);

    await _pump(tester, const Size(1440, 900), busy: true);
    expect(tester.widget<FilledButton>(find.byKey(_button)).onPressed, isNull);
    expect(find.text('Signing in…'), findsOneWidget);
  });

  testWidgets('screen readers get the brand and a live error, not the photo',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, const Size(1440, 900), isEs: true, error: 'Falló');

    expect(find.bySemanticsLabel('Kachava Lux'), findsOneWidget);
    expect(find.text('Iniciar sesión con Microsoft'), findsOneWidget);
    expect(
        tester.widget<Image>(find.byKey(_photo)).excludeFromSemantics, isTrue);
    expect(tester.getSemantics(find.byKey(const Key('sign-in-error'))),
        matchesSemantics(label: 'Falló', isLiveRegion: true));
    semantics.dispose();
  });
}
