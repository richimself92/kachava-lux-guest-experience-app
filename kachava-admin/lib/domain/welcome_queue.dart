import 'json_read.dart';
import 'office_hours.dart';
import 'stay_package.dart';

/// What a stay of the queue needs (server wire values).
enum WelcomeQueueState {
  toApprove('TO_APPROVE'),
  unconfirmed('UNCONFIRMED'),
  linkChanged('LINK_CHANGED'),
  askContact('ASK_CONTACT'),
  waitingGuest('WAITING_GUEST'),
  noEmail('NO_EMAIL');

  const WelcomeQueueState(this.wire);

  final String wire;

  /// An unknown state still needs a person: they see why in the dialog.
  static WelcomeQueueState parse(String wire) =>
      values.where((s) => s.wire == wire).firstOrNull ?? toApprove;
}

/// A stay whose welcome email still needs something.
class WelcomeQueueRow {
  const WelcomeQueueRow({
    required this.stayId,
    required this.guestName,
    required this.villaName,
    required this.checkIn,
    required this.checkOut,
    required this.source,
    required this.state,
    this.notConfirmed = false,
  });

  factory WelcomeQueueRow.fromJson(Map<String, dynamic> json) =>
      WelcomeQueueRow(
        stayId: JsonRead.requireId(json, 'stayId'),
        guestName: JsonRead.text(json, 'guestName'),
        villaName: JsonRead.text(json, 'villaName'),
        checkIn: JsonRead.text(json, 'checkIn'),
        checkOut: JsonRead.text(json, 'checkOut'),
        source: StaySource.fromJson(json['source']),
        state: WelcomeQueueState.parse(JsonRead.text(json, 'state')),
        notConfirmed: json['notConfirmed'] == true,
      );

  final String stayId;
  final String guestName;
  final String villaName;

  /// Calendar days `YYYY-MM-DD`; empty when unknown.
  final String checkIn;
  final String checkOut;
  final StaySource source;
  final WelcomeQueueState state;

  /// Cloudbeds has not confirmed the booking: a warning, never a block.
  final bool notConfirmed;
}

/// `GET /admin/welcome-emails`: every pending stay, by check-in.
class WelcomeQueue {
  const WelcomeQueue({required this.officeHours, required this.rows});

  /// No `rows` list is an error, never "nothing to do".
  factory WelcomeQueue.fromJson(Map<String, dynamic> json) {
    if (json['rows'] is! List) {
      throw const FormatException('Welcome emails without "rows".');
    }
    return WelcomeQueue(
      officeHours: OfficeHours.tryParse(json['officeHours']),
      rows: [
        for (final r in JsonRead.objects(json, 'rows'))
          WelcomeQueueRow.fromJson(r),
      ],
    );
  }

  /// `null` while the resort has no time zone.
  final OfficeHours? officeHours;
  final List<WelcomeQueueRow> rows;
}
