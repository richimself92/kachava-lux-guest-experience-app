import 'admin_catalog_repositories.dart';
import 'booking_origin.dart';
import 'json_read.dart';
import 'list_query.dart';
import 'paged_result.dart';
import 'pms.dart';
import 'reservation_folio.dart';
import 'stay_checkin.dart';
import 'stay_package.dart';
import 'welcome_email.dart';

export 'booking_origin.dart';
export 'reservation_folio.dart';
export 'stay_checkin.dart';
export 'stay_package.dart';
export 'welcome_email.dart';

/// Stay lifecycle wire values and the staff moves (ADR-011 §4).
abstract final class StayValues {
  static const String preArrival = 'PRE_ARRIVAL';
  static const String inHouse = 'ACTIVE_STAY';
  static const String checkedOut = 'CHECKED_OUT';
  static const String expired = 'EXPIRED';
  static const String cancelled = 'CANCELLED';
  static const List<String> statuses = [
    preArrival,
    inHouse,
    checkedOut,
    cancelled,
    expired,
  ];

  static const String checkIn = 'CHECK_IN';
  static const String checkOut = 'CHECK_OUT';
  static const String cancel = 'CANCEL';

  static bool isOpen(String status) =>
      status == preArrival || status == inHouse;

  /// Moves allowed from [status]: Check-in/Cancel before arrival, Check-out
  /// in house, none once closed.
  static List<String> actionsFor(String status) => switch (status) {
        preArrival => const [checkIn, cancel],
        inHouse => const [checkOut],
        _ => const [],
      };
}

/// One `GET /admin/stays` row (a projection, not the whole record).
class ReservationRow {
  const ReservationRow({
    required this.id,
    required this.guestName,
    required this.villaId,
    required this.villaName,
    required this.checkIn,
    required this.checkOut,
    required this.status,
    required this.resortHostName,
    required this.magicLinkUrl,
    this.origin,
    this.source = const StaySource(),
  });

  factory ReservationRow.fromJson(Map<String, dynamic> json) => ReservationRow(
        id: JsonRead.requireId(json),
        guestName: JsonRead.text(json, 'guestName'),
        villaId: JsonRead.text(json, 'villaId'),
        villaName: JsonRead.text(json, 'villaName'),
        checkIn: JsonRead.textOrNull(json, 'checkIn'),
        checkOut: JsonRead.textOrNull(json, 'checkOut'),
        status: JsonRead.text(json, 'status'),
        resortHostName: JsonRead.textOrNull(json, 'resortHostName'),
        magicLinkUrl: JsonRead.text(json, 'magicLinkUrl'),
        origin: BookingOrigin.tryParse(json['origin']),
        source: StaySource.fromJson(json['source']),
      );

  final String id;
  final String guestName;
  final String villaId;
  final String villaName;

  /// Calendar days `YYYY-MM-DD`.
  final String? checkIn;
  final String? checkOut;
  final String status;

  /// `null` until staff assign a Resort Host.
  final String? resortHostName;
  final String magicLinkUrl;

  /// Top-level `origin`; `null` until a Cloudbeds stay is re-synced.
  final BookingOrigin? origin;

  /// What the stay includes depends on it (ADR-015).
  final StaySource source;

  bool get isOpen => StayValues.isOpen(status);
}

/// One status move of a stay.
class StayStatusChange {
  const StayStatusChange({
    required this.from,
    required this.to,
    required this.at,
    required this.by,
    this.reason,
  });

  factory StayStatusChange.fromJson(Map<String, dynamic> json) =>
      StayStatusChange(
        from: JsonRead.text(json, 'from'),
        to: JsonRead.text(json, 'to'),
        at: DateTime.tryParse(JsonRead.text(json, 'at'))?.toUtc(),
        by: JsonRead.text(json, 'by'),
        reason: JsonRead.textOrNull(json, 'reason'),
      );

  final String from;
  final String to;
  final DateTime? at;
  final String by;
  final String? reason;
}

/// `GET/PATCH /admin/stays/:id`: the row plus staff-only details.
class StayDetail {
  const StayDetail({
    required this.row,
    required this.nights,
    required this.guestsCount,
    required this.email,
    required this.phone,
    required this.language,
    required this.occasion,
    this.pets = '',
    required this.resortHostStaffId,
    required this.wifiSsid,
    required this.wifiPassword,
    required this.internalNotes,
    required this.cancellationReason,
    required this.statusHistory,
    this.pms,
    this.ratePlan = RatePlan.standard,
    this.adultsCount,
    this.childrenUnder3Count,
    this.reservationCode,
    this.packageEntitlements = const [],
    this.digitalCheckIn = const DigitalCheckInStatus(),
    this.releaseWaiver = const ReleaseWaiverStatus(),
    this.selfCheckOutRequestedAt,
    this.villaHousekeepingStatus,
    this.welcomeEmail,
    this.welcomeMark,
    this.emailSetByStaff = false,
  });

