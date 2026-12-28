import 'package:flutter/material.dart';

import '../../application/portal_controller.dart';
import '../../data/guest_api.dart';
import '../../domain/catalog.dart';
import '../../domain/forms.dart';
import '../../domain/journey.dart';
import '../../domain/transfer_times.dart';
import '../../domain/trip.dart';
import '../common/widgets.dart';
import 'form_scaffold.dart';
import 'trip_review.dart';
import '../services/included_label.dart';

/// TRIP wizard: 1 When → 2 Flight (or Route) → 3 Group → 4 Review → Send.
/// 1.1 and 3.1 preset the type; drafts are saved per guest.
class TripWizard extends StatefulWidget {
  const TripWizard({
    super.key,
    required this.controller,
    required this.service,
    required this.title,
    this.presetType,
    this.core,
    this.alternatives = const [],
  });

  final PortalController controller;
  final CatalogService service;
  final String title;
  final TripType? presetType;

  /// Core journey task (1.1 / 3.1): offers "I arrange my own".
  final CoreTask? core;

  /// Every airport transfer service (one per airport): the guest picks the
  /// airport and the trip uses the service that serves it. Empty = [service].
  final List<CatalogService> alternatives;

  @override
  State<TripWizard> createState() => _TripWizardState();
}

class _TripWizardState extends State<TripWizard> {
  /// The included tag of a vehicle the stay's inclusion covers.
  String? _includedOf(CatalogItem vehicle) =>
      includedItemLabelOf(widget.controller, _service.id, vehicle.id);

  List<CatalogService> get _choices =>
      widget.alternatives.isEmpty ? [widget.service] : widget.alternatives;

  /// The service of the chosen airport (until one is chosen, [service]),
  /// with the vehicles this stay's source is offered (VPO: the included ones).
  CatalogService get _service {
    final code = _d.airport;
    final serving =
        _choices.where((s) => code != null && s.airportCodes.contains(code));
    final service = serving.isEmpty ? widget.service : serving.first;
    return service.forSource(widget.controller.stay?.reservationSource ?? '');
  }

  /// The airports of every choice, in order.
  List<String> get _airportCodes =>
      {for (final s in _choices) ...s.airportCodes}.toList();
  late TripDraft _d;
  int _page = 0;
  bool _busy = false;
  bool _showIssues = false;
  String? _error;
  late final TextEditingController _airline,
      _flight,
      _terminal,
      _origin,
      _destination;

  String get _draftKey =>
      widget.core?.id ?? 'section:${widget.service.section}';
  TransferOptions get _options =>
      widget.controller.stay?.transferOptions ?? const TransferOptions();

  /// Times offered on page 1: landing / flight times for airport trips,
  /// guest pickup hours for local trips (every 15 min when none are set).
  List<String> get _timeChoices {
    final pickups = pickupTimes(_options);
    return _d.type.isAirport || pickups.isEmpty ? flightTimes() : pickups;
  }

  /// The departure pickup shown in Review: chosen, else the first choice.
  DateTime? get _reviewPickup {
    final suggested = suggestedDeparturePickup(_d, _options);
    if (suggested == null) return null;
    final choices = departurePickupChoices(suggested, _options);
    if (choices.isEmpty) return null;
    return choices.contains(_d.pickupAt) ? _d.pickupAt : choices.first;
  }

  /// A change to the flight drops the chosen pickup (the suggestion moves).
  void _flightChanged(VoidCallback change) => setState(() {
        change();
        _d.pickupAt = null;
      });

  @override
  void initState() {
    super.initState();
    final type = widget.presetType ?? tripTypesFor(widget.service).first;
    final saved = widget.controller.readDraft(_draftKey);
    _d = saved == null ? TripDraft(type) : TripDraft.fromJson(type, saved);
    if (_d.airport == null && _airportCodes.length == 1) {
      _d.airport = _airportCodes.single;
    }
    _fitDay();
    if (saved == null) {
      _d.passengers = (widget.controller.stay?.guestsCount ?? 1).clamp(1, 100);
    }
    _airline = TextEditingController(text: _d.airline);
    _flight = TextEditingController(text: _d.flightNumber);
    _terminal = TextEditingController(text: _d.terminal);
    _origin = TextEditingController(text: _d.origin);
    _destination = TextEditingController(text: _d.destination);
  }

  @override
  void dispose() {
    for (final c in [_airline, _flight, _terminal, _origin, _destination]) {
      c.dispose();
    }
    super.dispose();
  }

  void _sync() {
    _d
      ..airline = _airline.text
      ..flightNumber = _flight.text
      ..terminal = _terminal.text
      ..origin = _origin.text
      ..destination = _destination.text;
  }

