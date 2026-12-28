import 'catalog.dart';
import 'guest_extras.dart';
import 'json_read.dart';
import 'portal_content.dart';
import 'realtime_channels.dart';
import 'stay_checkin.dart';
import 'stay_package.dart';
import 'transfer_times.dart';

export 'portal_content.dart';
export 'stay_checkin.dart';
export 'stay_package.dart';

/// Stay phase from the server lifecycle (used when dates are not published).
enum StayPhase {
  preArrival,
  inStay,
  departed;

  static StayPhase parse(String raw) => switch (raw) {
        'ACTIVE_STAY' => inStay,
        'CHECKED_OUT' || 'EXPIRED' || 'CANCELLED' => departed,
        _ => preArrival,
      };
}

/// Snapshot stored with an order/booking/trip (ADR-009).
class ServiceSnapshot {
  const ServiceSnapshot({
    this.serviceName = LocalizedText.empty,
    this.section = '',
    this.lines = const [],
    this.totalUSD,
    this.capturedAt,
  });

  factory ServiceSnapshot.fromJson(Object? json) {
    final map = asJson(json);
    return ServiceSnapshot(
      serviceName: LocalizedText.fromJson(map['serviceName']),
      section: asString(map['section']),
      lines: asJsonList(map['lines'])
          .map((l) => SnapshotLine(
                name: LocalizedText.fromJson(l['name']),
                quantity: asInt(l['quantity']) ?? 1,
                lineTotalUSD: asDouble(l['lineTotalUSD']),
                ozPerPortion: ozPerPortionOf(l),
              ))
          .toList(),
      totalUSD: asDouble(map['totalUSD']),
      capturedAt: asDateTime(map['capturedAt']),
    );
  }

  final LocalizedText serviceName;
  final String section;
  final List<SnapshotLine> lines;
  final double? totalUSD;
  final DateTime? capturedAt;
}

class SnapshotLine {
  const SnapshotLine(
      {required this.name,
      this.quantity = 1,
      this.lineTotalUSD,
      this.ozPerPortion});
  final LocalizedText name;
  final int quantity;
  final double? lineTotalUSD;

  /// Set only for lines priced by weight ("5 × 12 oz").
  final int? ozPerPortion;
}

/// The server's `ozPerPortion` when the stored line is priced per oz.
int? ozPerPortionOf(Json line) =>
    PricingUnit.parse(line['pricingUnit']) == PricingUnit.oz
        ? asInt(line['ozPerPortion'])
        : null;

class LarderOrderLine {
  const LarderOrderLine({
    required this.orderItemId,
    required this.serviceId,
    required this.itemId,
    required this.name,
    required this.quantity,
    this.unitPriceUSD = 0,
    this.lineTotalUSD = 0,
    this.pricingUnit = PricingUnit.item,
    this.ozPerPortion,
    this.substitutionsAllowed,
    this.status = '',
    this.createdAt,
    this.updatedAt,
  });

  factory LarderOrderLine.fromJson(Json json) => LarderOrderLine(
        orderItemId: asString(json['orderItemId']),
        serviceId: asString(json['serviceId']),
        itemId: asString(json['catalogItemId']),
        name: LocalizedText.fromJson(json['itemName']).isEmpty
            ? LocalizedText(
                en: asString(json['name']), es: asString(json['name']))
            : LocalizedText.fromJson(json['itemName']),
        quantity: asInt(json['quantity']) ?? 0,
        unitPriceUSD: asDouble(json['unitPriceUSD']) ?? 0,
        lineTotalUSD: asDouble(json['lineTotalUSD']) ?? 0,
        pricingUnit: PricingUnit.parse(json['pricingUnit']),
        ozPerPortion: ozPerPortionOf(json),
        substitutionsAllowed: json['substitutionsAllowed'] is bool
            ? json['substitutionsAllowed'] as bool
            : null,
        status: asString(json['provisioningStatus']),
        createdAt: asDateTime(json['createdAt']),
        updatedAt: asDateTime(json['updatedAt']),
      );

  final String orderItemId;
  final String serviceId;
  final String itemId;
  final LocalizedText name;
  final int quantity;
  final double unitPriceUSD;
  final double lineTotalUSD;
  final PricingUnit pricingUnit;
  final int? ozPerPortion;

  /// The guest's substitution choice stored with the order (null = not asked).
  final bool? substitutionsAllowed;
  final String status;

  /// When the guest first ordered from this service (server time).
  final DateTime? createdAt;
  final DateTime? updatedAt;
}

