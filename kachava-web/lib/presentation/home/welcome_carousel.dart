import 'package:flutter/material.dart';

import '../../core/i18n/l10n.dart';
import '../../core/theme/kachava_colors.dart';
import '../../core/theme/kachava_theme.dart';
import '../../domain/portal_content.dart';
import '../common/widgets.dart' show ServicePhoto;

/// The welcome's photographs: one service per page, swipeable, framed 4:5 on
/// phones and 16:10 wider, the service title set over a warm scrim.
class WelcomeCarousel extends StatelessWidget {
  const WelcomeCarousel({
    super.key,
    required this.slides,
    required this.l10n,
    required this.controller,
    required this.onPage,
    required this.aspectRatio,
  });

  final List<FeaturedSlide> slides;
  final L10n l10n;
  final PageController controller;
  final ValueChanged<int> onPage;
  final double aspectRatio;

  /// Bottom scrim: deep enough for surface text to keep AA on any photo.
  static const _scrim = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: [0.45, 1],
    colors: [KachavaColors.photoScrimClear, KachavaColors.photoScrimDeep],
  );

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: aspectRatio,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: KachavaColors.lineStrong),
          borderRadius: KachavaTheme.largeBorderRadius,
        ),
        child: ClipRRect(
          borderRadius: KachavaTheme.largeBorderRadius,
          child: LayoutBuilder(
            builder: (context, box) => PageView.builder(
              key: const Key('welcome-carousel'),
              controller: controller,
              onPageChanged: onPage,
              itemCount: slides.length,
              itemBuilder: (context, i) =>
                  _page(context, slides[i], box.maxWidth),
            ),
          ),
        ),
      ),
    );
  }

  Widget _page(BuildContext context, FeaturedSlide slide, double width) {
    return Stack(fit: StackFit.expand, children: [
      ColoredBox(
        color: KachavaColors.wash,
        child: _photo(context, slide, width),
      ),
      const DecoratedBox(decoration: BoxDecoration(gradient: _scrim)),
      Positioned(left: 20, right: 20, bottom: 18, child: _caption(slide)),
    ]);
  }

  Widget _caption(FeaturedSlide slide) {
    final caption = l10n.text(slide.subtitle);
    return Column(
      key: Key('welcome-slide-${slide.id}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(l10n.text(slide.title),
            style: KachavaTheme.display(22, color: KachavaColors.surface)),
        if (caption.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(caption,
              style: const TextStyle(
                  fontSize: 15, height: 1.45, color: KachavaColors.surface)),
        ],
      ],
    );
  }

  Widget _photo(BuildContext context, FeaturedSlide slide, double width) {
    final cache =
        ServicePhoto.decodeWidth(width, MediaQuery.devicePixelRatioOf(context));
    return Image(
      image: ResizeImage.resizeIfNeeded(cache, null, welcomeImage(slide)),
      fit: BoxFit.cover,
      alignment: Alignment.center,
      semanticLabel: l10n.text(slide.title),
      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
    );
  }
}

/// The slide's photo source: a bundled asset or a public URL.
ImageProvider welcomeImage(FeaturedSlide slide) => slide.isBundledAsset
    ? AssetImage(slide.imageUrl)
    : NetworkImage(slide.imageUrl) as ImageProvider;
