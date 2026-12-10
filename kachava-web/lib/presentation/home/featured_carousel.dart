import 'package:flutter/material.dart';

import '../../application/portal_controller.dart';
import '../../core/i18n/home_l10n.dart';
import '../../core/platform/link_opener.dart';
import '../../core/theme/kachava_colors.dart';
import '../../core/theme/kachava_theme.dart';
import '../../domain/portal_content.dart';
import '../common/widgets.dart' show ServicePhoto;
import '../services/service_detail.dart';

/// "Featured" horizontal snap cards (16:9 photo, serif title). A card opens
/// its catalog service in the detail sheet, or its external page.
class FeaturedCarousel extends StatelessWidget {
  const FeaturedCarousel({
    super.key,
    required this.controller,
    required this.slides,
    required this.links,
  });

  final PortalController controller;
  final List<FeaturedSlide> slides;
  final LinkOpener links;

  static const double _fraction = 0.86;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(controller.l10n.featured, style: KachavaTheme.display(20)),
        const SizedBox(height: 12),
        LayoutBuilder(builder: (context, box) {
          final cardWidth = box.maxWidth * _fraction;
          return SizedBox(
            height: cardWidth * 9 / 16 + 72,
            child: PageView.builder(
              key: const Key('featured-carousel'),
              controller: PageController(viewportFraction: _fraction),
              padEnds: false,
              itemCount: slides.length,
              itemBuilder: (context, i) => Padding(
                padding: const EdgeInsets.only(right: 12),
                child: _card(context, slides[i], cardWidth),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _card(BuildContext context, FeaturedSlide slide, double width) {
    final l10n = controller.l10n;
    final subtitle = l10n.text(slide.subtitle);
    return Semantics(
      button: true,
      child: InkWell(
        key: Key('featured-slide-${slide.id}'),
        onTap: () => _open(context, slide),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(color: KachavaColors.lineStrong),
              borderRadius: KachavaTheme.largeBorderRadius,
            ),
            child: ClipRRect(
              borderRadius: KachavaTheme.largeBorderRadius,
              child: AspectRatio(
                  aspectRatio: 16 / 9, child: _image(context, slide, width)),
            ),
          ),
          const SizedBox(height: 8),
          Text(l10n.text(slide.title),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: KachavaTheme.display(17)),
          if (subtitle.isNotEmpty)
            Text(subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    const TextStyle(fontSize: 14, color: KachavaColors.muted)),
        ]),
      ),
    );
  }

  Widget _image(BuildContext context, FeaturedSlide slide, double width) {
    final cache =
        ServicePhoto.decodeWidth(width, MediaQuery.devicePixelRatioOf(context));
    Widget blank(BuildContext _, Object __, StackTrace? ___) =>
        const ColoredBox(color: KachavaColors.wash);
    return slide.isBundledAsset
        ? Image.asset(slide.imageUrl,
            fit: BoxFit.cover, cacheWidth: cache, errorBuilder: blank)
        : Image.network(slide.imageUrl,
            fit: BoxFit.cover, cacheWidth: cache, errorBuilder: blank);
  }

  void _open(BuildContext context, FeaturedSlide slide) {
    final id = slide.targetServiceId;
    final service = controller.catalog.where((s) => s.id == id).firstOrNull;
    if (service != null) {
      showServiceDetail(context, controller, service);
      return;
    }
    final url = Uri.tryParse(slide.externalUrl ?? '');
    if (url != null && url.hasScheme) links.open(url);
  }
}
