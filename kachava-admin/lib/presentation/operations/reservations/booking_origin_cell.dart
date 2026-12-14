import 'package:flutter/material.dart';

import '../../../core/booking_origin_strings.dart';
import '../../../core/theme/kachava_tokens.dart';
import '../../../domain/booking_origin.dart';
import '../../components/components.dart';

/// Table cell: a small muted channel icon and the compact origin text
/// ("Expedia · OTA"). Without an origin, [fallback] (or "—") and no icon.
class BookingOriginCell extends StatelessWidget {
  const BookingOriginCell({
    super.key,
    required this.origin,
    required this.isEs,
    this.fallback,
  });

  final BookingOrigin? origin;
  final bool isEs;

  /// Shown when [origin] is `null` (Cloudbeds `sourceName` in the inbox).
  final String? fallback;

  static IconData icon(BookingChannel channel) => switch (channel) {
        BookingChannel.ota => Icons.travel_explore,
        BookingChannel.website => Icons.language,
        BookingChannel.vpo => Icons.local_offer_outlined,
        BookingChannel.agency => Icons.campaign_outlined,
        BookingChannel.direct => Icons.storefront_outlined,
        BookingChannel.manual => Icons.edit_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final o = origin;
    final text = BookingOriginStrings(isEs).source(o, fallback);
    if (o == null) return TruncatedText(text);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon(o.channel), size: 16, color: KachavaTokens.muted),
      const SizedBox(width: KachavaTokens.space2),
      Flexible(child: TruncatedText(text)),
    ]);
  }
}
