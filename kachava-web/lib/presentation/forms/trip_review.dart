import 'package:flutter/material.dart';

import '../../core/i18n/l10n.dart';
import '../../core/theme/kachava_colors.dart';
import '../../core/theme/kachava_theme.dart';
import '../../domain/catalog.dart';
import '../../domain/forms.dart';
import '../../domain/transfer_times.dart';
import '../../domain/trip.dart';
import '../common/widgets.dart';
import 'form_scaffold.dart';

/// Page 4 of the TRIP wizard: one-line summary, vehicle price and "Edit".
class TripReview extends StatelessWidget {
  const TripReview({
    super.key,
    required this.l10n,
    required this.draft,
    required this.service,
    required this.onEdit,
    this.pickup,
    this.includedOf = noneIncluded,
  });

  final L10n l10n;
  final TripDraft draft;
  final CatalogService service;
  final VoidCallback onEdit;

  /// The included tag of a vehicle the stay covers (null = priced).
  final String? Function(CatalogItem vehicle) includedOf;

  /// Departures: the villa pickup (chosen or suggested); null = resort sets it.
  final DateTime? pickup;

  String get _when => [
        if (draft.day != null) l10n.date(draft.day!),
        l10n.time(draft.time),
        if (draft.type.isAirport) draft.airport ?? '',
      ].where((s) => s.isNotEmpty).join(' · ');

  String get _what => [
        if (draft.type.isAirport) ...[
          draft.flightNumber.trim(),
          l10n.guests(draft.passengers),
          l10n.luggageLine(draft.luggage, draft.carryOn),
        ] else ...[
          '${draft.origin.trim()} → ${draft.destination.trim()}',
          l10n.guests(draft.passengers),
        ],
        if (draft.childSeats > 0) l10n.childSeatCount(draft.childSeats),
      ].join(' · ');

  @override
  Widget build(BuildContext context) {
    final vehicle =
        service.items.where((v) => v.id == draft.vehicleId).firstOrNull;
    const body = TextStyle(fontSize: 16, fontFeatures: KachavaTheme.tabular);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Expanded(
              child: Text(l10n.review,
                  style: Theme.of(context).textTheme.titleMedium)),
          TextButton(onPressed: onEdit, child: Text(l10n.edit)),
        ]),
        Text(_when, key: const Key('trip-review-when'), style: body),
        const SizedBox(height: 4),
        Text(_what, style: body),
        if (vehicle != null) ...[
          const SizedBox(height: 4),
          Row(children: [
            Expanded(child: Text(l10n.text(vehicle.name), style: body)),
            if (_vehiclePrice(vehicle) case final price?) ...[
              const SizedBox(width: 12),
              Flexible(
                child: Text(price,
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        fontFeatures: KachavaTheme.tabular)),
              ),
            ],
          ]),
        ],
        if (draft.type == TripType.departure)
          Row(children: [
            Flexible(
              child: Text(
                  pickup == null
                      ? l10n.pickupByResort
                      : '${l10n.villaPickup} · ${l10n.pickupLabel(pickup!, draft.day)}',
                  key: const Key('trip-review-pickup'),
                  style: const TextStyle(
                      fontSize: 14, color: KachavaColors.muted)),
            ),
            InfoTip(l10n.villaPickupInfo),
          ]),
      ],
    );
  }

  /// Included (package-only vehicle or covered by the stay), else its price.
  String? _vehiclePrice(CatalogItem v) =>
      includedOf(v) ??
      (v.packageOnly
          ? l10n.includedInPackage
          : v.priceUSD == null
              ? null
              : l10n.vehiclePrice(v.priceUSD!, service.priceBasis));
}

/// No vehicle is covered by the stay.
String? noneIncluded(CatalogItem vehicle) => null;

/// Page 3 of the TRIP wizard: passengers, bags and vehicle cards.
class TripGroup extends StatelessWidget {
  const TripGroup({
    super.key,
    required this.l10n,
    required this.draft,
    required this.service,
    required this.issueOf,
    required this.update,
    this.includedOf = noneIncluded,
  });

  final L10n l10n;
  final TripDraft draft;
  final CatalogService service;
  final String? Function(String field) issueOf;

  /// Applies a draft change and rebuilds the wizard.
  final void Function(VoidCallback change) update;

