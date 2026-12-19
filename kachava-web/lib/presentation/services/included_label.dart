import '../../application/portal_controller.dart';
import '../../domain/catalog.dart';

/// "Included in your package / stay ✓" while the guest's stay still covers
/// [service]; null when the guest pays for it.
String? includedLabelOf(PortalController controller, CatalogService service) {
  final stay = controller.stay;
  if (stay == null || !stay.includesInPackage(service.id)) return null;
  final l10n = controller.l10n;
  return stay.isPackage ? l10n.includedInPackage : l10n.includedInStay;
}

/// The included tag for one item of [serviceId] while the stay covers it
/// (a vehicle, a treatment); null when the guest pays for it.
String? includedItemLabelOf(
    PortalController controller, String serviceId, String itemId) {
  final stay = controller.stay;
  if (stay == null || !stay.includesItem(serviceId, itemId)) return null;
  final l10n = controller.l10n;
  return stay.isPackage ? l10n.includedInPackage : l10n.includedInStay;
}
