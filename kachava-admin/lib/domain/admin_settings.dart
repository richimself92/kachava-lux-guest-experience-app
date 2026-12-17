import 'catalog_values.dart';
import 'json_read.dart';
import 'office_hours.dart';
import 'pms.dart';

export 'office_hours.dart';

/// One airport configured in Settings (`airports[]`).
class AirportSetting {
  const AirportSetting({
    required this.code,
    required this.name,
    this.departureBufferHours,
    this.isActive = true,
  });

  factory AirportSetting.fromJson(Map<String, dynamic> json) => AirportSetting(
        code: JsonRead.text(json, 'code'),
        name: JsonRead.text(json, 'name'),
        departureBufferHours:
            JsonRead.doubleOrNull(json, 'departureBufferHours'),
        isActive: JsonRead.flag(json, 'isActive', fallback: true),
      );

  /// 3-letter IATA code typed by staff; never hardcoded in the app.
  final String code;
  final String name;

  /// Hours before the flight a departure pickup leaves the villa (0-24).
  final double? departureBufferHours;
  final bool isActive;

  AirportSetting copyWith({bool? isActive}) => AirportSetting(
        code: code,
        name: name,
        departureBufferHours: departureBufferHours,
        isActive: isActive ?? this.isActive,
      );

  Map<String, dynamic> toJson() => {
        'code': code,
        'name': name,
        'departureBufferHours': departureBufferHours,
        'isActive': isActive,
      };
}

/// Resort settings (`GET/PATCH /admin/settings`). Every value starts unset
/// (`null`): the UI shows "Not set" and links here instead of assuming a
/// default. Durations are whole or fractional hours.
class AdminSettings {
  const AdminSettings({
    this.checkInTime,
    this.checkOutTime,
    this.timeZone,
    this.airports = const [],
    this.transportAlertLeadHours,
    this.audit = const AuditInfo(),
    this.pms,
    this.checkIn = const GuestCheckInOptions(),
    this.portalContent,
    this.officeHours,
  });

  factory AdminSettings.fromJson(Map<String, dynamic> json) => AdminSettings(
        checkInTime: JsonRead.textOrNull(json, 'checkInTime'),
        checkOutTime: JsonRead.textOrNull(json, 'checkOutTime'),
        timeZone: JsonRead.textOrNull(json, 'timeZone'),
        airports: [
          for (final a in JsonRead.objects(json, 'airports'))
            AirportSetting.fromJson(a)
        ],
        transportAlertLeadHours:
            JsonRead.intOrNull(json, 'transportAlertLeadHours'),
        audit: AuditInfo.fromJson(json),
        pms: json['pms'] is Map
            ? PmsSettings.fromJson(JsonRead.object(json, 'pms'))
            : null,
        checkIn: GuestCheckInOptions.fromJson(json),
        portalContent: json['portalContent'] is Map
            ? Map<String, dynamic>.from(json['portalContent'] as Map)
            : null,
        officeHours: OfficeHours.tryParse(json['officeHours']),
      );

  /// `HH:mm` resort time.
  final String? checkInTime;
  final String? checkOutTime;

  /// IANA zone chosen by staff.
  final String? timeZone;
  final List<AirportSetting> airports;

  /// Alert when a trip this many hours away is still unconfirmed (1-168).
  final int? transportAlertLeadHours;
  final AuditInfo audit;

  /// Cloudbeds sync (`null` when the server sends none). Saved apart via
  /// `updatePms`; never part of [toJson].
  final PmsSettings? pms;

  /// Digital check-in, release waiver and express check-out options.
  final GuestCheckInOptions checkIn;

  /// Guest Home content as the server JSON (`portalContent`); edited with a
  /// `JsonDraft` in the Guest portal tab. `null` leaves it out of [toJson], so
  /// saving General never touches it.
  final Map<String, dynamic>? portalContent;

  /// When welcome emails are approved without a warning; `null` is left out
  /// of [toJson].
  final OfficeHours? officeHours;

  /// The same settings with a new guest Home content block.
  AdminSettings withPortalContent(Map<String, dynamic> content) =>
      AdminSettings(
        checkInTime: checkInTime,
        checkOutTime: checkOutTime,
        timeZone: timeZone,
        airports: airports,
        transportAlertLeadHours: transportAlertLeadHours,
        audit: audit,
        pms: pms,
        checkIn: checkIn,
        portalContent: content,
        officeHours: officeHours,
      );

  bool get isConfigured =>
      checkInTime != null && checkOutTime != null && timeZone != null;

  /// The full editable state; `null` clears a value on the server.
  Map<String, dynamic> toJson() => {
        'checkInTime': checkInTime,
        'checkOutTime': checkOutTime,
        'timeZone': timeZone,
        'airports': [for (final a in airports) a.toJson()],
        'transportAlertLeadHours': transportAlertLeadHours,
        ...checkIn.toJson(),
        if (portalContent case final content?) 'portalContent': content,
        if (officeHours case final hours?) 'officeHours': hours.toJson(),
      };
}

/// Digital check-in options (flat keys of `/admin/settings`). The server
/// defaults are a 2-day window with the clean-villa gate on and the rest off.
class GuestCheckInOptions {
  const GuestCheckInOptions({
    this.daysBeforeArrival = 2,
    this.allowGuestIdUpload = false,
    this.requireReleaseWaiver = false,
    this.releaseWaiverText = const LocalizedText(),
    this.autoCheckInRequiresCleanVilla = true,
    this.allowSelfCheckOut = false,
  });

  factory GuestCheckInOptions.fromJson(Map<String, dynamic> json) =>
      GuestCheckInOptions(
        daysBeforeArrival:
            JsonRead.intOrNull(json, 'checkInDaysBeforeArrival') ?? 2,
        allowGuestIdUpload: JsonRead.flag(json, 'allowGuestIdUpload'),
        requireReleaseWaiver: JsonRead.flag(json, 'requireReleaseWaiver'),
        releaseWaiverText: LocalizedText.fromJson(json['releaseWaiverText']),
        autoCheckInRequiresCleanVilla: JsonRead.flag(
            json, 'autoCheckInRequiresCleanVilla',
            fallback: true),
        allowSelfCheckOut: JsonRead.flag(json, 'allowSelfCheckOut'),
      );

  /// Backend `CHECK_IN_DAYS_MAX`.
  static const int maxDays = 30;

  final int daysBeforeArrival;
  final bool allowGuestIdUpload;
  final bool requireReleaseWaiver;
  final LocalizedText releaseWaiverText;

  /// On arrival day the stay checks in by itself only when its villa is
  /// CLEAN, AVAILABLE and free; otherwise the Resort Host finalizes.
  final bool autoCheckInRequiresCleanVilla;
  final bool allowSelfCheckOut;

  Map<String, dynamic> toJson() => {
        'checkInDaysBeforeArrival': daysBeforeArrival,
        'allowGuestIdUpload': allowGuestIdUpload,
        'requireReleaseWaiver': requireReleaseWaiver,
        'releaseWaiverText': releaseWaiverText.toJson(),
        'autoCheckInRequiresCleanVilla': autoCheckInRequiresCleanVilla,
        'allowSelfCheckOut': allowSelfCheckOut,
      };
}
