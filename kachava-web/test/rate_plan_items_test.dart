import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_guest_portal/domain/catalog.dart';

Map<String, dynamic> _vehicle(String id, String name, double? price,
        [List<String> sources = const []]) =>
    {
      'itemId': id,
      'name': {'en': name, 'es': name},
      'priceUSD': price,
      'includedIn': [if (sources.isNotEmpty) 'VPO'],
      'includedInSources': sources,
    };

CatalogService _transport() => CatalogService.fromJson({
      'serviceId': 'transport',
      'section': 'TRANSPORTATION',
      'usageType': 'TRIP',
      'name': {'en': 'Private Transportation', 'es': 'Transporte privado'},
      'items': [
        _vehicle('paid', 'Cadillac Escalade', 300),
        _vehicle('vpo', 'Cadillac Escalade', null, ['DIRECT_VPO']),
        _vehicle('sprinter', 'Sprinter', 450),
      ],
    });

List<String> _ids(CatalogService s) => [for (final i in s.items) i.id];

void main() {
  test('includedIn is parsed; a package-only item has no price', () {
    final vpo = _transport().items[1];
    expect(vpo.includedIn, ['VPO']);
    expect(vpo.packageOnly, isTrue);
    expect(_transport().items[0].packageOnly, isFalse);
  });

  test('standard stays see the priced Escalade, never the VPO one', () {
    expect(
        _ids(_transport().forSource('DIRECT_STANDARD')), ['paid', 'sprinter']);
    expect(_ids(_transport().forSource('OTA')), ['paid', 'sprinter']);
  });

  test('VPO stays see the included Escalade instead of its paid twin', () {
    expect(_ids(_transport().forSource('DIRECT_VPO')), ['vpo', 'sprinter']);
  });

  test('a priced item named by an inclusion stays visible to everyone', () {
    final massage = CatalogService.fromJson({
      'serviceId': 'massage',
      'section': 'WELLNESS',
      'usageType': 'BOOKING',
      'name': {'en': 'Relaxing', 'es': 'Relajante'},
      'items': [
        _vehicle('60', '60 min', 145, ['DIRECT_VPO']),
        _vehicle('90', '90 min', 195),
      ],
    });
    expect(_ids(massage.forSource('DIRECT_STANDARD')), ['60', '90']);
    expect(_ids(massage.forSource('DIRECT_VPO')), ['60', '90']);
  });
}
