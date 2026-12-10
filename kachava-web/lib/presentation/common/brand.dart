import 'package:flutter/material.dart';

import '../../core/theme/kachava_brand_assets.dart';
import '../../core/theme/kachava_colors.dart';
import '../../core/theme/kachava_theme.dart';
import '../../domain/catalog.dart';
import 'widgets.dart' show ServicePhoto;

/// Mandala isotype + "KACHAVA LUX" logotype, read as one "Kachava Lux" label.
class BrandLockup extends StatelessWidget {
  const BrandLockup({super.key, this.height = 28});

  /// Isotype height; the logotype is set at half of it.
  final double height;

  /// Width over height of the logotype file.
  static const double _logotypeAspect = 1200 / 129;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    int decode(double width) => ServicePhoto.decodeWidth(width, dpr);
    return Semantics(
      key: const Key('brand-lockup'),
      label: 'Kachava Lux',
      image: true,
      excludeSemantics: true,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Image.asset(KachavaBrandAssets.isotype,
            key: const Key('brand-isotype'),
            height: height,
            cacheWidth: decode(height),
            filterQuality: FilterQuality.medium),
        SizedBox(width: height * 0.4),
        Flexible(
          child: Image.asset(KachavaBrandAssets.logotype,
              key: const Key('brand-logotype'),
              height: height / 2,
              cacheWidth: decode(height / 2 * _logotypeAspect),
              fit: BoxFit.contain,
              filterQuality: FilterQuality.medium),
        ),
      ]),
    );
  }
}

/// Architectural villa photo framed with 4px corners and a champagne rule.
/// [overrideUrl] (resort-set Home hero) wins over the villa's own [photo];
/// with neither, the bundled facade shows. [overlay] paints on top (scrim,
/// welcome title).
class VillaHero extends StatelessWidget {
  const VillaHero({
    super.key,
    required this.label,
    this.photo,
    this.overrideUrl,
    this.aspectRatio = 4,
    this.overlay,
  });

  /// Localized alt text of the photo.
  final String label;

  /// Staff-set villa photo (`stay.villaHero`).
  final CatalogImage? photo;
  final String? overrideUrl;
  final double aspectRatio;
  final Widget? overlay;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      key: const Key('villa-hero'),
      decoration: BoxDecoration(
        color: KachavaColors.wash,
        border: Border.all(color: KachavaColors.lineStrong),
        borderRadius: KachavaTheme.largeBorderRadius,
      ),
      child: ClipRRect(
        borderRadius: KachavaTheme.largeBorderRadius,
        child: AspectRatio(
          aspectRatio: aspectRatio,
          child: LayoutBuilder(
            builder: (context, box) => Stack(fit: StackFit.expand, children: [
              // The photo is its own image node; the overlay text reads apart.
              Semantics(
                image: true,
                label: label,
                child: _image(ServicePhoto.decodeWidth(
                    box.maxWidth, MediaQuery.devicePixelRatioOf(context))),
              ),
              if (overlay != null) overlay!,
            ]),
          ),
        ),
      ),
    );
  }
}

extension on VillaHero {
  Widget _image(int cacheWidth) {
    final override = overrideUrl ?? '';
    final url = override.isNotEmpty ? override : photo?.url ?? '';
    Widget facade() => Image.asset(KachavaBrandAssets.villaHero,
        fit: BoxFit.cover,
        alignment: const Alignment(0, -0.1),
        cacheWidth: cacheWidth,
        excludeFromSemantics: true);
    if (url.isEmpty) return facade();
    if (url.startsWith('assets/')) {
      return Image.asset(url,
          fit: BoxFit.cover,
          cacheWidth: cacheWidth,
          excludeFromSemantics: true,
          errorBuilder: (_, __, ___) => facade());
    }
    return Image.network(url,
        fit: BoxFit.cover,
        cacheWidth: cacheWidth,
        excludeFromSemantics: true,
        errorBuilder: (_, __, ___) => facade());
  }
}

/// Quiet beige botanical ornament between sections (decorative only).
class BotanicalDivider extends StatelessWidget {
  const BotanicalDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(children: [
          const Expanded(child: Divider()),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Image.asset(KachavaBrandAssets.botanicalLeaf,
                key: const Key('botanical-divider'),
                height: 16,
                cacheWidth: ServicePhoto.decodeWidth(
                    40, MediaQuery.devicePixelRatioOf(context))),
          ),
          const Expanded(child: Divider()),
        ]),
      ),
    );
  }
}
