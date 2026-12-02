import 'package:flutter/material.dart';

import '../../core/i18n/home_l10n.dart';
import '../../core/i18n/l10n.dart';
import '../../core/theme/kachava_brand_assets.dart';
import '../../core/theme/kachava_colors.dart';
import '../../core/theme/kachava_theme.dart';
import '../../domain/stay.dart';
import '../common/brand.dart';
import '../common/widgets.dart' show ServicePhoto;

/// Architectural villa hero: the resort hero (or villa photo, or bundled
/// facade) under a warm cinematic scrim, a quiet gold mandala and the
/// configured welcome title in Libre Baskerville; highlights below.
class VillaHeroCard extends StatelessWidget {
  const VillaHeroCard({super.key, required this.stay, required this.l10n});

  final GuestStay stay;
  final L10n l10n;

  @override
  Widget build(BuildContext context) {
    final photo = stay.villaHero;
    final alt = photo == null || photo.alt.isEmpty
        ? l10n.villaHeroAlt
        : l10n.text(photo.alt);
    final highlights =
        stay.villaHighlights.isEmpty ? '' : l10n.text(stay.villaHighlights);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VillaHero(
          label: alt,
          photo: photo,
          overrideUrl: stay.portal.heroImageUrl,
          aspectRatio: 16 / 10,
          overlay: _overlay(context),
        ),
        if (highlights.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(highlights,
                key: const Key('villa-highlights'),
                style: Theme.of(context).textTheme.bodySmall),
          ),
      ],
    );
  }

  Widget _overlay(BuildContext context) {
    final portal = stay.portal;
    final title = portal.welcomeTitle.isEmpty
        ? l10n.welcomeFallback
        : l10n.text(portal.welcomeTitle);
    final subtitle = l10n.text(portal.welcomeSubtitle);
    return Stack(fit: StackFit.expand, children: [
      const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [KachavaColors.heroScrimTop, KachavaColors.heroScrimBottom],
          ),
        ),
      ),
      Positioned(top: 14, right: 14, child: _mandala(context)),
      Positioned(
        left: 20,
        right: 20,
        bottom: 18,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: KachavaTheme.display(26, color: KachavaColors.onBrand)),
            if (subtitle.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 15, color: KachavaColors.onBrand)),
              ),
          ],
        ),
      ),
    ]);
  }

  /// Decorative gold isotype watermark (never read by screen readers).
  Widget _mandala(BuildContext context) => ExcludeSemantics(
        child: Opacity(
          opacity: 0.55,
          child: Image.asset(KachavaBrandAssets.isotype,
              key: const Key('hero-mandala'),
              height: 40,
              color: KachavaColors.goldEditorial,
              colorBlendMode: BlendMode.srcIn,
              cacheWidth: ServicePhoto.decodeWidth(
                  40, MediaQuery.devicePixelRatioOf(context))),
        ),
      );
}
