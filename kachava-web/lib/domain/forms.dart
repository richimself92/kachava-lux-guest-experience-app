import 'catalog.dart';
import 'json_read.dart';
import 'resort_clock.dart';
import 'service_questions.dart';
import 'stay.dart';
import 'trip.dart';

export 'order_cart.dart';

/// Inline validation problems; the UI turns each into <= 5 words.
enum FormIssue {
  required,
  invalidTime,
  pastTime,
  tooSoon,
  dayUnavailable,
  outsideStay,
  notServed,
  overCapacity,
  tooManyBags,
  tooFewGuests,
  tooManyGuests,
  ageRequired,
  emptyCart,
  substitutionRequired,
  termsRequired,
}

final RegExp _hhmm = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');

bool isValidTime(String value) => _hhmm.hasMatch(value.trim());

DateTime _at(DateTime day, String hhmm) {
  final parts = hhmm.split(':');
  return DateTime.utc(
      day.year, day.month, day.day, int.parse(parts[0]), int.parse(parts[1]));
}

// ---------------------------------------------------------------- TRIP

/// The 4 pages of the TRIP wizard: When, Flight (or Route), Group, Review.
const int tripPageCount = 4;

class TripDraft {
  TripDraft(this.type);

  final TripType type;
  DateTime? day;
  String time = '';
  String? airport;
  String airline = '';
  String flightNumber = '';
  String terminal = '';
  String origin = '';
  String destination = '';
  int passengers = 1;

  /// Large suitcases.
  int luggage = 0;

  /// Carry-ons; two take the room of one large suitcase.
  int carryOn = 0;

  /// Child seats needed (0 = none), at most the passengers.
  int childSeats = 0;
  String? vehicleId;

  /// Departures: a domestic flight needs an hour less at the airport.
  bool domestic = false;

  /// Departures: the villa pickup the guest chose (resort wall time); null
  /// lets the resort use its suggested pickup.
  DateTime? pickupAt;

  Json toJson() => {
        'day': day == null ? null : ResortClock.isoDay(day!),
        'time': time,
        'airport': airport,
        'airline': airline,
        'flightNumber': flightNumber,
        'terminal': terminal,
        'origin': origin,
        'destination': destination,
        'passengers': passengers,
        'luggage': luggage,
        'carryOn': carryOn,
        'childSeats': childSeats,
        'vehicleId': vehicleId,
        'domestic': domestic,
        'pickupAt': pickupAt == null
            ? null
            : ResortClock.wallDateTime(pickupAt!, _clockOf(pickupAt!)),
      };

  static TripDraft fromJson(TripType type, Json json) {
    final day = DateTime.tryParse(asString(json['day']));
    return TripDraft(type)
      ..day = day == null ? null : DateTime.utc(day.year, day.month, day.day)
      ..time = asString(json['time'])
      ..airport = asStringOrNull(json['airport'])
      ..airline = asString(json['airline'])
      ..flightNumber = asString(json['flightNumber'])
      ..terminal = asString(json['terminal'])
      ..origin = asString(json['origin'])
      ..destination = asString(json['destination'])
      ..passengers = asInt(json['passengers']) ?? 1
      ..luggage = asInt(json['luggage']) ?? 0
      ..carryOn = asInt(json['carryOn']) ?? 0
      ..childSeats = asInt(json['childSeats']) ?? 0
      ..vehicleId = asStringOrNull(json['vehicleId'])
      ..domestic = json['domestic'] == true
      ..pickupAt = _wall(asString(json['pickupAt']));
  }
}

