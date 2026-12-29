import 'package:flutter/material.dart';

import '../../application/portal_controller.dart';
import '../../core/i18n/l10n.dart';
import '../../domain/catalog.dart';
import '../../domain/journey.dart';
import '../../domain/trip.dart';
import '../common/labels.dart';
import '../forms/booking_form.dart';
import '../forms/order_form.dart';
import '../forms/preference_forms.dart';
import '../forms/trip_wizard.dart';

/// Form title for [service]: its name (journey numbers are not shown).
String serviceTitle(PortalController c, CatalogService service) =>
    c.l10n.text(service.name);

/// Primary action label by usage type.
/// A booking included with every stay (e.g. the gym) is requested, not booked.
String primaryLabel(L10n l10n, CatalogService s) => switch (s.usageType) {
      UsageType.order => l10n.actionOrder,
      UsageType.booking when s.pricing.mode == PricingMode.included =>
        l10n.actionRequest,
      UsageType.booking => l10n.actionBook,
      UsageType.preference => l10n.actionChoose,
      UsageType.trip => l10n.actionPlanTrip,
      UsageType.unknown => l10n.unavailable,
    };

/// An included booking that asks no day or time only tells the guest it
/// exists (and its hours): there is nothing to request.
bool isInfoOnly(CatalogService s) {
  final form = s.effectiveGuestForm;
  return s.usageType == UsageType.booking &&
      s.pricing.mode == PricingMode.included &&
      !form.date &&
      !form.time;
}

/// Why the primary action is disabled (one line), or null.
String? disabledReason(L10n l10n, CatalogService s) {
  if (s.usageType == UsageType.unknown) return l10n.unavailable;
  if ((s.usageType == UsageType.order || s.usageType == UsageType.preference) &&
      s.items.isEmpty) {
    return l10n.noItems;
  }
  return null;
}

/// Opens the form for [service] by usage type (Order · Book · Choose · Plan trip).
Future<void> openServiceForm(
    BuildContext context, PortalController c, CatalogService service,
    {String? title}) {
  final heading = title ?? serviceTitle(c, service);
  final Widget page = switch (service.usageType) {
    UsageType.order =>
      OrderForm(controller: c, service: service, title: heading),
    UsageType.preference =>
      PreferenceForm(controller: c, service: service, title: heading),
    UsageType.trip =>
      TripWizard(controller: c, service: service, title: heading),
    _ => BookingForm(controller: c, service: service, title: heading),
  };
  return Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => page));
}

/// Opens a core journey task (1.1, 1.2, 3.1, 3.2).
Future<void> openCoreTask(
    BuildContext context, PortalController c, JourneyTask task) {
  final title = taskTitle(c.l10n, task);
  final Widget page = switch (task.core!) {
    CoreTask.flight => TripWizard(
        controller: c,
        service: task.services.first,
        alternatives: task.services,
        title: title,
        presetType: TripType.arrival,
        core: CoreTask.flight),
    CoreTask.departure => TripWizard(
        controller: c,
        service: task.services.first,
        alternatives: task.services,
        title: title,
        presetType: TripType.departure,
        core: CoreTask.departure),
    CoreTask.preferences =>
      PreferencesWizard(controller: c, services: task.services, title: title),
    CoreTask.rating => RatingForm(controller: c, title: title),
  };
  return Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => page));
}
