import 'json_read.dart';
import 'service_questions.dart';

/// Bilingual text from the admin; a missing translation stays empty.
class LocalizedText {
  const LocalizedText({this.en = '', this.es = ''});

  factory LocalizedText.fromJson(Object? json) {
    final map = asJson(json);
    return LocalizedText(
        en: asString(map['en']).trim(), es: asString(map['es']).trim());
  }

  static const empty = LocalizedText();

  final String en;
  final String es;

  bool get isEmpty => en.isEmpty && es.isEmpty;
}

/// Admin sections in admin order (backend `SERVICE_SECTIONS`).
const List<String> catalogSectionOrder = [
  'IN_VILLA',
  'DINING',
  'EXPERIENCES',
  'WELLNESS',
  'TRANSPORTATION',
];

int sectionRank(String section) {
  final i = catalogSectionOrder.indexOf(section);
  return i < 0 ? catalogSectionOrder.length : i;
}

enum UsageType {
  order,
  booking,
  preference,
  trip,
  unknown;

  static UsageType parse(String raw) => switch (raw) {
        'ORDER' => order,
        'BOOKING' => booking,
        'PREFERENCE' => preference,
        'TRIP' => trip,
        _ => unknown,
      };
}

enum OfferedWhen {
  beforeArrival,
  duringStay,
  both;

  /// Not configured yet: offered during the stay.
  static OfferedWhen parse(String raw) => switch (raw) {
        'BEFORE_ARRIVAL' => beforeArrival,
        'BOTH' => both,
        _ => duringStay,
      };

  bool get before => this != duringStay;
  bool get during => this != beforeArrival;
}

enum PricingMode { included, fixed, perPerson, perUnit, perHour, onRequest }

/// What a transport price covers: one trip, or one vehicle (all its seats).
enum TransportPriceBasis {
  perTrip,
  perVehicle;

  static TransportPriceBasis? parse(String raw) => switch (raw) {
        'PER_TRIP' => perTrip,
        'PER_VEHICLE' => perVehicle,
        _ => null,
      };
}

class CatalogImage {
  const CatalogImage({required this.url, this.alt = LocalizedText.empty});

  static CatalogImage? fromJson(Object? json) {
    final map = asJson(json);
    final url = asString(map['url']);
    if (url.isEmpty) return null;
    return CatalogImage(url: url, alt: LocalizedText.fromJson(map['alt']));
  }

  final String url;
  final LocalizedText alt;
}

class ServicePricing {
  const ServicePricing({
    this.mode = PricingMode.onRequest,
    this.amount,
    this.note = LocalizedText.empty,
  });

  factory ServicePricing.fromJson(Object? json) {
    final map = asJson(json);
    return ServicePricing(
      mode: switch (asString(map['mode'])) {
        'INCLUDED' => PricingMode.included,
        'FIXED' => PricingMode.fixed,
        'PER_PERSON' => PricingMode.perPerson,
        'PER_UNIT' => PricingMode.perUnit,
        'PER_HOUR' => PricingMode.perHour,
        _ => PricingMode.onRequest,
      },
      amount: asDouble(map['amount']),
      note: LocalizedText.fromJson(map['note']),
    );
  }

  final PricingMode mode;
  final double? amount;
  final LocalizedText note;
}

class TimeSlot {
  const TimeSlot(this.start, this.end);
  final String start;
  final String end;
}

class ServiceAvailability {
  const ServiceAvailability({
    this.weekdays = const [],
    this.timeSlots = const [],
    this.blockedDates = const [],
    this.minLeadHours,
    this.minGuests,
    this.maxGuests,
    this.durationMinutes,
    this.offeredWhen = OfferedWhen.duringStay,
    this.maxBookingsPerSlot,
  });

  factory ServiceAvailability.fromJson(Object? json) {
    final map = asJson(json);
    return ServiceAvailability(
      weekdays: asStringList(map['weekdays']),
      timeSlots: asJsonList(map['timeSlots'])
          .map((s) => TimeSlot(asString(s['start']), asString(s['end'])))
          .where((s) => s.start.isNotEmpty)
          .toList(),
      blockedDates: asStringList(map['blockedDates']),
      minLeadHours: asInt(map['minLeadHours']),
      minGuests: asInt(map['minGuests']),
      maxGuests: asInt(map['maxGuests']),
      durationMinutes: asInt(map['durationMinutes']),
      offeredWhen: OfferedWhen.parse(asString(map['offeredWhen'])),
      maxBookingsPerSlot: asInt(map['maxBookingsPerSlot']),
    );
  }

