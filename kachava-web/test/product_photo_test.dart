import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_guest_portal/core/i18n/l10n.dart';
import 'package:kachava_guest_portal/domain/catalog.dart';
import 'package:kachava_guest_portal/domain/json_read.dart';
import 'package:kachava_guest_portal/presentation/forms/order_item_rows.dart';
import 'package:kachava_guest_portal/presentation/forms/preference_forms.dart';

import 'support/fixtures.dart';

const _l10n = L10n(Lang.en);

Json _photographed(String id) => {
      ...itemJson(id, nameEn: 'Product $id'),
      'image': {
        'storagePath': 'catalog/items/$id.jpg',
        'url': 'https://img.test/$id.jpg',
        'alt': {'en': id, 'es': id},
      },
    };

Future<BoxFit?> _photoFit(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
  return tester.widget<Image>(find.byType(Image).first).fit;
}

void main() {
  testWidgets('a pillow photo shows the whole product', (tester) async {
    final pillows = service(
        id: 'pillow',
        section: 'IN_VILLA',
        usageType: 'PREFERENCE',
        items: [_photographed('soft')]);

    final fit = await _photoFit(
        tester,
        PreferenceChoices(
            l10n: _l10n,
            service: pillows,
            selected: const {},
            onChanged: (_) {}));

    expect(fit, BoxFit.contain);
  });

  testWidgets('a bottle photo shows the whole bottle', (tester) async {
    final bottle = CatalogItem.fromJson(_photographed('gin'));

    final fit = await _photoFit(
        tester,
        OrderItemRow(
            l10n: _l10n,
            item: bottle,
            price: 157,
            quantity: 0,
            onQuantity: (_) {}));

    expect(fit, BoxFit.contain);
  });
}