class GuestBooking {
  const GuestBooking({
    required this.id,
    required this.serviceId,
    this.itemId,
    this.section = '',
    this.usageType = UsageType.booking,
    this.snapshot = const ServiceSnapshot(),
    this.title = '',
    this.scheduledDate = '',
    this.scheduledTimeSlot = '',
    this.partySize = 0,
    this.status = 'REQUESTED',
    this.cancellationReason = '',
    this.createdAt,
    this.updatedAt,
    this.answers = const {},
  });

  /// The only status in which the guest may cancel or change it.
  static const String initialStatus = 'REQUESTED';

  factory GuestBooking.fromJson(Json json) {
    final snapshot = ServiceSnapshot.fromJson(json['snapshot']);
    return GuestBooking(
      id: asString(json['bookingId']),
      serviceId: asString(json['serviceId']),
      itemId: asStringOrNull(json['itemId']),
      section: asString(json['section']).isNotEmpty
          ? asString(json['section'])
          : snapshot.section,
      usageType: UsageType.parse(asString(json['usageType'])),
      snapshot: snapshot,
      title: asString(json['title']),
      scheduledDate: asString(json['scheduledDate']),
      scheduledTimeSlot: asString(json['scheduledTimeSlot']),
      partySize: asInt(json['partySize']) ?? 0,
      status: asString(json['status']),
      cancellationReason: asString(json['cancellationReason']),
      createdAt: asDateTime(json['createdAt']),
      updatedAt: asDateTime(json['updatedAt']),
      answers: asJson(json['answers']),
    );
  }

  final String id;
  final String serviceId;
  final String? itemId;

  /// The guest's own answers to the service questions (e.g. the bedroom).
  final Map<String, Object?> answers;
  final String section;
  final UsageType usageType;
  final ServiceSnapshot snapshot;
  final String title;
  final String scheduledDate;
  final String scheduledTimeSlot;
  final int partySize;
  final String status;
  final String cancellationReason;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isInitial => status == initialStatus;

  /// Still in progress (not completed nor cancelled).
  bool get isOpen => status != 'COMPLETED' && status != 'CANCELLED';
}

enum MessageSender { guest, host }

class ChatMessage {
  const ChatMessage({
    required this.sender,
    required this.text,
    required this.sentAt,
    this.senderName = '',
    this.photoUrl,
  });

  final MessageSender sender;
  final String senderName;
  final String text;
  final DateTime? sentAt;

  /// Short-lived signed read URL of the photo sent with this message.
  final String? photoUrl;
  bool get hasPhoto => photoUrl != null;
}

/// A Resort Host thread (`concierge-requests`).
class HostThread {
  const HostThread({
    required this.id,
    this.type = 'request',
    this.category = '',
    this.title = '',
    this.status = 'Requested',
    this.isCompleted = false,
    this.messages = const [],
    this.createdAt,
  });

  /// Category used by the portal for chat threads (type `ask`).
  static const String chatCategory = 'Resort Host chat';

  /// Category used for chat threads opened with a photo.
  static const String photoCategory = 'Resort Host photo';

  factory HostThread.fromJson(Json json) {
    final messages = asJsonList(json['messages']);
    return HostThread(
      id: asString(json['requestId']),
      type: asString(json['type']),
      category: asString(json['category']),
      title: asString(json['title']),
      status: asString(json['status']),
      isCompleted: asBool(json['isCompleted']),
      createdAt: asDateTime(json['createdAt']),
      messages: [
        for (final m in messages)
          ChatMessage(
            sender: asString(m['sender']) == 'GUEST'
                ? MessageSender.guest
                : MessageSender.host,
            senderName: asString(m['senderName']),
            text: asString(m['text']),
            sentAt: asDateTime(m['sentAt']),
            photoUrl: asStringOrNull(m['photoUrl']),
          ),
      ],
    );
  }

  final String id;
  final String type;
  final String category;
  final String title;
  final String status;
  final bool isCompleted;
  final List<ChatMessage> messages;
  final DateTime? createdAt;

  /// Chat threads live in the Host tab, not in My requests.
  bool get isChat => type == 'ask';
}