  factory StayDetail.fromJson(Map<String, dynamic> json) {
    final wifi = JsonRead.object(json, 'wifi');
    final host = JsonRead.object(json, 'resortHost');
    return StayDetail(
      row: ReservationRow.fromJson(json),
      nights: JsonRead.intOrNull(json, 'nights') ?? 0,
      guestsCount: JsonRead.intOrNull(json, 'guestsCount') ?? 0,
      email: JsonRead.text(json, 'email'),
      phone: JsonRead.text(json, 'phone'),
      language: JsonRead.textOrNull(json, 'language'),
      occasion: JsonRead.text(json, 'occasion'),
      pets: JsonRead.text(json, 'pets'),
      resortHostStaffId: JsonRead.textOrNull(host, 'staffId'),
      wifiSsid: JsonRead.text(wifi, 'ssid'),
      wifiPassword: JsonRead.text(wifi, 'password'),
      internalNotes: JsonRead.text(json, 'internalNotes'),
      cancellationReason: JsonRead.textOrNull(json, 'cancellationReason'),
      statusHistory: [
        for (final c in JsonRead.objects(json, 'statusHistory'))
          StayStatusChange.fromJson(c),
      ],
      pms: StayPmsLink.tryParse(json['pms']),
      ratePlan: RatePlan.parse(json['ratePlan']),
      adultsCount: JsonRead.intOrNull(json, 'adultsCount'),
      childrenUnder3Count: JsonRead.intOrNull(json, 'childrenUnder3Count'),
      reservationCode: JsonRead.textOrNull(json, 'reservationCode'),
      packageEntitlements: PackageEntitlement.listFrom(json),
      digitalCheckIn: DigitalCheckInStatus.fromJson(
          JsonRead.object(json, 'digitalCheckIn')),
      releaseWaiver:
          ReleaseWaiverStatus.fromJson(JsonRead.object(json, 'releaseWaiver')),
      selfCheckOutRequestedAt:
          DateTime.tryParse(JsonRead.text(json, 'selfCheckOutRequestedAt'))
              ?.toUtc(),
      villaHousekeepingStatus:
          JsonRead.textOrNull(json, 'villaHousekeepingStatus'),
      welcomeEmail: WelcomeEmailRecord.tryParse(json['welcomeEmail']),
      welcomeMark: WelcomeMark.tryParse(json['welcomeMark']),
      emailSetByStaff: JsonRead.flag(json, 'emailSetByStaff'),
    );
  }

  final ReservationRow row;
  final int nights;
  final int guestsCount;
  final String email;
  final String phone;
  final String? language;
  final String occasion;

  /// The guest's pets from 1.2 Preferences; empty when not answered.
  final String pets;
  final String? resortHostStaffId;
  final String wifiSsid;
  final String wifiPassword;
  final String internalNotes;
  final String? cancellationReason;
  final List<StayStatusChange> statusHistory;

  /// The linked Cloudbeds reservation, `null` for stays created here.
  final StayPmsLink? pms;
  final RatePlan ratePlan;

  /// Party split (`null` on stays created with a bare guest count).
  final int? adultsCount;
  final int? childrenUnder3Count;
  final String? reservationCode;

  /// What the rate plan includes, with remaining units.
  final List<PackageEntitlement> packageEntitlements;
  final DigitalCheckInStatus digitalCheckIn;
  final ReleaseWaiverStatus releaseWaiver;

  /// The guest asked for express check-out (staff still check out).
  final DateTime? selfCheckOutRequestedAt;

  /// Housekeeping of the stay's villa (`CLEAN`, `DIRTY`, `IN_PROGRESS`).
  final String? villaHousekeepingStatus;

  /// The last welcome email; `null` = never sent.
  final WelcomeEmailRecord? welcomeEmail;

  /// Staff note about the welcome; `null` = none.
  final WelcomeMark? welcomeMark;

  /// Staff typed [email]: the Cloudbeds sync no longer changes it.
  final bool emailSetByStaff;

  String get id => row.id;

  /// The OTA hides the guest's address: staff write to them in Cloudbeds.
  bool get isOtaContact =>
      row.source.source == ReservationSource.ota && !emailSetByStaff;
}

/// `PATCH /admin/stays/:id`: only the set fields are sent; [action] moves
/// the status (`CANCEL` needs [reason]).
class ReservationPatch {
  const ReservationPatch({
    this.email,
    this.resortHostName,
    this.resortHostStaffId,
    this.internalNotes,
    this.language,
    this.wifiSsid,
    this.wifiPassword,
    this.action,
    this.reason,
    this.source,
    this.otaChannel,
    this.agencyName,
    this.packageEntitlements,
    this.adultsCount,
    this.childrenUnder3Count,
    this.reservationCode,
  });

  /// The guest's real address; the Cloudbeds sync then keeps it.
  final String? email;

