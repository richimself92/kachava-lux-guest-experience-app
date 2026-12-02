import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// UPPER_SNAKE enum values sent to the API (e.g. the CONCIERGE department),
/// never shown to people.
bool _wireCode(String text) => RegExp(r'^[A-Z][A-Z0-9_]*$').hasMatch(text);

/// Quoted string literals of every Dart file under lib/core (where the
/// EN/ES user strings live), as "path: text".
List<String> _coreStrings() {
  final literal = RegExp(r"""(['"])((?:(?!\1)[^\n\\]|\\.)*)\1""");
  return [
    for (final f
        in Directory('lib/core').listSync(recursive: true).whereType<File>())
      if (f.path.endsWith('.dart'))
        for (final m in literal.allMatches(f.readAsStringSync()))
          if (!m.group(2)!.startsWith('package:') && !_wireCode(m.group(2)!))
            '${f.path}: ${m.group(2)}',
  ];
}

List<String> _saying(RegExp word) => _coreStrings()
    .where((s) => word.hasMatch(s.substring(s.indexOf(': ') + 2)))
    .toList();

void main() {
  test('accommodations are always Villa, never Room or Habitación', () {
    expect(
        _saying(
            RegExp(r'\b(rooms?|habitaci[oó]n(es)?)\b', caseSensitive: false)),
        isEmpty);
  });

  test('staff is always Resort Host, never Concierge', () {
    expect(_saying(RegExp(r'\b(concierge|conserje)\b', caseSensitive: false)),
        isEmpty);
  });
}
