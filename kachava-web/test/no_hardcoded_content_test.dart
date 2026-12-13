import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_guest_portal/core/i18n/l10n.dart';
import 'package:kachava_guest_portal/core/theme/kachava_colors.dart';
import 'package:kachava_guest_portal/core/theme/kachava_theme.dart';
import 'package:kachava_guest_portal/domain/catalog.dart';

/// Every Dart source under lib/ (production code only).
Map<String, String> _sources() => {
      for (final f
          in Directory('lib').listSync(recursive: true).whereType<File>())
        if (f.path.endsWith('.dart')) f.path: f.readAsStringSync(),
    };

/// Every visible string file (EN/ES): the shared L10n and the Home strings.
String _l10nSources() => [
      'lib/core/i18n/l10n.dart',
      'lib/core/i18n/home_l10n.dart',
    ].map((p) => File(p).readAsStringSync()).join('\n');

double _luminance(Color c) {
  double ch(double v) =>
      v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double _contrast(Color a, Color b) {
  final x = _luminance(a), y = _luminance(b);
  return (max(x, y) + 0.05) / (min(x, y) + 0.05);
}

void main() {
  test('no hardcoded services, places, phones or demo guests in lib/', () {
    final banned = RegExp(
      r'yacht|cenote|tulum|philosophy|lux bar|breakfast|massage|cocktail|catamaran|'
      r'villa 10\d|ceiba|miller|550e8400|\+52|whatsapp|demo|'
      // Villa categories come from the backend (Cloudbeds inventory).
      r"k['’´]?uhul|n[aá]ay|ka['’´]an\b|divine|heaven",
      caseSensitive: false,
    );
    final hits = <String>[];
    _sources().forEach((path, code) {
      for (final (i, line) in code.split('\n').indexed) {
        if (banned.hasMatch(line)) hits.add('$path:${i + 1}: ${line.trim()}');
      }
    });
    expect(hits, isEmpty);
  });

  test('no fake success: every "copied" toast follows a real Clipboard call',
      () {
    _sources().forEach((path, code) {
      if (path.contains('presentation') && code.contains('wifiCopied')) {
        expect(code, contains('Clipboard.setData'), reason: path);
      }
    });
  });

  test('visible wording says Resort Host, never Concierge', () {
    final l10n = _l10nSources();
    expect(RegExp(r"'[^']*Concierge[^']*'").hasMatch(l10n), isFalse);
  });

  test('accommodations are always Villa, never Room or Habitación', () {
    final l10n = _l10nSources();
    final room = RegExp(
        r"""(['"])[^'"\n]*\b(rooms?|habitaci[oó]n(es)?)\b"""
        r"""[^'"\n]*\1""",
        caseSensitive: false);
    final hits = room.allMatches(l10n).map((m) => m.group(0)).toList();
    expect(hits, isEmpty);
    expect(
        l10n, contains(RegExp(r"'[^'\n]*\bvillas?\b", caseSensitive: false)));
  });

  test('missing Spanish shows "Translation pending", never auto-translated',
      () {
    expect(const L10n(Lang.es).text(const LocalizedText(en: 'Pool')),
        'Traducción pendiente');
    expect(const L10n(Lang.en).text(const LocalizedText(en: 'Pool')), 'Pool');
  });

  test('text styles are >= 14px and AA on paper and surface', () {
    final theme = KachavaTheme.buildTheme().textTheme;
    final styles = [
      theme.headlineMedium,
      theme.titleLarge,
      theme.titleMedium,
      theme.bodyLarge,
      theme.bodyMedium,
      theme.bodySmall,
      theme.labelLarge,
      theme.labelMedium,
      theme.labelSmall,
    ];
    for (final s in styles) {
      expect(s!.fontSize, greaterThanOrEqualTo(14));
      for (final bg in [KachavaColors.paper, KachavaColors.surface]) {
        expect(_contrast(s.color!, bg), greaterThanOrEqualTo(4.5),
            reason: '${s.color}');
      }
    }
    expect(theme.bodyLarge!.fontSize, 16);
  });

  // Body text stays >= 14px; only the uppercase klLabel goes down to 12px.
  test('no text style in lib/ is smaller than 12px', () {
    final small = RegExp(r'fontSize:\s*(\d+(\.\d+)?)');
    _sources().forEach((path, code) {
      for (final m in small.allMatches(code)) {
        expect(double.parse(m.group(1)!), greaterThanOrEqualTo(12),
            reason: path);
      }
    });
  });
}