  /// Rebuilds the stay's entitlements from the catalog (usage is kept).
  final ReservationSource? source;
  final OtaChannel? otaChannel;
  final String? agencyName;

  /// Staff override of what the stay includes.
  final List<EntitlementOverride>? packageEntitlements;
  final int? adultsCount;
  final int? childrenUnder3Count;
  final String? reservationCode;
  final String? resortHostName;
  final String? resortHostStaffId;
  final String? internalNotes;
  final String? language;
  final String? wifiSsid;
  final String? wifiPassword;
  final String? action;
  final String? reason;

  Map<String, dynamic> toJson() => {
        if (email != null) 'email': email!.trim(),
        if (resortHostName != null) 'resortHostName': resortHostName,
        if (resortHostStaffId != null) 'resortHostStaffId': resortHostStaffId,
        if (internalNotes != null) 'internalNotes': internalNotes,
        if (language != null) 'language': language,
        if (wifiSsid != null || wifiPassword != null)
          'wifi': {
            if (wifiSsid != null) 'ssid': wifiSsid,
            if (wifiPassword != null) 'password': wifiPassword,
          },
        if (action != null) 'action': action,
        if (reason != null) 'reason': reason,
        if (source != null) 'source': source!.wire,
        if (otaChannel != null) 'otaChannel': otaChannel!.wire,
        if (agencyName != null) 'agencyName': agencyName!.trim(),
        if (packageEntitlements != null)
          'packageEntitlements': [
            for (final e in packageEntitlements!) e.toJson()
          ],
        if (adultsCount != null) 'adultsCount': adultsCount,
        if (childrenUnder3Count != null)
          'childrenUnder3Count': childrenUnder3Count,
        if (reservationCode != null) 'reservationCode': reservationCode,
      };
}

/// `POST /admin/stays`: villa, ISO dates and the guest data.
class NewReservation {
  const NewReservation({
    required this.guestName,
    required this.villaId,
    required this.checkIn,
    required this.checkOut,
    this.guestsCount,
    this.email = '',
    this.phone = '',
    this.language,
    this.occasion = '',
    this.source = ReservationSource.directStandard,
    this.otaChannel,
    this.agencyName = '',
    this.adultsCount,
    this.childrenUnder3Count,
    this.reservationCode = '',
  });

  final ReservationSource source;

  /// OTA stays only.
  final OtaChannel? otaChannel;

  /// Marketing-agency stays only.
  final String agencyName;

  /// With [childrenUnder3Count], replaces [guestsCount] (server sums them).
  final int? adultsCount;
  final int? childrenUnder3Count;
  final String reservationCode;
  final String guestName;
  final String villaId;
  final String checkIn;
  final String checkOut;
  final int? guestsCount;
  final String email;
  final String phone;
  final String? language;
  final String occasion;

  Map<String, dynamic> toJson() => {
        'guestName': guestName.trim(),
        'villaId': villaId,
        'checkIn': checkIn,
        'checkOut': checkOut,
        if (guestsCount != null) 'guestsCount': guestsCount,
        if (email.trim().isNotEmpty) 'email': email.trim(),
        if (phone.trim().isNotEmpty) 'phone': phone.trim(),
        if (language != null) 'language': language,
        if (occasion.trim().isNotEmpty) 'celebration': occasion.trim(),
        'source': source.wire,
        if (source == ReservationSource.ota && otaChannel != null)
          'otaChannel': otaChannel!.wire,
        if (source == ReservationSource.marketingAgency &&
            agencyName.trim().isNotEmpty)
          'agencyName': agencyName.trim(),
        if (adultsCount != null) 'adultsCount': adultsCount,
        if (adultsCount != null)
          'childrenUnder3Count': childrenUnder3Count ?? 0,
        if (reservationCode.trim().isNotEmpty)
          'reservationCode': reservationCode.trim(),
      };
}

/// Another open stay holds the villa on some of the nights (HTTP 409).
class VillaUnavailableException implements Exception {
  const VillaUnavailableException();
}

/// The server refused the reservation with a business rule (HTTP 422),
/// e.g. a past arrival or too many guests; [reason] is the server text.
class ReservationRejectedException implements Exception {
  const ReservationRejectedException(this.reason);

  final String reason;
}

/// Reservations (`/admin/stays`). Filters `status`, `villaId` and a date
/// range on the sort date; sortable by `checkIn` / `checkOut`.
abstract interface class ReservationRepository
    implements StayListRepository, WelcomeEmailPort {
  @override
  Future<PagedResult<ReservationRow>> list(ListQuery query);
  Future<StayDetail> get(String id);

  /// Returns the new stay id (server-confirmed).
  Future<String> create(NewReservation reservation);
  Future<StayDetail> update(String id, ReservationPatch patch);
  Future<StayFolio> folio(String id);

  /// Short-lived signed link to the guest's ID photo (HOST_ADMIN only).
  Future<String> idDocumentUrl(String id, {int guest = 0});
}
