import '../domain/booking_origin.dart';

/// EN/ES copy of the booking origin (Reservations, stay detail, To assign).
class BookingOriginStrings {
  const BookingOriginStrings(this.isEs);

  final bool isEs;

  String _t(String en, String es) => isEs ? es : en;

  String get origin => _t('Origin', 'Origen');
  String get info => _t(
      'OTA: Expedia, Booking.com… · Website: kachavalux.com engine · '
          'VPO: landing with code KACHAVAVPO · Agency: a marketing agency '
          'source listed in Settings › Cloudbeds · Direct: walk-in, phone, '
          'email or courtesy in Cloudbeds · Manual: created in Kachava.',
      'OTA: Expedia, Booking.com… · Sitio web: motor de kachavalux.com · '
          'VPO: landing con código KACHAVAVPO · Agencia: fuente de agencia '
          'de marketing listada en Settings › Cloudbeds · Directo: walk-in, '
          'teléfono, correo o cortesía en Cloudbeds · Manual: creada en '
          'Kachava.');

  /// Filter option names.
  String channel(BookingChannel c) => switch (c) {
        BookingChannel.ota => 'OTA',
        BookingChannel.website => _t('Website', 'Sitio web'),
        BookingChannel.vpo => 'VPO',
        BookingChannel.agency => _t('Agency', 'Agencia'),
        BookingChannel.direct => _t('Direct', 'Directo'),
        BookingChannel.manual => 'Manual',
      };

  /// List text: "Expedia · OTA", "Walk-In · Direct", "Kachava (manual)".
  String short(BookingOrigin? o) => _format(o, (label, tag) => '$label · $tag');

  /// Detail text: "Expedia (OTA)", "Walk-In (Direct)", "Kachava (manual)".
  String detail(BookingOrigin? o) =>
      _format(o, (label, tag) => '$label ($tag)');

  /// Inbox "Source": the origin text, else Cloudbeds `sourceName`, else "—".
  String source(BookingOrigin? o, String? sourceName) =>
      o != null ? short(o) : (sourceName ?? '—');

  String _format(BookingOrigin? o, String Function(String, String) tagged) {
    if (o == null) return '—';
    final label = o.label.isNotEmpty ? o.label : _defaultLabel(o.channel);
    return switch (o.channel) {
      BookingChannel.ota ||
      BookingChannel.agency ||
      BookingChannel.direct =>
        label.isEmpty ? channel(o.channel) : tagged(label, channel(o.channel)),
      BookingChannel.manual => '$label (manual)',
      BookingChannel.website || BookingChannel.vpo => label,
    };
  }

  static String _defaultLabel(BookingChannel c) => switch (c) {
        BookingChannel.website => 'kachavalux.com',
        BookingChannel.vpo => 'Landing VPO',
        BookingChannel.manual => 'Kachava',
        BookingChannel.ota ||
        BookingChannel.agency ||
        BookingChannel.direct =>
          '',
      };
}