  /// MON..SUN; empty = every day.
  final List<String> weekdays;
  final List<TimeSlot> timeSlots;
  final List<String> blockedDates;
  final int? minLeadHours;
  final int? minGuests;
  final int? maxGuests;
  final int? durationMinutes;
  final OfferedWhen offeredWhen;

  /// Villas served in the same date and time slot (null = no limit).
  final int? maxBookingsPerSlot;
}

class ServiceGuestInfo {
  const ServiceGuestInfo({
    this.includes = LocalizedText.empty,
    this.whatToBring = LocalizedText.empty,
    this.location = LocalizedText.empty,
    this.restrictions = LocalizedText.empty,
    this.cancellationPolicy = LocalizedText.empty,
    this.terms = LocalizedText.empty,
  });

  factory ServiceGuestInfo.fromJson(Object? json) {
    final map = asJson(json);
    return ServiceGuestInfo(
      includes: LocalizedText.fromJson(map['includes']),
      whatToBring: LocalizedText.fromJson(map['whatToBring']),
      location: LocalizedText.fromJson(map['location']),
      restrictions: LocalizedText.fromJson(map['restrictions']),
      cancellationPolicy: LocalizedText.fromJson(map['cancellationPolicy']),
      terms: LocalizedText.fromJson(map['terms']),
    );
  }

  final LocalizedText includes;
  final LocalizedText whatToBring;
  final LocalizedText location;
  final LocalizedText restrictions;
  final LocalizedText cancellationPolicy;

  /// Terms & conditions the guest accepts before ordering ("" = none).
  final LocalizedText terms;
}

/// Which inputs the guest form asks for (admin "Guest form").
class ServiceGuestForm {
  const ServiceGuestForm({
    this.date = false,
    this.time = false,
    this.guests = false,
    this.notes = false,
    this.dietary = false,
    this.health = false,
  });

  factory ServiceGuestForm.fromJson(Object? json) {
    final map = asJson(json);
    return ServiceGuestForm(
      date: asBool(map['date']),
      time: asBool(map['time']),
      guests: asBool(map['guests']),
      notes: asBool(map['notes']),
      dietary: asBool(map['dietary']),
      health: asBool(map['health']),
    );
  }

  final bool date;
  final bool time;
  final bool guests;
  final bool notes;
  final bool dietary;
  final bool health;

  /// Old services may carry no flags at all.
  bool get isSet => date || time || guests || notes || dietary || health;
}

class VehicleCapacity {
  const VehicleCapacity(this.passengers, this.luggage, {this.carryOn = 0});
  final int passengers;

  /// Large suitcases.
  final int luggage;

  /// Carry-ons besides the large suitcases.
  final int carryOn;

  /// Whether [large] suitcases and [carryOns] fit: two carry-ons take the
  /// room of one large suitcase.
  bool holds(int large, int carryOns) =>
      2 * large + carryOns <= 2 * luggage + carryOn;
}

/// How an item is priced: per unit, or per ounce (proteins).
enum PricingUnit {
  item,
  oz;

  static PricingUnit parse(Object? raw) =>
      asString(raw).toUpperCase() == 'OZ' ? oz : item;
}

class CatalogItem {
  const CatalogItem({
    required this.id,
    required this.name,
    this.description = LocalizedText.empty,
    this.category,
    this.image,
    this.priceUSD,
    this.capacity,
    this.pricingUnit = PricingUnit.item,
    this.portionOzOptions = const [],
    this.includedIn = const [],
    this.includedInSources = const [],
    this.timeWindow,
  });

  factory CatalogItem.fromJson(Json json) {
    final capacity = asJson(json['capacity']);
    final window = asJson(json['timeWindow']);
    return CatalogItem(
      id: asString(json['itemId']).isNotEmpty
          ? asString(json['itemId'])
          : asString(json['id']),
      name: LocalizedText.fromJson(json['name']),
      description: LocalizedText.fromJson(json['description']),
      category: asStringOrNull(json['category']),
      image: CatalogImage.fromJson(json['image']),
      priceUSD: asDouble(json['priceUSD']),
      capacity: capacity.isEmpty
          ? null
          : VehicleCapacity(asInt(capacity['passengers']) ?? 0,
              asInt(capacity['luggage']) ?? 0,
              carryOn: asInt(capacity['carryOn']) ?? 0),
      pricingUnit: PricingUnit.parse(json['pricingUnit']),
      portionOzOptions: [
        for (final v in json['portionOzOptions'] is List
            ? json['portionOzOptions'] as List
            : const [])
          if (asInt(v) case final int oz when oz > 0) oz,
      ],
      includedIn: asStringList(json['includedIn']),
      includedInSources: asStringList(json['includedInSources']),
      timeWindow: window.isEmpty
          ? null
          : TimeSlot(asString(window['start']), asString(window['end'])),
    );
  }

