import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_guest_portal/core/i18n/l10n.dart';
import 'package:kachava_guest_portal/domain/catalog.dart';
import 'package:kachava_guest_portal/presentation/forms/order_item_rows.dart';

import 'support/fixtures.dart';

Future<void> _pumpRow(WidgetTester tester, CatalogItem item, Lang lang) =>
    tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: OrderItemRow(
                l10n: L10n(lang),
                item: item,
                price: 4.81,
                quantity: 0,
                onQuantity: (_) {}))));

void main() {
  final milk = CatalogItem.fromJson({
    ...itemJson('milk', nameEn: 'Whole milk'),
    'description': {'en': 'Lala · Carton 1 L', 'es': 'Lala · Cartón 1 L'},
  });

  testWidgets('a product row shows its brand and presentation under the name',
      (tester) async {
    await _pumpRow(tester, milk, Lang.en);

    expect(find.text('Whole milk'), findsOneWidget);
    expect(find.text('Lala · Carton 1 L'), findsOneWidget);
  });

  testWidgets('the brand line follows the guest language', (tester) async {
    await _pumpRow(tester, milk, Lang.es);

    expect(find.text('Lala · Cartón 1 L'), findsOneWidget);
  });

  testWidgets('a product without a description shows only name and price',
      (tester) async {
    final plain = CatalogItem.fromJson(itemJson('salt', nameEn: 'Salt'));
    await _pumpRow(tester, plain, Lang.en);

    final texts = tester.widgetList<Text>(find.byType(Text)).map((t) => t.data);
    expect(texts.where((t) => t != null && t.contains('·')), isEmpty);
  });
}
