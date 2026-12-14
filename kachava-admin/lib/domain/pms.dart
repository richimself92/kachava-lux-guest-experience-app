import 'booking_origin.dart';
import 'json_read.dart';
import 'list_query.dart';
import 'paged_result.dart';

DateTime? _instant(Map<String, dynamic> json, String key) =>
    DateTime.tryParse(JsonRead.text(json, key))?.toUtc();

/// Counts of one Cloudbeds sync (`POST /admin/pms/sync`,
/// `settings.pms.lastSyncSummary`).
class PmsSyncSummary {
  const PmsSyncSummary({
    this.fetched = 0,
    this.newPending = 0,
    this.updated = 0,
    this.cancelled = 0,
    this.conflicts = 0,
    this.dismissed = 0,
    this.lastSyncAt,
  });

  factory PmsSyncSummary.fromJson(Map<String, dynamic> json) {
    int n(String key) => JsonRead.intOrNull(json, key) ?? 0;
    return PmsSyncSummary(
      fetched: n('fetched'),
      newPending: n('newPending'),
      updated: n('updated'),
      cancelled: n('cancelled'),
      conflicts: n('conflicts'),
      dismissed: n('dismissed'),
      lastSyncAt: _instant(json, 'lastSyncAt'),
    );
  }

  final int fetched;
  final int newPending;
  final int updated;
  final int cancelled;
  final int conflicts;
  final int dismissed;
  final DateTime? lastSyncAt;
}

/// `settings.pms.vpoRule`: a Cloudbeds booking is VPO when a room's rate
/// plan name or promo code is listed; empty lists = nothing is VPO. The
/// server trims, de-duplicates and upper-cases promo codes.
class VpoRule {
  const VpoRule({this.ratePlanNames = const [], this.promoCodes = const []});

  factory VpoRule.fromJson(Map<String, dynamic> json) => VpoRule(
        ratePlanNames: JsonRead.strings(json, 'ratePlanNames'),
        promoCodes: JsonRead.strings(json, 'promoCodes'),
      );

  /// Server limit per list.
  static const int maxEntries = 20;

  final List<String> ratePlanNames;
  final List<String> promoCodes;

  bool get isEmpty => ratePlanNames.isEmpty && promoCodes.isEmpty;

  /// One trimmed, non-blank entry per line of [raw].
  static List<String> lines(String raw) => [
        for (final line in raw.split('\n'))
          if (line.trim().isNotEmpty) line.trim()
      ];

  Map<String, dynamic> toJson() =>
      {'ratePlanNames': ratePlanNames, 'promoCodes': promoCodes};
}

/// `settings.pms.agencyRule`: a Cloudbeds booking comes from a marketing
/// agency when its source name is listed (case aside); empty = none. The
/// server trims and de-duplicates.
class AgencyRule {
  const AgencyRule({this.sourceNames = const []});

  factory AgencyRule.fromJson(Map<String, dynamic> json) =>
      AgencyRule(sourceNames: JsonRead.strings(json, 'sourceNames'));

  final List<String> sourceNames;

  Map<String, dynamic> toJson() => {'sourceNames': sourceNames};
}

/// `settings.pms`: auto-sync choice and the last run. [configured] is
/// read-only (the API key lives in Secret Manager).
class PmsSettings {
  const PmsSettings({
    this.autoSync = false,
    this.intervalMinutes = 60,
    this.lastSyncAt,
    this.lastSyncStatus,
    this.lastSyncSummary,
    this.lastError,
    this.configured = false,
    this.checkEveryMinutes = defaultCheckEveryMinutes,
    this.vpoRule = const VpoRule(),
    this.agencyRule = const AgencyRule(),
  });

  factory PmsSettings.fromJson(Map<String, dynamic> json) {
    final summary = json['lastSyncSummary'];
    return PmsSettings(
      autoSync: JsonRead.flag(json, 'autoSync'),
      intervalMinutes: JsonRead.intOrNull(json, 'intervalMinutes') ?? 60,
      lastSyncAt: _instant(json, 'lastSyncAt'),
      lastSyncStatus: JsonRead.textOrNull(json, 'lastSyncStatus'),
      lastSyncSummary: summary is Map
          ? PmsSyncSummary.fromJson(Map<String, dynamic>.from(summary))
          : null,
      lastError: JsonRead.textOrNull(json, 'lastError'),
      configured: JsonRead.flag(json, 'configured'),
      checkEveryMinutes: JsonRead.intOrNull(json, 'checkEveryMinutes') ??
          defaultCheckEveryMinutes,
      vpoRule: VpoRule.fromJson(JsonRead.object(json, 'vpoRule')),
      agencyRule: AgencyRule.fromJson(JsonRead.object(json, 'agencyRule')),
    );
  }

