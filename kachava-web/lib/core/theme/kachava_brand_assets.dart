/// Web-sized copies of the official `Kachava Lux - Brand Assets/` marks,
/// botanicals and the default villa photo (bundled under `assets/brand/`).
abstract final class KachavaBrandAssets {
  /// Mandala isotype, earth brown (`2. Isotype/Isotype 1`).
  static const String isotype = 'assets/brand/kachava-isotype.png';

  /// "KACHAVA LUX" logotype, earth brown (`1. Logotype/1. Principal`).
  static const String logotype = 'assets/brand/kachava-logotype.png';

  /// Isotype + logotype + "Private Residences & Spa" (`3. Composition`).
  static const String composition = 'assets/brand/kachava-composition.png';

  /// Beige botanical motifs (`6. Illustration/2. Beige Illustration`).
  static const String botanicalLeaf = 'assets/brand/kachava-botanical-leaf.png';
  static const String botanicalSun = 'assets/brand/kachava-botanical-sun.png';

  /// Default villa photo (real facade, photo bank KG_101_70) while a stay has no villa photo.
  static const String villaHero = 'assets/brand/kachava-villa-hero.jpg';

  static const List<String> all = [
    isotype,
    logotype,
    composition,
    botanicalLeaf,
    botanicalSun,
    villaHero,
  ];
}
