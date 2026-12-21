import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_guest_portal/domain/catalog.dart';
import 'package:kachava_guest_portal/domain/order_cart.dart';

import 'support/fixtures.dart';

/// Lux Bar: two bottles and two free mixers, 6 mixers per bottle.
CatalogService luxBar({int? mixersPerBottle = 6}) =>
    CatalogService.fromJson(serviceJson(
      id: 'luxbar',
      section: 'IN_VILLA',
      usageType: 'ORDER',
      kind: 'BAR',
      bar: {
        'ageConfirmationRequired': true,
        if (mixersPerBottle != null) 'mixersPerBottle': mixersPerBottle,
      },
      items: [
        itemJson('gin', nameEn: 'Gin', price: 157.09, category: 'Spirits'),
        itemJson('vodka', nameEn: 'Vodka', price: 92.71, category: 'Spirits'),
        itemJson('tonic', nameEn: 'Tonic water', price: 0, category: 'Mixers'),
        itemJson('cola', nameEn: 'Coca-Cola', price: 0, category: 'Mixers'),
      ],
    ));

void main() {
  test('the bar reads its mixers per bottle', () {
    expect(luxBar().mixersPerBottle, 6);
    expect(luxBar(mixersPerBottle: null).mixersPerBottle, isNull);
  });

  test('items priced at 0 are the mixers; each bottle includes 6', () {
    final cart = OrderCart(luxBar())
      ..set('vodka', 1)
      ..set('tonic', 2)
      ..set('cola', 1);
    expect(cart.isMixer(cart.service.items[2]), isTrue);
    expect(cart.isMixer(cart.service.items[0]), isFalse);
    expect((cart.bottles, cart.mixers, cart.mixerAllowance), (1, 3, 6));
  });

  test('mixers stop at what the bottles include', () {
    final cart = OrderCart(luxBar())..set('vodka', 1);
    cart.set('tonic', 9);
    expect(cart.quantityOf('tonic'), 6);
    cart.set('cola', 1);
    expect(cart.quantityOf('cola'), 0, reason: 'no bottle left to cover it');
    expect(OrderCart(luxBar()).maxFor(luxBar().items[2]), 0,
        reason: 'no bottle, no mixer');
  });

  test('fewer bottles give back the extra mixers, last ones first', () {
    final cart = OrderCart(luxBar())
      ..set('gin', 1)
      ..set('vodka', 1)
      ..set('tonic', 6)
      ..set('cola', 4);
    cart.set('vodka', 0);
    expect((cart.quantityOf('tonic'), cart.quantityOf('cola')), (6, 0));
  });

  test('a saved order loads whole, whatever order its lines come in', () {
    final cart = OrderCart.restore(luxBar(),
        draft: const {'cola': 2, 'tonic': 3, 'gin': 1});
    expect((cart.bottles, cart.mixers), (1, 5));
  });

  test('a bar without mixers per bottle treats 0-priced items as items', () {
    final cart = OrderCart(luxBar(mixersPerBottle: null))..set('tonic', 9);
    expect(cart.quantityOf('tonic'), 9);
    expect(cart.isMixer(cart.service.items[2]), isFalse);
  });
}