  /// Server scheduler cadence when `checkEveryMinutes` is absent (daily).
  static const int defaultCheckEveryMinutes = 1440;

  /// Allowed auto-sync frequencies, in minutes.
  static const List<int> intervals = [15, 30, 60, 180, 360, 720, 1440];
  static const String statusOk = 'OK';
  static const String statusError = 'ERROR';

  final bool autoSync;
  final int intervalMinutes;
  final DateTime? lastSyncAt;
  final String? lastSyncStatus;
  final PmsSyncSummary? lastSyncSummary;
  final String? lastError;
  final bool configured;

  /// How often the server scheduler runs (read-only); no frequency below it.
  final int checkEveryMinutes;

  /// How staff recognise a VPO booking (editable).
  final VpoRule vpoRule;

  /// Cloudbeds sources that are marketing agencies (editable).
  final AgencyRule agencyRule;

  /// [intervals] the scheduler can honour; at least [checkEveryMinutes].
  List<int> get frequencyOptions {
    final options = [
      for (final m in intervals)
        if (m >= checkEveryMinutes) m
    ];
    return options.isEmpty ? [checkEveryMinutes] : options;
  }
}

/// `PATCH /admin/settings {pms: {autoSync, intervalMinutes, vpoRule?,
/// agencyRule?}}`; each rule replaces its lists and is sent only when given.
class PmsSettingsPatch {
  const PmsSettingsPatch({
    required this.autoSync,
    required this.intervalMinutes,
    this.vpoRule,
    this.agencyRule,
  });

  final bool autoSync;
  final int intervalMinutes;
  final VpoRule? vpoRule;
  final AgencyRule? agencyRule;

  Map<String, dynamic> toJson() => {
        'pms': {
          'autoSync': autoSync,
          'intervalMinutes': intervalMinutes,
          if (vpoRule case final rule?) 'vpoRule': rule.toJson(),
          if (agencyRule case final rule?) 'agencyRule': rule.toJson(),
        }
      };
}

/// One Cloudbeds reservation of the "To assign" inbox
/// (`GET /admin/pms/reservations`).
class PmsReservation {
  const PmsReservation({
    required this.reservationId,
    required this.status,
    required this.guestName,
    required this.adults,
    required this.children,
    required this.checkIn,
    required this.checkOut,
    required this.inboxStatus,
    this.email,
    this.phone,
    this.roomTypeName,
    this.sourceName,
    this.stayId,
    this.roomId,
    this.roomName,
    this.suggestedVillaId,
    this.sourceId,
    this.origin,
  });

  factory PmsReservation.fromJson(Map<String, dynamic> json) => PmsReservation(
        reservationId: JsonRead.requireId(json, 'reservationId'),
        status: JsonRead.text(json, 'status'),
        guestName: JsonRead.text(json, 'guestName'),
        email: JsonRead.textOrNull(json, 'email'),
        phone: JsonRead.textOrNull(json, 'phone'),
        adults: JsonRead.intOrNull(json, 'adults') ?? 0,
        children: JsonRead.intOrNull(json, 'children') ?? 0,
        checkIn: JsonRead.text(json, 'checkIn'),
        checkOut: JsonRead.text(json, 'checkOut'),
        roomTypeName: JsonRead.textOrNull(json, 'roomTypeName'),
        sourceName: JsonRead.textOrNull(json, 'sourceName'),
        sourceId: JsonRead.textOrNull(json, 'sourceId'),
        origin: BookingOrigin.tryParse(json['origin']),
        stayId: JsonRead.textOrNull(json, 'stayId'),
        roomId: JsonRead.textOrNull(json, 'roomId'),
        roomName: JsonRead.textOrNull(json, 'roomName'),
        suggestedVillaId: JsonRead.textOrNull(json, 'suggestedVillaId'),
        inboxStatus: JsonRead.text(json, 'inboxStatus'),
      );