class GuestStay {
  const GuestStay({
    required this.guestUuid,
    this.phase = StayPhase.preArrival,
    this.villaName = '',
    this.datesLabel = '',
    this.nights = 0,
    this.guestsCount = 0,
    this.guestName = '',
    this.hostName = '',
    this.hostAvatarUrl = '',
    this.wifiSsid = '',
    this.wifiPassword = '',
    this.checkIn,
    this.checkOut,
    this.dietary = '',
    this.allergies = const [],
    this.larderOrders = const [],
    this.bookings = const [],
    this.threads = const [],
    this.ratingsSent = 0,
    this.skippedTaskIds = const {},
    this.completedTaskIds = const {},
    this.realtime,
    this.ratePlan = 'STANDARD',
    this.reservationSource = '',
    this.experienceMode = ExperienceMode.aLaCarte,
    this.entitlements = const [],
    this.villaHero,
    this.villaHighlights = const LocalizedText(),
    this.villaCategory = '',
    this.adults = 0,
    this.childrenUnder3 = 0,
    this.reservationCode = '',
    this.portal = const PortalContent(),
    this.checkInFlow = const StayCheckIn(),
    this.transferOptions = const TransferOptions(),
    this.petPolicy,
    this.villaBedrooms,
    this.celebration = const {},
    this.pets = const {},
  });

  factory GuestStay.fromJson(String guestUuid, Json json) {
    final profile = asJson(json['guestProfile']);
    final host = asJson(json['hostInfo']);
    final access = asJson(json['villaAccess']);
    final personalization = asJson(json['personalization']);
    return GuestStay(
      guestUuid: guestUuid,
      phase: StayPhase.parse(asString(json['status'])),
      villaName: asString(json['villaName']),
      datesLabel: asString(json['stayDatesLabel']),
      nights: asInt(json['nights']) ?? 0,
      guestsCount: asInt(json['guestsCount']) ?? 0,
      guestName: asString(profile['name']),
      hostName: asString(host['shortName']).isNotEmpty
          ? asString(host['shortName'])
          : asString(host['name']),
      hostAvatarUrl: asString(host['avatarUrl']),
      wifiSsid: asString(access['wifiSsid']),
      wifiPassword: asString(access['wifiPasscode']),
      checkIn: _date(json['checkInDate']),
      checkOut: _date(json['checkOutDate']),
      dietary: asString(personalization['dietary']),
      allergies: asStringList(personalization['dietaryAllergies']),
      larderOrders: asJsonList(json['larderOrders'])
          .map(LarderOrderLine.fromJson)
          .toList(),
      bookings: asJsonList(json['experienceBookings'])
          .map(GuestBooking.fromJson)
          .toList(),
      threads: asJsonList(json['conciergeRequests'])
          .map(HostThread.fromJson)
          .toList(),
      ratingsSent: asJsonList(json['midstayFeedback']).length,
      skippedTaskIds: asStringList(json['skippedTaskIds']).toSet(),
      completedTaskIds: asStringList(json['completedTaskIds']).toSet(),
      realtime: RealtimeChannels.fromJson(json['realtime']),
      ratePlan: asString(json['ratePlan']).isEmpty
          ? 'STANDARD'
          : asString(json['ratePlan']),
      reservationSource: asString(json['reservationSource']),
      experienceMode: ExperienceMode.parse(json['experienceMode'],
          packagePlan: asString(json['ratePlan']) == 'VPO'),
      entitlements: asJsonList(json['packageEntitlements'])
          .map(StayEntitlement.fromJson)
          .toList(),
      villaHero: CatalogImage.fromJson(asJson(json['villa'])['heroImage']),
      villaHighlights:
          LocalizedText.fromJson(asJson(json['villa'])['highlights']),
      villaCategory: asString(asJson(json['villa'])['category']),
      adults: asInt(json['adultsCount']) ?? 0,
      childrenUnder3: asInt(json['childrenUnder3Count']) ?? 0,
      reservationCode: asString(json['reservationCode']),
      portal: PortalContent.fromJson(json['portal']),
      checkInFlow: StayCheckIn.fromJson(json),
      transferOptions: TransferOptions.fromJson(json['transferOptions']),
      petPolicy: PetPolicy.fromJson(json['petPolicy']),
      villaBedrooms: asInt(asJson(json['villa'])['bedrooms']),
      celebration: asJson(personalization['celebration']),
      pets: asJson(personalization['pets']),
    );
  }

  /// `YYYY-MM-DD` resort calendar day; null when not published.
  static DateTime? _date(Object? raw) {
    final s = asString(raw);
    if (s.length < 10) return null;
    final d = DateTime.tryParse(s.substring(0, 10));
    return d == null ? null : DateTime.utc(d.year, d.month, d.day);
  }

  final String guestUuid;
  final StayPhase phase;
  final String villaName;
  final String datesLabel;
  final int nights;
  final int guestsCount;
  final String guestName;