  void _changeType(TripType type) {
    _sync();
    final old = _d.toJson();
    setState(() => _d = TripDraft.fromJson(type, old)..day = null);
    _fitDay();
  }

  /// The days this trip may be on (arrival: check-in day; departure:
  /// check-out day; local: the stay).
  DayRange get _days {
    final stay = widget.controller.stay;
    return tripDayRange(_d.type, widget.controller.clock.today(),
        checkIn: stay?.checkIn, checkOut: stay?.checkOut);
  }

  /// A one-day trip (arrival, departure) takes that day; a saved day outside
  /// the stay is cleared.
  void _fitDay() {
    final days = _days;
    if (days.first == days.last) {
      _d.day = days.first;
    } else if (_d.day != null && !days.contains(_d.day!)) {
      _d.day = null;
    }
  }

  Map<String, FormIssue> get _issues =>
      validateTripPage(_d, _page, _service, widget.controller.clock.nowWall());

  void _next() {
    _sync();
    if (_issues.isNotEmpty) {
      setState(() => _showIssues = true);
      return;
    }
    setState(() {
      _showIssues = false;
      _page++;
    });
  }

  void _saveAndExit() {
    _sync();
    widget.controller.saveDraft(_draftKey, _d.toJson());
    Navigator.of(context).pop();
  }

  /// "I arrange my own" is stored on the stay; the wizard closes only after
  /// the server confirms.
  Future<void> _ownArrangement() async {
    final l10n = widget.controller.l10n;
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await widget.controller.markOwnArrangement(widget.core!);
    if (!mounted) return;
    switch (result) {
      case ApiOk():
        Navigator.of(context).pop();
      case ApiFailed():
        setState(() {
          _busy = false;
          _error = failureMessage(l10n, result);
        });
    }
  }

