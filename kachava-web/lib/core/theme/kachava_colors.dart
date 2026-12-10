import 'package:flutter/material.dart';

/// Text, quiet background and hairline of one status label.
@immutable
class StatusTone {
  const StatusTone(this.text, this.wash, this.line);
  final Color text;
  final Color wash;
  final Color line;
}

/// Kachava Lux brand tokens (`Kachava Lux - Brand Assets/4. Color Palette`),
/// shared with the admin Command Center.
///
/// Contrast (WCAG): ink 13.3 / muted 5.8 / brand 5.8 on paper; ink 14.4 /
/// muted 6.3 / brand 6.3 on surface; ink 12.3 / muted 5.3 / brand 5.4 on wash;
/// onBrand 6.3 on brand and 9.2 on brandDeep. [olive], [gold] and
/// [goldEditorial] are below 4.5:1, so they are decorative only (rules,
/// ornaments), never text. [lineStrong] is a 1px champagne border; focus is
/// shown in [ink] at 1.5px.
abstract final class KachavaColors {
  // Neutrals: ivory paper and warm ink.
  static const Color paper = Color(0xFFF3EFE6);
  static const Color surface = Color(0xFFFAF8F4);
  static const Color wash = Color(0xFFECE6DA);
  static const Color ink = Color(0xFF2C241B);
  static const Color muted = Color(0xFF6A5A46);
  static const Color faint = Color(0xFFA69A85);
  static const Color line = Color(0xFFDDD4C3);
  static const Color lineStrong = Color(0xFFC7B79E);

  // Primary earth brown.
  static const Color brand = Color(0xFF705836);
  static const Color primary = brand;
  static const Color brandDeep = Color(0xFF51412C);
  static const Color onBrand = surface;

  // Decorative accents (never text, never green).
  static const Color olive = Color(0xFFA49B70);
  static const Color gold = Color(0xFFAD7800);
  static const Color goldEditorial = Color(0xFFAC8952);
  static const List<Color> decorativeAccents = [olive, gold, goldEditorial];

  // Warm cinematic scrim over the Home villa hero (top → bottom).
  static const Color heroScrimTop = Color(0x40251B16);
  static const Color heroScrimBottom = Color(0x8023170E);

  // Welcome photographs: clear at the top, deep under the title so surface
  // text keeps AA on any photo; the dialog barrier dims Home behind it.
  static const Color photoScrimClear = Color(0x0023170E);
  static const Color photoScrimDeep = Color(0xCC23170E);
  static const Color dialogBarrier = Color(0x8C23170E);

  // Status colours carry meaning only (text / wash / line).
  static const Color pendingText = Color(0xFF8F611A);
  static const Color pendingWash = Color(0xFFF3EBD9);
  static const Color pendingLine = Color(0xFFE2D2AE);
  static const StatusTone pending =
      StatusTone(pendingText, pendingWash, pendingLine);

  static const Color infoText = Color(0xFF3F5A7A);
  static const Color infoWash = Color(0xFFE6EBF1);
  static const Color infoLine = Color(0xFFC9D3DF);
  static const StatusTone info = StatusTone(infoText, infoWash, infoLine);

  static const Color okText = Color(0xFF4F6B3A);
  static const Color okWash = Color(0xFFE8EDE1);
  static const Color okLine = Color(0xFFCDD8C1);
  static const StatusTone ok = StatusTone(okText, okWash, okLine);

  static const Color dangerText = Color(0xFFA8322D);
  static const Color dangerWash = Color(0xFFF5E3E1);
  static const Color dangerLine = Color(0xFFE6C3BF);
  static const StatusTone danger =
      StatusTone(dangerText, dangerWash, dangerLine);

  static const List<StatusTone> statuses = [pending, info, ok, danger];
}
