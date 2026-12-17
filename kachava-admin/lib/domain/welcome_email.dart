import 'json_read.dart';
import 'office_hours.dart';
import 'welcome_queue.dart';

export 'office_hours.dart';
export 'welcome_queue.dart';

/// State of the last welcome email of a stay (server wire values).
enum WelcomeEmailStatus {
  sending('SENDING'),
  sent('SENT'),
  failed('FAILED'),
  unconfirmed('UNCONFIRMED');

  const WelcomeEmailStatus(this.wire);

  final String wire;

  /// An unknown status is "unconfirmed": never a false "sent" or "failed".
  static WelcomeEmailStatus parse(String wire) =>
      values.where((s) => s.wire == wire).firstOrNull ?? unconfirmed;
}

/// `welcomeEmail` of `GET /admin/stays/:id`: the last attempt.
class WelcomeEmailRecord {
  const WelcomeEmailRecord({
    required this.status,
    required this.to,
    required this.language,
    required this.by,
    required this.at,
    required this.linkOutdated,
  });

  /// `null` when no welcome email was ever sent.
  static WelcomeEmailRecord? tryParse(Object? value) {
    if (value is! Map) return null;
    final json = Map<String, dynamic>.from(value);
    return WelcomeEmailRecord(
      status: WelcomeEmailStatus.parse(JsonRead.text(json, 'status')),
      to: JsonRead.text(json, 'to'),
      language: JsonRead.text(json, 'language'),
      by: JsonRead.text(json, 'by'),
      at: DateTime.tryParse(JsonRead.text(json, 'at'))?.toUtc(),
      linkOutdated: JsonRead.flag(json, 'linkOutdated'),
    );
  }

  final WelcomeEmailStatus status;
  final String to;
  final String language;
  final String by;
  final DateTime? at;

  /// The guest link was regenerated after this email.
  final bool linkOutdated;

  /// It reached, or may have reached, the guest: sending again is a resend.
  bool get mayBeDelivered =>
      status == WelcomeEmailStatus.sent ||
      status == WelcomeEmailStatus.unconfirmed;
}

/// What staff noted about the welcome of a stay, besides sending it.
enum WelcomeMarkKind {
  /// Staff copied the OTA message and wait for the guest's contact details.
  contactRequested('CONTACT_REQUESTED'),

  /// Welcomed some other way: out of the queue.
  handled('HANDLED');

  const WelcomeMarkKind(this.wire);

  final String wire;
}

/// `welcomeMark` of `GET /admin/stays/:id` (staff only).
class WelcomeMark {
  const WelcomeMark({required this.kind, required this.by, required this.at});

  /// `null` when there is none (or one this app does not know).
  static WelcomeMark? tryParse(Object? value) {
    if (value is! Map) return null;
    final json = Map<String, dynamic>.from(value);
    final wire = JsonRead.text(json, 'mark');
    final kind =
        WelcomeMarkKind.values.where((k) => k.wire == wire).firstOrNull;
    if (kind == null) return null;
    return WelcomeMark(
      kind: kind,
      by: JsonRead.text(json, 'by'),
      at: DateTime.tryParse(JsonRead.text(json, 'at'))?.toUtc(),
    );
  }

  final WelcomeMarkKind kind;
  final String by;
  final DateTime? at;
}

/// How the greeting addresses the guest; no title = the full name.
enum GuestTitle {
  mr('MR'),
  mrs('MRS'),
  ms('MS');

  const GuestTitle(this.wire);

  final String wire;

  /// Spanish greets Mrs and Ms alike ("Sra."), so it offers only one.
  static List<GuestTitle> forLanguage(String language) =>
      language == 'es' ? const [mr, mrs] : values;
}

/// What staff choose for the welcome email.
class WelcomeDraft {
  const WelcomeDraft({
    this.language,
    this.title,
    this.addressName = '',
    this.otaLetter,
  });

  /// `en` or `es`; `null` lets the server suggest one.
  final String? language;
  final GuestTitle? title;
  final String addressName;

  /// The server default too: an OTA message goes without a link.
  static const String defaultOtaLetter = '04';

  /// OTA stays: `03` carries the guest link, `04` does not.
  final String? otaLetter;

  WelcomeDraft withLanguage(String value) => WelcomeDraft(
      language: value,
      title: value == 'es' && title == GuestTitle.ms ? GuestTitle.mrs : title,
      addressName: addressName,
      otaLetter: otaLetter);

  WelcomeDraft withTitle(GuestTitle? value) => WelcomeDraft(
      language: language,
      title: value,
      addressName: addressName,
      otaLetter: otaLetter);

