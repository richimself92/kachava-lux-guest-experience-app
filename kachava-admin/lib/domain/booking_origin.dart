import 'json_read.dart';

/// Where a reservation was booked (`origin.channel` on the wire).
enum BookingChannel {
  /// An online travel agency (Expedia, Booking.com…).
  ota('OTA'),

  /// The www.kachavalux.com booking engine.
  website('WEBSITE'),

  /// The VPO landing (promo code `KACHAVAVPO`).
  vpo('VPO'),

  /// A marketing agency: a Cloudbeds source listed in Settings › Cloudbeds.
  agency('AGENCY'),

  /// A direct Cloudbeds source (Walk-In, Phone, Email, Courtesy).
  direct('DIRECT'),

  /// Created by hand in Kachava, no Cloudbeds link.
  manual('MANUAL');

  const BookingChannel(this.wire);

  final String wire;

  /// `null` for unknown or missing values (never throws).
  static BookingChannel? tryParse(Object? raw) =>
      values.where((c) => c.wire == raw).firstOrNull;
}

/// `origin: {channel, label}` of a stay or a Cloudbeds reservation;
/// [label] is the OTA / source name ("Expedia", "Walk-In").
class BookingOrigin {
  const BookingOrigin(this.channel, this.label);

  /// `null` when [raw] is not an object or the channel is unknown.
  static BookingOrigin? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final json = Map<String, dynamic>.from(raw);
    final channel = BookingChannel.tryParse(json['channel']);
    if (channel == null) return null;
    return BookingOrigin(channel, JsonRead.text(json, 'label'));
  }

  final BookingChannel channel;
  final String label;
}