  /// The first word of [guestName] ('' when unknown).
  String get guestFirstName => guestName.trim().split(' ').first;
  final String hostName;
  final String hostAvatarUrl;
  final String wifiSsid;
  final String wifiPassword;

  /// Resort calendar days (UTC midnight) from `checkInDate`/`checkOutDate`;
  /// when absent (older stays) the open step comes from [phase].
  final DateTime? checkIn;
  final DateTime? checkOut;
  final String dietary;
  final List<String> allergies;
  final List<LarderOrderLine> larderOrders;
  final List<GuestBooking> bookings;
  final List<HostThread> threads;
  final int ratingsSent;

  /// Journey tasks skipped with "Not now" (`<step>:<taskId>`), stored on the stay.
  final Set<String> skippedTaskIds;

  /// Journey tasks the guest marked done without a request ("I arrange my own").
  final Set<String> completedTaskIds;

  /// Firestore signal docs to listen to; null disables realtime.
  final RealtimeChannels? realtime;

  /// `STANDARD` or `VPO` (the package).
  final String ratePlan;

  /// Where the reservation came from (`OTA`, `DIRECT_VPO`…), as the server
  /// names it; matched against `CatalogItem.includedInSources`.
  final String reservationSource;

  /// ADR-015: package itinerary first, or villa essentials first.
  final ExperienceMode experienceMode;

  /// What the stay includes (by its source, plus staff changes).
  final List<StayEntitlement> entitlements;

  /// Staff-set villa photo (null: the bundled default) and highlights.
  final CatalogImage? villaHero;
  final LocalizedText villaHighlights;

  /// Villa category label set by staff (e.g. "Private 3-Bedroom Villa").
  final String villaCategory;

  /// The resort's pet limit (null = none set).
  final PetPolicy? petPolicy;

  /// How the guest knows the villa: its name (category, e.g. "Villa Náay —
  /// Dream") rather than its number; the number only when no name is set.
  String get villaTitle => villaCategory.isNotEmpty ? villaCategory : villaName;

  /// Party from the reservation (0 = not published).
  final int adults;
  final int childrenUnder3;
  final String reservationCode;

  /// Guest Home content from the Command Center.
  final PortalContent portal;

  /// Digital check-in, release waiver and express check-out state.
  final StayCheckIn checkInFlow;

  /// Airport buffers and guest pickup hours for the trip wizard.
  final TransferOptions transferOptions;

  /// Bedrooms of the villa (null = unknown); limits bedroom choices.
  final int? villaBedrooms;

  /// The guest's saved celebration and pets (1.2 Preferences), as JSON.
  final Json celebration;
  final Json pets;

  bool get isPackage => experienceMode == ExperienceMode.package;

  /// The service still has included units: booking it is complimentary.
  bool includesInPackage(String serviceId) => entitlements
      .any((e) => e.serviceId == serviceId && e.remainingQuantity > 0);

  /// The stay still covers [itemId] of the service: an entitlement of the
  /// whole service or of that very item has units left.
  bool includesItem(String serviceId, String itemId) => entitlements.any((e) =>
      e.serviceId == serviceId &&
      (e.itemId == null || e.itemId == itemId) &&
      e.remainingQuantity > 0);

  /// One row per included service, with where it stands; [openTrips] are
  /// services with a transfer in progress (trips live outside the stay).
  List<IncludedService> includedServicesWith(Iterable<String> openTrips) =>
      includedServicesOf(entitlements, {
        for (final b in bookings)
          if (b.isOpen) b.serviceId,
        ...openTrips,
      });

  List<IncludedService> get includedServices => includedServicesWith(const []);

  /// The welcome in this stay's words (package stays read their own copy).
  WelcomeModal get welcomeModal =>
      isPackage ? portal.welcomeModal.withPackageCopy() : portal.welcomeModal;

  /// Resort Host chat threads (type `ask`).
  List<HostThread> get chatThreads => threads.where((t) => t.isChat).toList();

  /// Newest open chat thread; new messages are appended to it.
  HostThread? get openChatThread {
    final open = chatThreads.where((t) => !t.isCompleted).toList()
      ..sort((a, b) =>
          (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));
    return open.isEmpty ? null : open.first;
  }

  /// Every chat message, oldest first.
  List<ChatMessage> get chatMessages =>
      [for (final t in chatThreads) ...t.messages]..sort((a, b) =>
          (a.sentAt ?? DateTime(0)).compareTo(b.sentAt ?? DateTime(0)));
}