  WelcomeDraft withAddressName(String value) => WelcomeDraft(
      language: language,
      title: title,
      addressName: value,
      otaLetter: otaLetter);

  WelcomeDraft withOtaLetter(String value) => WelcomeDraft(
      language: language,
      title: title,
      addressName: addressName,
      otaLetter: value);

  Map<String, dynamic> toJson() => {
        if (language != null) 'language': language,
        'title': title?.wire,
        if (addressName.trim().isNotEmpty) 'addressName': addressName.trim(),
        if (otaLetter != null) 'otaLetter': otaLetter,
      };
}

/// OTA guests are written to in Cloudbeds: staff copy the message.
enum WelcomeChannel {
  email('EMAIL'),
  otaMessage('OTA_MESSAGE');

  const WelcomeChannel(this.wire);

  final String wire;
}

/// Why the server would refuse to send.
enum WelcomeBlocker {
  otaStay('OTA_STAY'),
  stayClosed('STAY_CLOSED'),
  noEmail('NO_EMAIL');

  const WelcomeBlocker(this.wire);

  final String wire;
}

/// `POST /admin/stays/:id/welcome-email/preview` (sends nothing).
class WelcomePreview {
  const WelcomePreview({
    required this.channel,
    required this.to,
    required this.subject,
    required this.html,
    required this.text,
    required this.configured,
    required this.blocker,
    this.language,
    this.officeHours,
    this.notConfirmed = false,
  });

  /// Unknown values and an empty body are errors: staff must see exactly
  /// what would be sent.
  factory WelcomePreview.fromJson(Map<String, dynamic> json) {
    final channel = JsonRead.text(json, 'channel');
    final blocker = JsonRead.textOrNull(json, 'blocker');
    final preview = WelcomePreview(
      channel: WelcomeChannel.values.firstWhere((c) => c.wire == channel,
          orElse: () => throw const FormatException('Unknown channel')),
      to: JsonRead.text(json, 'to'),
      subject: JsonRead.text(json, 'subject'),
      html: JsonRead.text(json, 'html'),
      text: JsonRead.text(json, 'text'),
      configured: JsonRead.flag(json, 'configured'),
      blocker: blocker == null
          ? null
          : WelcomeBlocker.values.firstWhere((b) => b.wire == blocker,
              orElse: () => throw const FormatException('Unknown blocker')),
      language: JsonRead.textOrNull(json, 'language'),
      officeHours: OfficeHours.tryParse(json['officeHours']),
      notConfirmed: json['notConfirmed'] == true,
    );
    if ((preview.isOta ? preview.text : preview.html).isEmpty) {
      throw const FormatException('Welcome email preview without content');
    }
    return preview;
  }

  final WelcomeChannel channel;
  final String to;

  /// Email only.
  final String subject;
  final String html;

  /// OTA only.
  final String text;

  /// Whether the server can send email at all.
  final bool configured;
  final WelcomeBlocker? blocker;

  /// The language used (the suggestion when none was asked for).
  final String? language;

  /// `null` while the resort has no time zone.
  final OfficeHours? officeHours;

  /// Cloudbeds has not confirmed the booking: a warning, never a block.
  final bool notConfirmed;

  bool get isOta => channel == WelcomeChannel.otaMessage;
  bool get canSend => !isOta && configured && blocker == null;
}

/// Why a send did not end as "sent".
enum WelcomeSendFailure {
  /// Already sent or being sent, or the guest's address changed.
  conflict,
  blocked,

  /// The mail service refused it: nothing was sent.
  rejected,
  notConfigured,

  /// Refused before reaching the mail service: nothing was sent.
  notSent,

  /// Nobody knows: it may have been sent.
  unconfirmed,
}

class WelcomeSendException implements Exception {
  const WelcomeSendException(this.failure);

  final WelcomeSendFailure failure;

  @override
  String toString() => 'WelcomeSendException(${failure.name})';
}

/// The guest's welcome email (ADR-016): previewed, then sent by staff.
abstract interface class WelcomeEmailPort {
  Future<WelcomePreview> previewWelcomeEmail(String stayId, WelcomeDraft draft);

  /// Resolves only when the server confirms SENT; otherwise throws a
  /// [WelcomeSendException]. [to] is the previewed address.
  Future<WelcomeEmailRecord> sendWelcomeEmail(String stayId, WelcomeDraft draft,
      {required String to, bool resend = false});

  /// Sets the mark, or clears it when [kind] is `null`; answers the stored one.
  Future<WelcomeMark?> markWelcome(String stayId, WelcomeMarkKind? kind);

  /// Arrivals whose welcome email still needs something.
  Future<WelcomeQueue> welcomeQueue();
}
