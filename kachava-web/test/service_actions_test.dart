import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_guest_portal/core/i18n/l10n.dart';
import 'package:kachava_guest_portal/domain/catalog.dart';
import 'package:kachava_guest_portal/presentation/services/service_actions.dart';

CatalogService _booking(PricingMode mode) => CatalogService(
      id: 'gym',
      section: 'WELLNESS',
      usageType: UsageType.booking,
      name: LocalizedText.empty,
      pricing: ServicePricing(mode: mode),
    );

void main() {
  const en = L10n(Lang.en), es = L10n(Lang.es);

  test('a service included with the stay is requested, not booked', () {
    final gym = _booking(PricingMode.included);
    expect(primaryLabel(en, gym), 'Request');
    expect(primaryLabel(es, gym), 'Solicitar');
  });

  test('a priced booking keeps "Book"', () {
    expect(primaryLabel(en, _booking(PricingMode.perPerson)), 'Book');
    expect(primaryLabel(en, _booking(PricingMode.onRequest)), 'Book');
  });
}
