import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_guest_portal/core/i18n/l10n.dart';
import 'package:kachava_guest_portal/core/theme/kachava_brand_assets.dart';
import 'package:kachava_guest_portal/core/theme/kachava_colors.dart';
import 'package:kachava_guest_portal/core/theme/kachava_theme.dart';
import 'package:kachava_guest_portal/domain/requests.dart';
import 'package:kachava_guest_portal/presentation/common/widgets.dart';

import 'support/fake_guest_api.dart';

double _luminance(Color c) {
  double ch(double v) =>
      v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double _contrast(Color a, Color b) {
  final x = _luminance(a), y = _luminance(b);
  return (max(x, y) + 0.05) / (min(x, y) + 0.05);
}

const _radius2 = BorderRadius.all(Radius.circular(2));
const _radius4 = BorderRadius.all(Radius.circular(4));
const _champagne = Color(0xFFC7B79E);

BorderRadiusGeometry? _radiusOf(OutlinedBorder? shape) =>
    shape is RoundedRectangleBorder ? shape.borderRadius : null;

BorderSide? _sideOf(OutlinedBorder? shape) =>
    shape is RoundedRectangleBorder ? shape.side : null;

void main() {
  final theme = KachavaTheme.buildTheme();

  group('Kachava Lux palette (KachavaLux_Colors.pdf)', () {
    test('exact brand token values', () {
      expect(KachavaColors.paper, const Color(0xFFF3EFE6));
      expect(KachavaColors.surface, const Color(0xFFFAF8F4));
      expect(KachavaColors.wash, const Color(0xFFECE6DA));
      expect(KachavaColors.ink, const Color(0xFF2C241B));
      expect(KachavaColors.muted, const Color(0xFF6A5A46));
      expect(KachavaColors.lineStrong, _champagne);
      expect(KachavaColors.line, const Color(0xFFDDD4C3));
      expect(KachavaColors.brand, const Color(0xFF705836));
      expect(KachavaColors.primary, KachavaColors.brand);
      expect(KachavaColors.brandDeep, const Color(0xFF51412C));
      expect(KachavaColors.olive, const Color(0xFFA49B70));
      expect(KachavaColors.gold, const Color(0xFFAD7800));
      expect(KachavaColors.goldEditorial, const Color(0xFFAC8952));
      expect(KachavaColors.onBrand, KachavaColors.surface);
    });

    test('ink, muted and brand text are AA on paper, surface and wash', () {
      for (final bg in [
        KachavaColors.paper,
        KachavaColors.surface,
        KachavaColors.wash,
      ]) {
        expect(_contrast(KachavaColors.ink, bg), greaterThanOrEqualTo(4.5));
        expect(_contrast(KachavaColors.muted, bg), greaterThanOrEqualTo(4.5));
        expect(_contrast(KachavaColors.brand, bg), greaterThanOrEqualTo(4.5));
      }
    });

    test('text on brand and brand hover is AA', () {
      expect(_contrast(KachavaColors.onBrand, KachavaColors.brand),
          greaterThanOrEqualTo(4.5));
      expect(_contrast(KachavaColors.onBrand, KachavaColors.brandDeep),
          greaterThanOrEqualTo(4.5));
    });

    test('each status text is AA on its own wash; no green decoration', () {
      for (final s in KachavaColors.statuses) {
        expect(_contrast(s.text, s.wash), greaterThanOrEqualTo(4.5),
            reason: '${s.text}');
      }
      expect(KachavaColors.statuses, hasLength(4));
      for (final accent in KachavaColors.decorativeAccents) {
        final hsl = HSLColor.fromColor(accent);
        expect(hsl.hue, lessThan(75), reason: '$accent reads as green');
      }
    });
  });

  group('Kachava Lux theme', () {
    test('fonts: Libre Baskerville display, Libre Franklin body; 400/500', () {
      expect(KachavaTheme.displayFamily, 'Libre Baskerville');
      expect(KachavaTheme.sansFamily, 'Libre Franklin');
      final t = theme.textTheme;
      for (final s in [t.headlineMedium, t.titleLarge, t.titleMedium]) {
        expect(s!.fontFamily, KachavaTheme.displayFamily);
      }
      for (final s in [t.bodyLarge, t.bodyMedium, t.bodySmall, t.labelLarge]) {
        expect(s!.fontFamily, KachavaTheme.sansFamily);
      }
      for (final s in [
        t.headlineMedium, t.titleLarge, t.titleMedium, t.bodyLarge, //
        t.bodyMedium, t.bodySmall, t.labelLarge, t.labelMedium, t.labelSmall,
      ]) {
        expect([FontWeight.w400, FontWeight.w500], contains(s!.fontWeight));
      }
    });

    test('text styles are >= 14px and AA on paper and surface', () {
      final t = theme.textTheme;
      for (final s in [
        t.headlineMedium, t.titleLarge, t.titleMedium, t.bodyLarge, //
        t.bodyMedium, t.bodySmall, t.labelLarge, t.labelMedium, t.labelSmall,
      ]) {
        expect(s!.fontSize, greaterThanOrEqualTo(14));
        for (final bg in [KachavaColors.paper, KachavaColors.surface]) {
          expect(_contrast(s.color!, bg), greaterThanOrEqualTo(4.5));
        }
      }
    });

    test('klLabel: Libre Franklin 12px w500, tracked 0.14em, muted', () {
      const s = KachavaTheme.klLabel;
      expect(s.fontFamily, KachavaTheme.sansFamily);
      expect(s.fontSize, 12);
      expect(s.fontWeight, FontWeight.w500);
      expect(s.letterSpacing, closeTo(s.fontSize! * 0.14, 0.001));
      expect(s.color, KachavaColors.muted);
    });

    test('scaffold is paper, primary is brown, no surface tint', () {
      expect(theme.scaffoldBackgroundColor, const Color(0xFFF3EFE6));
      expect(theme.colorScheme.primary, const Color(0xFF705836));
      expect(theme.colorScheme.onPrimary, KachavaColors.onBrand);
      expect(theme.colorScheme.surfaceTint, Colors.transparent);
      expect(theme.colorScheme.shadow, Colors.transparent);
      expect(theme.colorScheme.outline, _champagne);
    });

    test('corners: 2px controls, 4px cards, dialogs and sheets', () {
      expect(KachavaTheme.radius, 2);
      expect(KachavaTheme.radiusLarge, 4);
      expect(_radiusOf(theme.cardTheme.shape as OutlinedBorder?), _radius4);
      expect(_radiusOf(theme.dialogTheme.shape as OutlinedBorder?), _radius4);
      expect(_radiusOf(theme.bottomSheetTheme.shape as OutlinedBorder?),
          const BorderRadius.vertical(top: Radius.circular(4)));
      for (final style in [
        theme.filledButtonTheme.style!,
        theme.outlinedButtonTheme.style!,
        theme.textButtonTheme.style!,
      ]) {
        expect(_radiusOf(style.shape!.resolve({})), _radius2);
      }
    });

    test('borders are a subtle 1px champagne (#C7B79E)', () {
      for (final shape in [
        theme.cardTheme.shape,
        theme.dialogTheme.shape,
        theme.popupMenuTheme.shape,
      ]) {
        final side = _sideOf(shape as OutlinedBorder?)!;
        expect(side.color, _champagne);
        expect(side.width, 1);
      }
      final d = theme.inputDecorationTheme;
      expect(d.enabledBorder!.borderSide.color, _champagne);
      expect(d.enabledBorder!.borderSide.width, 1);
      final outlined = theme.outlinedButtonTheme.style!.side!.resolve({})!;
      expect(outlined.color, _champagne);
      expect(outlined.width, 1);
    });

    test('zero drop shadows: every surface has elevation 0', () {
      expect(theme.cardTheme.elevation, 0);
      expect(theme.dialogTheme.elevation, 0);
      expect(theme.appBarTheme.elevation, 0);
      expect(theme.appBarTheme.scrolledUnderElevation, 0);
      expect(theme.bottomSheetTheme.elevation, 0);
      expect(theme.bottomSheetTheme.modalElevation, 0);
      expect(theme.popupMenuTheme.elevation, 0);
      expect(theme.navigationBarTheme.elevation, 0);
      for (final style in [
        theme.filledButtonTheme.style!,
        theme.outlinedButtonTheme.style!,
        theme.textButtonTheme.style!,
      ]) {
        expect(style.elevation?.resolve({}) ?? 0, 0);
      }
    });

    test('primary button: brown, deep brown on hover, 48px target', () {
      final filled = theme.filledButtonTheme.style!;
      expect(filled.minimumSize!.resolve({})!.height, greaterThanOrEqualTo(44));
      expect(filled.backgroundColor!.resolve({}), KachavaColors.brand);
      expect(filled.backgroundColor!.resolve({WidgetState.hovered}),
          KachavaColors.brandDeep);
    });

    test('inputs: surface fill, ink focus 1.5px, 16px text', () {
      final d = theme.inputDecorationTheme;
      expect(d.fillColor, KachavaColors.surface);
      expect(d.focusedBorder!.borderSide.color, KachavaColors.ink);
      expect(d.focusedBorder!.borderSide.width, 1.5);
      expect(theme.textTheme.bodyLarge!.fontSize, 16);
    });

    test('page transitions are quiet fades (220ms)', () {
      final builders = theme.pageTransitionsTheme.builders.values;
      expect(builders, isNotEmpty);
      for (final b in builders) {
        expect(b, isA<QuietFadeTransitionsBuilder>());
        expect(b.transitionDuration, KachavaTheme.motion);
      }
      expect(KachavaTheme.motion, const Duration(milliseconds: 220));
    });
  });

  testWidgets('status label is a radius-2 rectangle with a line, not a pill',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: theme,
      home: const Scaffold(
        body: StatusChip(status: RequestStatus.confirmed, l10n: L10n(Lang.en)),
      ),
    ));
    final box = tester.widget<Container>(find
        .descendant(
            of: find.byType(StatusChip), matching: find.byType(Container))
        .first);
    final deco = box.decoration! as BoxDecoration;
    expect(deco.borderRadius, _radius2);
    expect(deco.color, KachavaColors.ok.wash);
    expect(deco.border, isNotNull);
  });

  testWidgets('app bar shows the isotype + logotype lockup and EN | ES',
      (tester) async {
    await pumpPortal(tester);
    final bar = find.byType(AppBar);
    final lockup = find.descendant(
        of: bar, matching: find.byKey(const Key('brand-lockup')));
    expect(lockup, findsOneWidget);
    for (final key in ['brand-isotype', 'brand-logotype']) {
      expect(find.descendant(of: lockup, matching: find.byKey(Key(key))),
          findsOneWidget,
          reason: key);
    }
    expect(find.bySemanticsLabel('Kachava Lux'), findsOneWidget);
    for (final key in ['lang-en', 'lang-es', 'guest-refresh-button']) {
      expect(find.descendant(of: bar, matching: find.byKey(Key(key))),
          findsOneWidget,
          reason: key);
    }
    await unmount(tester);
  });

  group('Kachava Lux Brand Assets and meta', () {
    test('pubspec bundles the official Libre fonts, not Zen Kaku/Noto', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec, contains('family: Libre Baskerville'));
      expect(pubspec, contains('family: Libre Franklin'));
      expect(pubspec, isNot(contains('Zen Kaku')));
      expect(pubspec, isNot(contains('Noto Sans')));
      for (final file in [
        'LibreBaskerville-Regular.ttf',
        'LibreBaskerville-Italic.ttf',
        'LibreBaskerville-Bold.ttf',
        'LibreFranklin-VariableFont_wght.ttf',
        'LibreFranklin-Italic-VariableFont_wght.ttf',
      ]) {
        expect(pubspec, contains('assets/fonts/$file'));
        expect(File('assets/fonts/$file').existsSync(), isTrue, reason: file);
      }
    });

    test('brand marks, botanicals and villa hero are bundled, web-sized', () {
      expect(
          File('pubspec.yaml').readAsStringSync(), contains('- assets/brand/'));
      expect(KachavaBrandAssets.all, hasLength(6));
      for (final path in KachavaBrandAssets.all) {
        expect(File(path).existsSync(), isTrue, reason: path);
        expect(File(path).lengthSync(), lessThan(400 * 1024), reason: path);
      }
    });

    test('browser chrome is paper (#F3EFE6)', () {
      final html = File('web/index.html').readAsStringSync();
      expect(html, contains('<meta name="theme-color" content="#F3EFE6">'));
      expect(html, isNot(contains('#F4F2EC')));
      final manifest = File('web/manifest.json').readAsStringSync();
      expect(manifest, contains('"theme_color": "#F3EFE6"'));
      expect(manifest, contains('"background_color": "#F3EFE6"'));
    });

    test('lib sweep: no white, shadows, heavy weights or stray hex', () {
      final banned = RegExp(r'Colors\.white|BoxShadow|FontWeight\.(w600|w700|'
          r'w800|w900|bold)|Color\(0x|BorderRadius\.circular\(\d');
      final hits = <String>[];
      for (final f
          in Directory('lib').listSync(recursive: true).whereType<File>()) {
        if (!f.path.endsWith('.dart') ||
            f.path.endsWith('kachava_colors.dart')) {
          continue;
        }
        for (final (i, line) in f.readAsLinesSync().indexed) {
          if (banned.hasMatch(line)) hits.add('${f.path}:${i + 1}: $line');
        }
      }
      expect(hits, isEmpty);
    });
  });
}