  /// The included tag of a vehicle the stay covers (null = priced).
  final String? Function(CatalogItem vehicle) includedOf;

  void _setPassengers(int v) => update(() {
        draft.passengers = v;
        if (draft.childSeats > v) draft.childSeats = v;
        _keepFittingVehicle();
      });

  void _setBags(int v) => update(() {
        draft.luggage = v;
        _keepFittingVehicle();
      });

  void _setCarryOns(int v) => update(() {
        draft.carryOn = v;
        _keepFittingVehicle();
      });

  List<CatalogItem> get _fitting => vehiclesFor(service, draft.passengers,
      bags: draft.luggage, carryOn: draft.carryOn);

  /// A vehicle the party or its bags no longer fit is unselected.
  void _keepFittingVehicle() {
    final fits = _fitting.any((x) => x.id == draft.vehicleId);
    if (!fits) draft.vehicleId = null;
  }

  @override
  Widget build(BuildContext context) {
    final max = maxTripPassengers(service);
    final vehicles = _fitting;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LabeledField(
          label: l10n.passengers,
          issue: issueOf('passengers'),
          info: max == null ? null : l10n.largeGroupInfo(max),
          child: QuantityStepper(
            key: const Key('trip-passengers'),
            label: l10n.passengers,
            value: draft.passengers,
            min: 1,
            max: max ?? 100,
            onChanged: _setPassengers,
          ),
        ),
        LabeledField(
          label: l10n.largeSuitcases,
          issue: issueOf('luggage'),
          info: l10n.largeSuitcaseInfo,
          child: QuantityStepper(
            key: const Key('trip-bags'),
            label: l10n.largeSuitcases,
            value: draft.luggage,
            max: 100,
            onChanged: _setBags,
          ),
        ),
        LabeledField(
          label: l10n.carryOns,
          info: l10n.carryOnInfo,
          child: QuantityStepper(
            key: const Key('trip-carry-ons'),
            label: l10n.carryOns,
            value: draft.carryOn,
            max: 100,
            onChanged: _setCarryOns,
          ),
        ),
        ..._childSeats(),
        if (service.items.isNotEmpty)
          LabeledField(
            label: l10n.vehicle,
            issue: issueOf('vehicle'),
            child: vehicles.isEmpty
                ? Text(l10n.bagsNoFit,
                    key: const Key('trip-bags-no-fit'),
                    style: const TextStyle(fontSize: 15))
                : Column(children: [for (final v in vehicles) _vehicle(v)]),
          ),
      ],
    );
  }

  /// "Child seats?" yes/no right under the party; yes asks how many.
  List<Widget> _childSeats() => [
        LabeledField(
          label: l10n.childSeatsQuestion,
          child: SegmentedButton<bool>(
            key: const Key('trip-child-seats'),
            segments: [
              ButtonSegment(value: true, label: Text(l10n.yes)),
              ButtonSegment(value: false, label: Text(l10n.no)),
            ],
            selected: {draft.childSeats > 0},
            onSelectionChanged: (s) =>
                update(() => draft.childSeats = s.first ? 1 : 0),
          ),
        ),
        if (draft.childSeats > 0)
          LabeledField(
            label: l10n.childSeats,
            child: QuantityStepper(
              key: const Key('trip-child-seat-count'),
              label: l10n.childSeats,
              value: draft.childSeats,
              min: 1,
              max: draft.passengers,
              onChanged: (v) => update(() => draft.childSeats = v),
            ),
          ),
      ];

  Widget _vehicle(CatalogItem v) => ChoiceCard(
        key: Key('vehicle-${v.id}'),
        selected: draft.vehicleId == v.id,
        title: l10n.text(v.name),
        subtitle: [
          if (v.capacity case final room?) ...[
            l10n.seats(room.passengers),
            l10n.vehicleRoom(room.luggage, room.carryOn),
          ],
          if (includedOf(v) case final included?)
            included
          else if (v.packageOnly)
            l10n.includedInPackage
          else if (v.priceUSD != null)
            l10n.vehiclePrice(v.priceUSD!, service.priceBasis)
          else
            l10n.vehicleOnRequest,
        ].join(' · '),
        leading: v.image == null
            ? null
            : ServicePhoto.product(
                image: v.image, l10n: l10n, aspectRatio: 16 / 9),
        onTap: () => update(() => draft.vehicleId = v.id),
      );
}