String _clockOf(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// `YYYY-MM-DDTHH:mm` resort wall time as a UTC-tagged DateTime (or null).
DateTime? _wall(String raw) {
  if (raw.isEmpty) return null;
  final t = DateTime.tryParse(raw);
  return t == null
      ? null
      : DateTime.utc(t.year, t.month, t.day, t.hour, t.minute);
}

/// Field → problem for one wizard page. Empty = the page is valid.
Map<String, FormIssue> validateTripPage(
  TripDraft d,
  int page,
  CatalogService service,
  DateTime nowWall,
) {
  final issues = <String, FormIssue>{};
  switch (page) {
    case 0:
      if (d.day == null) issues['day'] = FormIssue.required;
      if (d.time.trim().isEmpty) {
        issues['time'] = FormIssue.required;
      } else if (!isValidTime(d.time)) {
        issues['time'] = FormIssue.invalidTime;
      }
      if (issues.isEmpty) {
        final at = _at(d.day!, d.time.trim());
        final lead = Duration(hours: service.availability.minLeadHours ?? 0);
        if (!at.isAfter(nowWall)) {
          issues['time'] = FormIssue.pastTime;
        } else if (at.isBefore(nowWall.add(lead))) {
          issues['time'] = FormIssue.tooSoon;
        }
      }
    case 1:
      if (d.type.isAirport) {
        if (d.airport == null) {
          issues['airport'] = FormIssue.required;
        } else if (!service.airportCodes.contains(d.airport)) {
          issues['airport'] = FormIssue.notServed;
        }
        if (d.airline.trim().isEmpty) issues['airline'] = FormIssue.required;
        if (d.flightNumber.trim().isEmpty) {
          issues['flightNumber'] = FormIssue.required;
        }
      } else {
        if (d.origin.trim().isEmpty) issues['origin'] = FormIssue.required;
        if (d.destination.trim().isEmpty) {
          issues['destination'] = FormIssue.required;
        }
      }
    case 2:
      if (d.passengers < 1) issues['passengers'] = FormIssue.required;
      if (d.luggage < 0) issues['luggage'] = FormIssue.required;
      final vehicles = service.items;
      if (vehicles.isNotEmpty) {
        final vehicle = vehicles.where((v) => v.id == d.vehicleId).firstOrNull;
        if (vehicle == null) {
          issues['vehicle'] = FormIssue.required;
        } else if (vehicle.capacity != null) {
          if (d.passengers > vehicle.capacity!.passengers) {
            issues['passengers'] = FormIssue.overCapacity;
          }
          if (!vehicle.capacity!.holds(d.luggage, d.carryOn)) {
            issues['luggage'] = FormIssue.tooManyBags;
          }
        }
      }
  }
  return issues;
}

/// First invalid page (0..2), or null when the draft can be sent.
int? firstInvalidTripPage(TripDraft d, CatalogService s, DateTime nowWall) {
  for (var p = 0; p < 3; p++) {
    if (validateTripPage(d, p, s, nowWall).isNotEmpty) return p;
  }
  return null;
}

/// `POST /stays/:uuid/trips` body (ADR-010). Airport pickups are computed
/// by the resort, so only the flight time is sent for them.
Json tripPayload(TripDraft d, CatalogService service) {
  final wall = ResortClock.wallDateTime(d.day!, d.time.trim());
  final notes =
      d.terminal.trim().isEmpty ? '' : 'Terminal ${d.terminal.trim()}';
  return {
    'serviceId': service.id,
    if (d.vehicleId != null) 'itemId': d.vehicleId,
    'type': d.type.wire,
    if (d.type.isAirport) ...{
      'airportCode': d.airport,
      'flight': {
        'airline': d.airline.trim(),
        'number': d.flightNumber.trim(),
        'scheduledAt': wall,
        if (d.domestic && d.type == TripType.departure) 'domestic': true,
      },
      if (d.type == TripType.departure && d.pickupAt != null)
        'pickupAt':
            ResortClock.wallDateTime(d.pickupAt!, _clockOf(d.pickupAt!)),
    } else ...{
      'pickupAt': wall,
      'origin': d.origin.trim(),
      'destination': d.destination.trim(),
    },
    'passengers': d.passengers,
    'luggage': d.luggage,
    'carryOn': d.carryOn,
    if (d.childSeats > 0) 'childSeats': d.childSeats,
    if (notes.isNotEmpty) 'guestNotes': notes,
  };
}

// ---------------------------------------------------------------- BOOKING

enum BookingField { date, time, guests, notes, dietary, health }

/// A configured field; [question] is set for each wellness health question.
class BookingFieldSpec {
  const BookingFieldSpec(this.field, {this.question});
  final BookingField field;
  final LocalizedText? question;
}

/// Fields of this service's guest form (from its kind). Without a date the
/// Resort Host confirms it later (see [bookingPayload]).
List<BookingFieldSpec> bookingFields(CatalogService s) {
  final f = s.effectiveGuestForm;
  return [
    if (f.date) const BookingFieldSpec(BookingField.date),
    if (f.time || s.availability.timeSlots.isNotEmpty)
      const BookingFieldSpec(BookingField.time),
    if (f.guests) const BookingFieldSpec(BookingField.guests),
    if (f.dietary && asksDiet(s)) const BookingFieldSpec(BookingField.dietary),
    if (f.health)
      if (s.healthQuestions.isEmpty)
        const BookingFieldSpec(BookingField.health)
      else
        for (final q in s.healthQuestions)
          BookingFieldSpec(BookingField.health, question: q),
    if (f.notes) const BookingFieldSpec(BookingField.notes),
  ];
}

/// Experiences outside dining (boat trips, tours) never ask for a diet: staff use
/// the diet and allergies the guest saved in Preferences.
bool asksDiet(CatalogService s) =>
    s.kind != 'EXPERIENCE' || s.section == 'DINING';

/// The days a guest may book: from arrival (or today once in house) through
/// the departure day; without stay dates, from today for a year.
class DayRange {
  const DayRange(this.first, this.last);
  final DateTime first;
  final DateTime last;

  bool contains(DateTime day) => !day.isBefore(first) && !day.isAfter(last);
}

DayRange bookingDayRange(DateTime today,
    {DateTime? checkIn, DateTime? checkOut}) {
  final first = checkIn == null || checkIn.isBefore(today) ? today : checkIn;
  final last = checkOut ?? DateTime.utc(today.year + 1, today.month, today.day);
  return DayRange(first, last.isBefore(first) ? first : last);
}

/// The days a trip may be on: an arrival lands on the check-in day, a
/// departure leaves on the check-out day, a local trip is any day of the stay
/// from today. Without stay dates: from today for a year.
DayRange tripDayRange(TripType type, DateTime today,
    {DateTime? checkIn, DateTime? checkOut}) {
  if (checkIn == null || checkOut == null) {
    return DayRange(
        today, DateTime.utc(today.year + 1, today.month, today.day));
  }
  return switch (type) {
    TripType.arrival => DayRange(checkIn, checkIn),
    TripType.departure => DayRange(checkOut, checkOut),
    TripType.local =>
      bookingDayRange(today, checkIn: checkIn, checkOut: checkOut),
  };
}

/// Airport transfers offer arrival and departure; other transport, local trips.
List<TripType> tripTypesFor(CatalogService service) =>
    service.airportCodes.isNotEmpty
        ? const [TripType.arrival, TripType.departure]
        : const [TripType.local];

/// One day of the stay a booking may be placed on.
class StayDayChoice {
  const StayDayChoice(this.day, {required this.bookable});
  final DateTime day;

  /// False when the service's weekdays, blocked dates or lead time rule it out.
  final bool bookable;
}

/// Longest stay listed day by day; longer ranges keep the calendar.
const int maxListedStayDays = 31;

/// Check-in and check-out days and the resort's `HH:mm` times: a booking
/// starts no earlier than check-in on the arrival day and before check-out on
/// the departure day (early arrivals are booked by the Resort Host).
class StayHours {
  const StayHours(
      {this.checkIn, this.checkOut, this.checkInTime, this.checkOutTime});
  final DateTime? checkIn;
  final DateTime? checkOut;
  final String? checkInTime;
  final String? checkOutTime;

  bool allows(DateTime day, String start) {
    final from = checkInTime, until = checkOutTime;
    if (from != null && day == checkIn && start.compareTo(from) < 0) {
      return false;
    }
    return !(until != null && day == checkOut && start.compareTo(until) >= 0);
  }

  /// The [slots] a booking on [day] may use.
  List<TimeSlot> slots(List<TimeSlot> slots, DateTime? day) => day == null
      ? slots
      : [
          for (final s in slots)
            if (allows(day, s.start)) s
        ];
}

/// Each day of [stay] with whether [s] can be booked on it (a day whose time
/// slots all fall outside [hours] is not); empty when the range is too long
/// to list (no stay dates).
List<StayDayChoice> stayDayChoices(
    CatalogService s, DayRange stay, DateTime nowWall,
    {StayHours hours = const StayHours()}) {
  final count = stay.last.difference(stay.first).inDays + 1;
  if (count > maxListedStayDays) return const [];
  const spec = [BookingFieldSpec(BookingField.date)];
  return [
    for (var i = 0; i < count; i++)
      for (final day in [
        DateTime.utc(stay.first.year, stay.first.month, stay.first.day + i)
      ])
        StayDayChoice(day,
            bookable: validateBooking(
                        BookingDraft()..day = day, spec, s, nowWall,
                        stay: stay)
                    .isEmpty &&
                _hasSlotLeft(s, day, hours)),
  ];
}

bool _hasSlotLeft(CatalogService s, DateTime day, StayHours hours) {
  final slots = s.availability.timeSlots;
  return slots.isEmpty || hours.slots(slots, day).isNotEmpty;
}

/// Up to 4 fields fit one page; more become a wizard of <= 3 per page.
List<List<T>> paginateFields<T>(List<T> fields) {
  if (fields.length <= 4) return [fields];
  return [
    for (var i = 0; i < fields.length; i += 3)
      fields.sublist(i, i + 3 > fields.length ? fields.length : i + 3),
  ];
}

class BookingDraft {
  DateTime? day;

  /// One dish per guest (dining menus): item id → how many.
  final Map<String, int> dishes = {};
  int get dishCount => dishes.values.fold(0, (sum, n) => sum + n);
  String time = '';
  int guests = 0;
  String notes = '';
  String dietary = '';
  final Map<int, String> health = {};

  /// Answers to the service's booking-level questions.
  Answers answers = {};

  /// One answer map per guest for the per-guest questions.
  List<Answers> guestAnswers = [];
}

const List<String> _weekdays = [
  'MON',
  'TUE',
  'WED',
  'THU',
  'FRI',
  'SAT',
  'SUN'
];

/// Validates the [fields] of one page.
Map<BookingField, FormIssue> validateBooking(
  BookingDraft d,
  List<BookingFieldSpec> fields,
  CatalogService s,
  DateTime nowWall, {
  DayRange? stay,
}) {
  final issues = <BookingField, FormIssue>{};
  final a = s.availability;
  final asked = fields.map((f) => f.field).toSet();
  final earliest = nowWall.add(Duration(hours: a.minLeadHours ?? 0));
  if (asked.contains(BookingField.date)) {
    final day = d.day;
    if (day == null) {
      issues[BookingField.date] = FormIssue.required;
    } else if (stay != null && !stay.contains(day)) {
      issues[BookingField.date] = FormIssue.outsideStay;
    } else if (a.blockedDates.contains(ResortClock.isoDay(day)) ||
        (a.weekdays.isNotEmpty &&
            !a.weekdays.contains(_weekdays[day.weekday - 1]))) {
      issues[BookingField.date] = FormIssue.dayUnavailable;
    } else if (day.isBefore(ResortClock.dayOf(earliest))) {
      issues[BookingField.date] = FormIssue.tooSoon;
    }
  }
  if (asked.contains(BookingField.time)) {
    if (d.time.isEmpty) {
      issues[BookingField.time] = FormIssue.required;
    } else if (!isValidTime(d.time)) {
      issues[BookingField.time] = FormIssue.invalidTime;
    } else if (d.day != null && _at(d.day!, d.time).isBefore(earliest)) {
      issues[BookingField.time] = FormIssue.tooSoon;
    }
  }
  if (asked.contains(BookingField.guests)) {
    if (d.guests < 1) {
      issues[BookingField.guests] = FormIssue.required;
    } else if (a.minGuests != null && d.guests < a.minGuests!) {
      issues[BookingField.guests] = FormIssue.tooFewGuests;
    } else if (a.maxGuests != null && d.guests > a.maxGuests!) {
      issues[BookingField.guests] = FormIssue.tooManyGuests;
    }
  }
  return issues;
}

/// `POST /stays/:uuid/bookings` body.
/// What a guest may change on a REQUESTED booking: date, time and people.
List<BookingFieldSpec> changeableBookingFields(CatalogService s) => [
      for (final f in bookingFields(s))
        if (f.field == BookingField.date ||
            f.field == BookingField.time ||
            f.field == BookingField.guests)
          f,
    ];

/// Prefills the change form with the booking as the server holds it.
void prefillBookingDraft(BookingDraft d, GuestBooking b) {
  final day = DateTime.tryParse(b.scheduledDate);
  d.day = day == null ? null : DateTime.utc(day.year, day.month, day.day);
  d.time = b.scheduledTimeSlot;
  d.guests = b.partySize;
}

/// `PATCH /stays/:uuid/bookings/:id` body for the asked [fields].
Json bookingChangePayload(BookingDraft d, List<BookingFieldSpec> fields) {
  final asked = fields.map((f) => f.field).toSet();
  return {
    'scheduledDate': ResortClock.isoDay(d.day!),
    if (asked.contains(BookingField.time) && d.time.isNotEmpty)
      'scheduledTimeSlot': d.time,
    if (asked.contains(BookingField.guests) && d.guests > 0)
      'partySize': d.guests,
  };
}

/// Dining menus booked to the villa: the guest picks a dish for each guest
/// (several options with quantities) instead of one option.
bool dishPerGuest(CatalogService s) =>
    s.section == 'DINING' &&
    s.usageType == UsageType.booking &&
    s.items.isNotEmpty;

/// Whether the guest books [s] without a date (the Resort Host confirms it).
bool dateToConfirm(CatalogService s) =>
    !bookingFields(s).any((f) => f.field == BookingField.date);

/// Booking body. A service that asks no date books [defaultDay] (the arrival
/// day, or today once in house) flagged `dateToConfirm` for the Resort Host.
Json bookingPayload(BookingDraft d, CatalogService s,
    {String? itemId, DateTime? defaultDay}) {
  final fields = bookingFields(s);
  final toConfirm = dateToConfirm(s);
  final health = <String, String>{};
  for (var i = 0; i < fields.length; i++) {
    if (fields[i].field != BookingField.health) continue;
    final answer = d.health[i]?.trim() ?? '';
    if (answer.isEmpty) continue;
    health[fields[i].question?.en ?? 'health'] = answer;
  }
  final metadata = {
    if (d.notes.trim().isNotEmpty) 'notes': d.notes.trim(),
    if (d.dietary.trim().isNotEmpty) 'dietary': d.dietary.trim(),
    if (health.isNotEmpty) 'health': health,
    if (toConfirm) 'dateToConfirm': true,
    ..._answersMetadata(d, s),
  };
  final dishes = [
    for (final e in d.dishes.entries)
      if (e.value > 0) {'itemId': e.key, 'quantity': e.value}
  ];
  return {
    'serviceId': s.id,
    if (dishes.isNotEmpty)
      'items': dishes
    else if (itemId != null)
      'itemId': itemId,
    'scheduledDate': ResortClock.isoDay(toConfirm ? defaultDay! : d.day!),
    if (d.time.isNotEmpty) 'scheduledTimeSlot': d.time,
    if (d.guests > 0) 'partySize': d.guests,
    if (metadata.isNotEmpty) 'metadata': metadata,
  };
}

/// The service's time slots a booking of [itemId] may use: an option with a
/// time window keeps only the slots starting inside it.
List<TimeSlot> slotsFor(CatalogService service, String? itemId) {
  final window =
      service.items.where((i) => i.id == itemId).firstOrNull?.timeWindow;
  return [
    for (final s in service.availability.timeSlots)
      if (window == null ||
          (s.start.compareTo(window.start) >= 0 &&
              s.start.compareTo(window.end) <= 0))
        s
  ];
}

/// `answers` / `guestAnswers` for services with questions: only the visible,
/// non-blank answers, one map per guest of the party.
Json _answersMetadata(BookingDraft d, CatalogService s) {
  if (s.questions.isEmpty) return const {};
  final bookingQs = bookingQuestions(s.questions);
  final guestQs = guestQuestions(s.questions);
  final answers = cleanAnswers(bookingQs, d.answers);
  return {
    'answers': answers,
    if (guestQs.isNotEmpty)
      'guestAnswers': [
        for (var i = 0; i < d.guests; i++)
          cleanAnswers(
              guestQs, i < d.guestAnswers.length ? d.guestAnswers[i] : const {},
              context: answers),
      ],
  };
}
