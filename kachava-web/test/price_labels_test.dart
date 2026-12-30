import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_guest_portal/core/i18n/l10n.dart';
import 'package:kachava_guest_portal/domain/catalog.dart';

/// One way to read a price everywhere (Edgar, item 3): the amount in USD,
/// then its unit; "Included" and "On request" when there is no amount.
void main() {
  const en = L10n(Lang.en), es = L10n(Lang.es);

  ServicePricing p(PricingMode mode, [double? amount]) =>
      ServicePricing(mode: mode, amount: amount);

  test('every amount says USD, then its unit', () {
    expect(en.price(p(PricingMode.perPerson, 120), null), '\$120 USD / person');
    expect(en.price(p(PricingMode.perHour, 80), null), '\$80 USD / hour');
    expect(en.price(p(PricingMode.perUnit, 12.5), null), '\$12.50 USD / item');
    expect(en.price(p(PricingMode.fixed, 300), null), '\$300 USD');
    expect(
        es.price(p(PricingMode.perPerson, 120), null), '\$120 USD / persona');
  });

  test('a range of item prices reads from–to in USD', () {
    expect(en.price(p(PricingMode.fixed), (40, 75)), '\$40–75 USD');
    expect(en.price(p(PricingMode.perPerson), (40, 40)), '\$40 USD / person');
  });

  test('no amount: Included or On request', () {
    expect(en.price(p(PricingMode.included), null), 'Included ✓');
    expect(en.price(p(PricingMode.onRequest), null), 'On request');
    expect(en.price(p(PricingMode.fixed), null), 'On request');
  });

  test('a vehicle names what its price covers', () {
    expect(en.vehiclePrice(95, TransportPriceBasis.perVehicle),
        '\$95 USD / vehicle');
    expect(en.vehiclePrice(40, TransportPriceBasis.perTrip), '\$40 USD / trip');
    expect(es.vehiclePrice(95, TransportPriceBasis.perVehicle),
        '\$95 USD / vehículo');
    expect(en.vehiclePrice(95, null), '\$95 USD');
  });

  test('a transport service reads its price basis', () {
    final s = CatalogService.fromJson({
      'id': 's1',
      'name': {'en': 'Cancún Airport Round Trip'},
      'transport': {'priceBasis': 'PER_VEHICLE'},
    });
    expect(s.priceBasis, TransportPriceBasis.perVehicle);
    expect(CatalogService.fromJson({'id': 's2'}).priceBasis, isNull);
  });
}
