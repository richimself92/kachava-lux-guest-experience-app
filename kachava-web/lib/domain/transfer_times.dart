import 'catalog.dart';
import 'forms.dart';
import 'json_read.dart';
import 'trip.dart';

/// How far back from the suggested departure pickup a guest may choose.
const departurePickupChoiceHours = 3;

/// Resort transfer rules sent with the stay (`transferOptions`): each active
/// airport's departure buffer (drive + international check-in), the hours a
/// domestic flight saves, and the resort-time window for guest pickups.
class TransferOptions {
  const TransferOptions({
    this.bufferHours = const {},
    this.domesticSavingHours = 0,
    this.windowStart = '',
    this.windowEnd = '',
    this.airportNames = const {},
  });

  factory TransferOptions.fromJson(Object? raw) {
    final json = asJson(raw);
    final window = asJson(json['pickupWindow']);
    return TransferOptions(
      bufferHours: {
        for (final a in asJsonList(json['airports']))
          if (a['departureBufferHours'] is num)
            asString(a['code']): (a['departureBufferHours'] as num).toDouble(),
      },
      domesticSavingHours:
          (json['domesticSavingHours'] as num?)?.toDouble() ?? 0,
      windowStart: asString(window['start']),
      windowEnd: asString(window['end']),
      airportNames: {
        for (final a in asJsonList(json['airports']))
          if (asString(a['name']).isNotEmpty)
            asString(a['code']): asString(a['name']),
      },
    );
  }

  /// Airport code → name from Settings; a code without one shows alone.
  final Map<String, String> airportNames;

  /// "Name (CODE)", or the code when the airport has no name.
  String airportLabel(String code) {
    final name = airportNames[code];
    return name == null ? code : '$name ($code)';
  }

  final Map<String, double> bufferHours;
  final double domesticSavingHours;

  /// `HH:mm` resort time; empty when the server sent no window.
  final String windowStart;
  final String windowEnd;

  bool get hasWindow => windowStart.isNotEmpty && windowEnd.isNotEmpty;
}

int _minutes(String hhmm) =>
    int.parse(hhmm.substring(0, 2)) * 60 + int.parse(hhmm.substring(3, 5));

String _clock(int minutes) => '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
    '${(minutes % 60).toString().padLeft(2, '0')}';

/// Landing or flight times: every 15 minutes, all day.
List<String> flightTimes() => [for (var m = 0; m < 24 * 60; m += 15) _clock(m)];

/// Guest pickup times: every 30 minutes inside the window (none without one).
List<String> pickupTimes(TransferOptions o) => !o.hasWindow
    ? const []
    : [
        for (var m = _minutes(o.windowStart);
            m <= _minutes(o.windowEnd);
            m += 30)
          _clock(m)
      ];

bool _inWindow(DateTime wall, TransferOptions o) {
  final m = wall.hour * 60 + wall.minute;
  return o.hasWindow &&
      m >= _minutes(o.windowStart) &&
      m <= _minutes(o.windowEnd);
}

/// The villa pickup for a departure (resort wall time): flight minus the
/// airport buffer (one hour less for domestic), rounded down to 30 minutes.
/// Null when the flight or the airport buffer is unknown.
DateTime? suggestedDeparturePickup(TripDraft d, TransferOptions o) {
  final buffer = o.bufferHours[d.airport];
  if (d.type != TripType.departure || buffer == null || d.day == null) {
    return null;
  }
  if (!isValidTime(d.time)) return null;
  final hours = buffer - (d.domestic ? o.domesticSavingHours : 0);
  final flight = d.day!.add(Duration(minutes: _minutes(d.time.trim())));
  final raw = flight.subtract(Duration(minutes: (hours * 60).round()));
  return raw.subtract(Duration(minutes: raw.minute % 30));
}

/// The suggested pickup first, then every 30 minutes up to
/// [departurePickupChoiceHours] earlier, only inside the pickup window.
List<DateTime> departurePickupChoices(DateTime suggested, TransferOptions o) =>
    [
      for (var step = 0; step <= departurePickupChoiceHours * 2; step++)
        suggested.subtract(Duration(minutes: 30 * step)),
    ].where((t) => _inWindow(t, o)).toList();

/// The largest vehicle capacity of the service, or null when none is set.
int? maxTripPassengers(CatalogService service) {
  final capacities = [
    for (final v in service.items)
      if (v.capacity != null) v.capacity!.passengers
  ];
  return capacities.isEmpty ? null : capacities.reduce((a, b) => a > b ? a : b);
}

/// Vehicles that fit [passengers], [bags] (large suitcases) and [carryOn]
/// (a vehicle without capacity always fits).
List<CatalogItem> vehiclesFor(CatalogService service, int passengers,
        {int bags = 0, int carryOn = 0}) =>
    [
      for (final v in service.items)
        if (v.capacity == null ||
            (v.capacity!.passengers >= passengers &&
                v.capacity!.holds(bags, carryOn)))
          v
    ];