  final String id;
  final LocalizedText name;
  final LocalizedText description;
  final String? category;
  final CatalogImage? image;
  final double? priceUSD;
  final VehicleCapacity? capacity;
  final PricingUnit pricingUnit;

  /// Oz per portion the guest may pick (OZ items only).
  final List<int> portionOzOptions;

  /// Rate plans (`STANDARD`, `VPO`) whose package includes this very item.
  final List<String> includedIn;

  /// ADR-015: reservation sources whose stays include this very item.
  final List<String> includedInSources;

  /// Bookable only at time slots starting inside this window (null = any).
  final TimeSlot? timeWindow;

  /// Offered only through a package (no price of its own), e.g. the VPO vehicle.
  bool get packageOnly =>
      (includedIn.isNotEmpty || includedInSources.isNotEmpty) &&
      priceUSD == null;

  bool get byWeight => pricingUnit == PricingUnit.oz;

  /// 8 oz when offered, else the middle option.
  int get defaultOz {
    if (portionOzOptions.isEmpty || portionOzOptions.contains(8)) return 8;
    return portionOzOptions[portionOzOptions.length ~/ 2];
  }
}

/// One ACTIVE service of the guest catalog (`GET /catalog/services`).
class CatalogService {
  const CatalogService({
    required this.id,
    required this.section,
    required this.usageType,
    required this.name,
    this.kind = '',
    this.shortDescription = LocalizedText.empty,
    this.description = LocalizedText.empty,
    this.tags = const [],
    this.order = 0,
    this.cover,
    this.gallery = const [],
    this.pricing = const ServicePricing(),
    this.availability = const ServiceAvailability(),
    this.guestInfo = const ServiceGuestInfo(),
    this.guestForm = const ServiceGuestForm(),
    this.items = const [],
    this.ageConfirmationRequired = false,
    this.mixersPerBottle,
    this.askSubstitutions = false,
    this.multipleChoice = false,
    this.changeDeadlineHours,
    this.airportCodes = const [],
    this.priceBasis,
    this.meetingPoint = LocalizedText.empty,
    this.healthQuestions = const [],
    this.questions = const [],
    this.categoryCovers = const {},
  });

  factory CatalogService.fromJson(Json json) {
    final preference = asJson(json['preference']);
    final transport = asJson(json['transport']);
    final experience = asJson(json['experience']);
    final wellness = asJson(json['wellness']);
    return CatalogService(
      id: asString(json['serviceId']).isNotEmpty
          ? asString(json['serviceId'])
          : asString(json['id']),
      kind: asString(json['kind']),
      section: asString(json['section']),
      usageType: UsageType.parse(asString(json['usageType'])),
      name: LocalizedText.fromJson(json['name']),
      shortDescription: LocalizedText.fromJson(json['shortDescription']),
      description: LocalizedText.fromJson(json['description']),
      tags: asStringList(json['tags']),
      order: asInt(json['order']) ?? 0,
      cover: CatalogImage.fromJson(json['cover']),
      gallery: asJsonList(json['gallery'])
          .map(CatalogImage.fromJson)
          .whereType<CatalogImage>()
          .toList(),
      pricing: ServicePricing.fromJson(json['pricing']),
      availability: ServiceAvailability.fromJson(json['availability']),
      guestInfo: ServiceGuestInfo.fromJson(json['guestInfo']),
      guestForm: ServiceGuestForm.fromJson(json['guestForm']),
      items: asJsonList(json['items'])
          .map(CatalogItem.fromJson)
          .where((i) => i.id.isNotEmpty)
          .toList(),
      ageConfirmationRequired:
          asBool(asJson(json['bar'])['ageConfirmationRequired']),
      mixersPerBottle: asInt(asJson(json['bar'])['mixersPerBottle']),
      askSubstitutions: asBool(asJson(json['stocking'])['askSubstitutions']),
      multipleChoice: asString(preference['selection']) == 'MULTIPLE',
      changeDeadlineHours: asInt(preference['changeDeadlineHours']),
      airportCodes: asStringList(transport['airportCodes']),
      priceBasis: TransportPriceBasis.parse(asString(transport['priceBasis'])),
      meetingPoint: LocalizedText.fromJson(experience['meetingPoint']),
      healthQuestions: asJsonList(wellness['healthQuestions'])
          .map(LocalizedText.fromJson)
          .where((q) => !q.isEmpty)
          .toList(),
      questions: asJsonList(json['questions'])
          .map(ServiceQuestion.fromJson)
          .where((q) => q.id.isNotEmpty)
          .toList(),
      categoryCovers: _coversFromJson(json['categoryCovers']),
    );
  }

