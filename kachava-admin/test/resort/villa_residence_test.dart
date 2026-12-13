import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_admin_dashboard/application/list_query_store.dart';
import 'package:kachava_admin_dashboard/core/admin_theme.dart';
import 'package:kachava_admin_dashboard/core/pms_strings.dart';
import 'package:kachava_admin_dashboard/presentation/workspaces/villas_workspace.dart';

import '../support/fake_resort_repositories.dart';

void main() {
  late FakeVillaRepository repo;

  setUp(() => repo = FakeVillaRepository(generatedVillas(1)));

  Future<void> openVilla(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: KachavaAdminTheme.build(),
      home: Scaffold(
        body: VillasWorkspace(
            repository: repo, queries: ListQueryStore(), isEs: false),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('row-villas-v1')));
    await tester.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(Key(key)).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key(key)).first);
    await tester.pumpAndSettle();
  }

  testWidgets('a category preset fills the residence policy, then saves',
      (tester) async {
    await openVilla(tester);
    await tapKey(tester, 'villa-preset');
    await tester.tap(find.text('Villa K’uhul — Divine').last);
    await tester.pumpAndSettle();

    expect(
        tester
            .widget<EditableText>(find.descendant(
                of: find.byKey(const Key('villa-max-adults')),
                matching: find.byType(EditableText)))
            .controller
            .text,
        '6');
    await tapKey(tester, 'form-save');

    final saved = repo.villas.single;
    expect(saved.category, 'Villa K’uhul — Divine');
    expect(saved.capacity, 8);
    expect(
        [saved.bedrooms, saved.maxAdults, saved.maxChildrenUnder3], [3, 6, 2]);
    expect(saved.bathrooms, 3.5);
    expect(saved.areaSqFt, 2560);
    expect(saved.highlights.en, contains('Santo Tomás marble'));
  });

  testWidgets('the hero photo path and occupancy fields are editable',
      (tester) async {
    await openVilla(tester);
    await tester.enterText(find.byKey(const Key('villa-max-adults')), '3');
    await tester.enterText(find.byKey(const Key('villa-max-infants')), '1');
    await tapKey(tester, 'villa-more');
    await tester.ensureVisible(find.byKey(const Key('villa-hero')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const Key('villa-hero')), 'catalog/villas/v1.jpg');
    await tapKey(tester, 'form-save');

    final saved = repo.villas.single;
    expect([saved.maxAdults, saved.maxChildrenUnder3], [3, 1]);
    expect(saved.heroImagePath, 'catalog/villas/v1.jpg');
  });

  test('the Cloudbeds link is a villa mapping, never a room', () {
    expect(const PmsStrings(false).cloudbedsRoom, 'Cloudbeds Villa Mapping');
    expect(const PmsStrings(true).cloudbedsRoom, 'Mapeo de villa en Cloudbeds');
  });
}