  static const String pending = 'PENDING';

  final String reservationId;

  /// Raw Cloudbeds status (`confirmed`, `not_confirmed`, `checked_in`...).
  final String status;
  final String guestName;
  final String? email;
  final String? phone;
  final int adults;
  final int children;

  /// Calendar days `YYYY-MM-DD`.
  final String checkIn;
  final String checkOut;
  final String? roomTypeName;
  final String? sourceName;

  /// Cloudbeds source id and its resolved channel (never MANUAL here).
  final String? sourceId;
  final BookingOrigin? origin;
  final String? stayId;

  /// Cloudbeds room booked (first room of the reservation), if any.
  final String? roomId;
  final String? roomName;

  /// Villa linked to that Cloudbeds room (server-resolved), if any.
  final String? suggestedVillaId;
  final String inboxStatus;

  bool get isPending => inboxStatus == pending;
}

/// A physical Cloudbeds room (`GET /admin/pms/rooms`, `villa.pmsRoom`).
class PmsRoom {
  const PmsRoom({
    required this.roomId,
    required this.roomName,
    required this.roomTypeName,
  });

  static PmsRoom? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final json = Map<String, dynamic>.from(raw);
    final id = JsonRead.text(json, 'roomId');
    if (id.isEmpty) return null;
    return PmsRoom(
      roomId: id,
      roomName: JsonRead.text(json, 'roomName'),
      roomTypeName: JsonRead.text(json, 'roomTypeName'),
    );
  }

  final String roomId;
  final String roomName;
  final String roomTypeName;

  /// "KAN(1) · Villa Ka'an — Heaven".
  String get label =>
      [roomName, roomTypeName].where((part) => part.isNotEmpty).join(' · ');

  Map<String, dynamic> toJson() =>
      {'roomId': roomId, 'roomName': roomName, 'roomTypeName': roomTypeName};
}

/// `stay.pms`: the Cloudbeds reservation a stay is linked to.
class StayPmsLink {
  const StayPmsLink({
    required this.provider,
    required this.reservationId,
    this.syncedAt,
    this.conflict,
    this.childrenToConfirm = 0,
  });

  static StayPmsLink? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final json = Map<String, dynamic>.from(raw);
    final id = JsonRead.text(json, 'reservationId');
    if (id.isEmpty) return null;
    return StayPmsLink(
      provider: JsonRead.text(json, 'provider'),
      reservationId: id,
      syncedAt: _instant(json, 'syncedAt'),
      conflict: JsonRead.textOrNull(json, 'conflict'),
      childrenToConfirm: JsonRead.intOrNull(json, 'childrenToConfirm') ?? 0,
    );
  }

  static const String datesOverlap = 'DATES_OVERLAP';

  final String provider;
  final String reservationId;
  final DateTime? syncedAt;
  final String? conflict;

  /// Children Cloudbeds sent without ages; the Resort Host confirms them by
  /// editing the party (only under-3s are free).
  final int childrenToConfirm;

  bool get hasDatesConflict => conflict == datesOverlap;
  bool get hasChildrenToConfirm => childrenToConfirm > 0;
}

/// Cloudbeds is not configured on the server (HTTP 503: no API key).
class PmsNotConfiguredException implements Exception {
  const PmsNotConfiguredException();
}

/// Cloudbeds answered with an error (HTTP 502); [message] is the server text.
class PmsSyncFailedException implements Exception {
  const PmsSyncFailedException(this.message);

  final String message;
}

/// Cloudbeds sync (`/admin/pms`). Assignment failures reuse the stay
/// refusals (`VillaUnavailableException`, `ReservationRejectedException`).
abstract interface class PmsRepository {
  /// Runs one sync now (HOST_ADMIN).
  Future<PmsSyncSummary> sync();

  /// PENDING reservations: search `q`, sort `checkIn`, pages.
  Future<PagedResult<PmsReservation>> pending(ListQuery query);

  /// Creates the stay in [villaId]; returns its id (server-confirmed).
  Future<String> assign(String reservationId, String villaId);

  /// Cloudbeds rooms to link villas to (HOST_ADMIN); 503/502 like [sync].
  Future<List<PmsRoom>> rooms();
}