  Future<void> _send() async {
    final l10n = widget.controller.l10n;
    final invalid =
        firstInvalidTripPage(_d, _service, widget.controller.clock.nowWall());
    if (invalid != null) {
      setState(() {
        _page = invalid;
        _showIssues = true;
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    if (_d.type == TripType.departure) _d.pickupAt = _reviewPickup;
    final result =
        await widget.controller.createTrip(tripPayload(_d, _service));
    if (!mounted) return;
    switch (result) {
      case ApiOk():
        widget.controller.clearDraft(_draftKey);
        Navigator.of(context).pop();
        showPortalToast(context, l10n.tripSent);
      case ApiFailed():
        setState(() {
          _busy = false;
          _error = failureMessage(l10n, result);
        });
    }
  }

  String? _issue(String field) {
    if (!_showIssues) return null;
    final i = _issues[field];
    return i == null ? null : widget.controller.l10n.issue(i);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.controller.l10n;
    final review = _page == tripPageCount - 1;
    return FormScaffold(
      l10n: l10n,
      title: widget.title,
      page: _page,
      pages: tripPageCount,
      busy: _busy,
      error: _error,
      onRetry: _send,
      onBack: _page == 0 ? null : () => setState(() => _page--),
      info: _d.type.isAirport ? l10n.pickupInfo : null,
      primaryLabel: review ? l10n.send : l10n.nextPage,
      onPrimary: review ? _send : _next,
      secondaryLabel: l10n.saveExit,
      onSecondary: _saveAndExit,
      children: switch (_page) {
        0 => _when(),
        1 => _d.type.isAirport ? _flightPage() : _routePage(),
        2 => [
            TripGroup(
              l10n: widget.controller.l10n,
              draft: _d,
              service: _service,
              issueOf: _issue,
              update: setState,
              includedOf: _includedOf,
            ),
          ],
        _ => [
            TripReview(
              l10n: widget.controller.l10n,
              draft: _d,
              service: _service,
              onEdit: () => setState(() => _page = 0),
              pickup: _reviewPickup,
              includedOf: _includedOf,
            ),
          ],
      },
    );
  }

  List<Widget> _when() {
    final l10n = widget.controller.l10n;
    final types = tripTypesFor(_service);
    final days = _days;
    final cover = _service.cover;
    return [
      // The transfer's own photo (admin catalog cover) sets the scene.
      if (cover != null)
        Padding(
          key: const Key('trip-hero'),
          padding: const EdgeInsets.only(bottom: 16),
          child: ServicePhoto(image: cover, l10n: l10n),
        ),
      if (widget.presetType == null && types.length > 1)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: SegmentedButton<TripType>(
            segments: [
              for (final t in types)
                ButtonSegment(
                  value: t,
                  label: Text(
                      switch (t) {
                        TripType.arrival => l10n.arrivalTrip,
                        TripType.departure => l10n.departureTrip,
                        TripType.local => l10n.localTrip,
                      },
                      maxLines: 2,
                      textAlign: TextAlign.center),
                ),
            ],
            selected: {_d.type},
            onSelectionChanged: (s) => _changeType(s.first),
          ),
        ),
      LabeledField(
        label: l10n.dateLabel,
        issue: _issue('day'),
        child: DateField(
          fieldKey: const Key('trip-date'),
          l10n: l10n,
          value: _d.day,
          first: days.first,
          last: days.last,
          onChanged: (d) => setState(() => _d.day = d),
        ),
      ),
      LabeledField(
        label: switch (_d.type) {
          TripType.arrival => l10n.landingTime,
          TripType.departure => l10n.flightTime,
          TripType.local => l10n.pickupTime,
        },
        issue: _issue('time'),
        child: DropdownButtonFormField<String>(
          key: const Key('trip-time'),
          initialValue: _timeChoices.contains(_d.time) ? _d.time : null,
          menuMaxHeight: 320,
          items: [
            for (final t in _timeChoices)
              DropdownMenuItem(value: t, child: Text(l10n.time(t))),
          ],
          onChanged: (v) => _flightChanged(() => _d.time = v ?? ''),
        ),
      ),
      if (widget.core != null)
        TextButton(
          key: const Key('trip-own'),
          onPressed: _busy ? null : _ownArrangement,
          child: Text(l10n.arrangeOwn),
        ),
    ];
  }

  List<Widget> _flightPage() {
    final l10n = widget.controller.l10n;
    return [
      LabeledField(
        label: l10n.airport,
        issue: _issue('airport'),
        child: DropdownButtonFormField<String>(
          key: const Key('trip-airport'),
          initialValue: _d.airport,
          items: [
            for (final code in _airportCodes)
              DropdownMenuItem(
                  value: code, child: Text(_options.airportLabel(code))),
          ],
          // Another airport may be another service: its own vehicles.
          onChanged: (v) => _flightChanged(() => _d
            ..airport = v
            ..vehicleId = null),
        ),
      ),
      if (_d.type == TripType.departure)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: SegmentedButton<bool>(
            key: const Key('trip-flight-kind'),
            segments: [
              ButtonSegment(
                  value: false, label: Text(l10n.internationalFlight)),
              ButtonSegment(value: true, label: Text(l10n.domesticFlight)),
            ],
            selected: {_d.domestic},
            onSelectionChanged: (s) =>
                _flightChanged(() => _d.domestic = s.first),
          ),
        ),
      LabeledField(
        label: l10n.airline,
        issue: _issue('airline'),
        child: TextField(key: const Key('trip-airline'), controller: _airline),
      ),
      LabeledField(
        label: l10n.flightNo,
        issue: _issue('flightNumber'),
        child: TextField(
          key: const Key('trip-flight'),
          controller: _flight,
          textCapitalization: TextCapitalization.characters,
        ),
      ),
      LabeledField(
        label: l10n.terminalOpt,
        child:
            TextField(key: const Key('trip-terminal'), controller: _terminal),
      ),
      if (_d.type == TripType.departure) ..._villaPickup(),
    ];
  }

  /// Departure: the suggested villa pickup or up to 3 hours earlier.
  List<Widget> _villaPickup() {
    final l10n = widget.controller.l10n;
    final suggested = suggestedDeparturePickup(_d, _options);
    final choices = suggested == null
        ? const <DateTime>[]
        : departurePickupChoices(suggested, _options);
    if (choices.isEmpty) {
      return [
        Text(l10n.pickupByResort,
            key: const Key('trip-pickup-by-resort'),
            style: const TextStyle(fontSize: 14)),
      ];
    }
    final value = choices.contains(_d.pickupAt) ? _d.pickupAt! : choices.first;
    return [
      LabeledField(
        label: l10n.villaPickup,
        info: l10n.villaPickupInfo,
        child: DropdownButtonFormField<DateTime>(
          key: const Key('trip-pickup'),
          initialValue: value,
          items: [
            for (final t in choices)
              DropdownMenuItem(
                  value: t, child: Text(l10n.pickupLabel(t, _d.day))),
          ],
          onChanged: (v) => setState(() => _d.pickupAt = v),
        ),
      ),
    ];
  }

  List<Widget> _routePage() {
    final l10n = widget.controller.l10n;
    return [
      LabeledField(
        label: l10n.from,
        issue: _issue('origin'),
        child: TextField(key: const Key('trip-origin'), controller: _origin),
      ),
      LabeledField(
        label: l10n.to,
        issue: _issue('destination'),
        child: TextField(
            key: const Key('trip-destination'), controller: _destination),
      ),
    ];
  }
}