  static Map<String, CatalogImage> _coversFromJson(Object? json) => {
        for (final c in asJsonList(json))
          if (asString(c['category']).isNotEmpty &&
              CatalogImage.fromJson(c['image']) != null)
            asString(c['category']): CatalogImage.fromJson(c['image'])!,
      };

  final String id;
  final String kind;
  final String section;
  final UsageType usageType;
  final LocalizedText name;
  final LocalizedText shortDescription;
  final LocalizedText description;
  final List<String> tags;
  final int order;
  final CatalogImage? cover;
  final List<CatalogImage> gallery;
  final ServicePricing pricing;
  final ServiceAvailability availability;
  final ServiceGuestInfo guestInfo;
  final ServiceGuestForm guestForm;
  final List<CatalogItem> items;
  final bool ageConfirmationRequired;

  /// Bar: free mixers per bottle (the items priced at 0); null = none.
  final int? mixersPerBottle;

  /// Extra booking questions (Command Center), asked after the form fields.
  final List<ServiceQuestion> questions;

  /// The photo heading each item category (raw "EN | ES" category -> image).
  final Map<String, CatalogImage> categoryCovers;

  /// VILLA_STOCKING: the guest must say whether substitutes are allowed.
  final bool askSubstitutions;
  final bool multipleChoice;
  final int? changeDeadlineHours;

  /// TRIP services: airports configured in Settings that this service serves.
  final List<String> airportCodes;

  /// Transport: what a vehicle's price covers; `null` when not set.
  final TransportPriceBasis? priceBasis;
  final LocalizedText meetingPoint;
  final List<LocalizedText> healthQuestions;

  /// [guestForm], or [kindGuestForm] when the service has no flags set.
  ServiceGuestForm get effectiveGuestForm =>
      guestForm.isSet ? guestForm : kindGuestForm;

  /// The guest form the admin derives from the kind (bookings ask date,
  /// time and guests; food asks diet; wellness asks health).
  ServiceGuestForm get kindGuestForm {
    final booking = usageType == UsageType.booking;
    return ServiceGuestForm(
      date: booking,
      time: booking,
      guests: booking,
      notes: true,
      dietary: section == 'DINING' || kind == 'VILLA_STOCKING',
      health: kind == 'WELLNESS',
    );
  }

  /// The items a stay from [source] is offered: package-only items only to
  /// the sources that include them, where they replace the priced item of
  /// the same name.
  CatalogService forSource(String source) {
    final offered = items
        .where((i) => !i.packageOnly || i.includedInSources.contains(source))
        .toList();
    String key(CatalogItem i) => i.name.en.trim().toLowerCase();
    final included = {
      for (final i in offered)
        if (i.packageOnly) key(i)
    };
    return _withItems([
      for (final i in offered)
        if (i.packageOnly || !included.contains(key(i))) i,
    ]);
  }

  CatalogService _withItems(List<CatalogItem> items) => CatalogService(
        id: id,
        section: section,
        usageType: usageType,
        name: name,
        kind: kind,
        shortDescription: shortDescription,
        description: description,
        tags: tags,
        order: order,
        cover: cover,
        gallery: gallery,
        pricing: pricing,
        availability: availability,
        guestInfo: guestInfo,
        guestForm: guestForm,
        items: items,
        ageConfirmationRequired: ageConfirmationRequired,
        mixersPerBottle: mixersPerBottle,
        askSubstitutions: askSubstitutions,
        multipleChoice: multipleChoice,
        changeDeadlineHours: changeDeadlineHours,
        airportCodes: airportCodes,
        priceBasis: priceBasis,
        meetingPoint: meetingPoint,
        healthQuestions: healthQuestions,
        questions: questions,
        categoryCovers: categoryCovers,
      );

  /// Cover first, then the gallery (max 8).
  List<CatalogImage> get photos => [if (cover != null) cover!, ...gallery];

  /// Lowest and highest item price (null when items carry no price).
  (double, double)? get itemPriceRange {
    final prices = items.map((i) => i.priceUSD).whereType<double>().toList();
    if (prices.isEmpty) return null;
    prices.sort();
    return (prices.first, prices.last);
  }
}
