import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_guest_portal/core/i18n/home_l10n.dart';
import 'package:kachava_guest_portal/core/i18n/l10n.dart';

void main() {
  const en = L10n(Lang.en);
  const es = L10n(Lang.es);

  group('12-hour times (never 24-hour "military" time)', () {
    test('HH:mm wire times read as h:mm AM/PM in both languages', () {
      for (final l10n in [en, es]) {
        expect(l10n.time('00:00'), '12:00 AM');
        expect(l10n.time('00:30'), '12:30 AM');
        expect(l10n.time('07:05'), '7:05 AM');
        expect(l10n.time('12:00'), '12:00 PM');
        expect(l10n.time('15:00'), '3:00 PM');
        expect(l10n.time('23:45'), '11:45 PM');
      }
    });

    test('anything that is not HH:mm is shown as given', () {
      expect(en.time(''), '');
      expect(en.time('soon'), 'soon');
    });

    test('wall clock times and stay times use the same format', () {
      expect(en.clock(DateTime.utc(2026, 12, 3, 0, 0)), '12:00 AM');
      expect(es.clock(DateTime.utc(2026, 12, 3, 22, 0)), '10:00 PM');
      expect(es.stayTime('15:00'), '3:00 PM');
      expect(
          en.pickupLabel(DateTime.utc(2026, 12, 3, 22), DateTime.utc(2026, 12, 4)),
          startsWith('10:00 PM · '));
    });
  });
}
