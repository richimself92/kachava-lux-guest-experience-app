import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_admin_dashboard/core/admin_theme.dart';
import 'package:kachava_admin_dashboard/domain/admin_service.dart';
import 'package:kachava_admin_dashboard/presentation/services/source_inclusions_matrix.dart';

import '../support/fake_service_catalog.dart';

AdminService _withInclusions(int n, List<Map<String, dynamic>> inclusions) =>
    AdminService.fromJson({
      ...testService(n, withCover: true).toDraftJson(),
      'packageInclusions': inclusions,
    });

void main() {
  late FakeServiceCatalogRepository repo;

  setUp(() {
    repo = FakeServiceCatalogRepository()
      ..seed([
        _withInclusions(1, [
          {'source': 'DIRECT_VPO', 'quantity': 1, 'perNight': true},
        ]),
        _withInclusions(2, [
          {
            'source': 'DIRECT_VPO',
            'quantity': 2,
            'choiceGroup': 'BESPOKE_CHOICE',
            'choiceOption': 'GOLF',
          },
        ]),
        testService(3, withCover: true),
      ]);
  });

  Future<void> pump(WidgetTester tester, {bool isEs = false}) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: KachavaAdminTheme.build(),
      home: Scaffold(
          body: SourceInclusionsMatrix(repository: repo, isEs: isEs)),
    ));
    await tester.pumpAndSettle();
  }

  String cell(WidgetTester tester, String key) => tester
      .widget<TextField>(find.descendant(
          of: find.byKey(Key(key)), matching: find.byType(TextField)))
      .controller!
      .text;

  testWidgets('one row per service, one column per source, with hints',
      (tester) async {
    await pump(tester);

    for (final h in ['OTA', 'Agency', 'Direct', 'VPO']) {
      expect(find.text(h), findsOneWidget, reason: h);
    }
    expect(cell(tester, 'matrix-s1-DIRECT_VPO'), '1');
    expect(cell(tester, 'matrix-s1-OTA'), '0');
    expect(cell(tester, 'matrix-s2-DIRECT_VPO'), '2');
    expect(find.text('/ night'), findsWidgets);
    expect(find.text('choice'), findsWidgets);
  });

  testWidgets('saving patches only the services that changed', (tester) async {
    await pump(tester);

    await tester.enterText(find.byKey(const Key('matrix-s1-OTA')), '1');
    await tester.enterText(find.byKey(const Key('matrix-s1-DIRECT_VPO')), '0');
    await tester.tap(find.byKey(const Key('matrix-save')));
    await tester.pumpAndSettle();

    expect(repo.patches, hasLength(1));
    expect(repo.patches.single['packageInclusions'], [
      {
        'source': 'OTA',
        'quantity': 1,
        'perNight': true,
        'choiceGroup': null,
        'choiceOption': null,
        'itemId': null,
      },
    ]);
    expect(find.text('Saved'), findsOneWidget);
  });

  testWidgets('Spanish headers', (tester) async {
    await pump(tester, isEs: true);
    expect(find.text('Agencia'), findsOneWidget);
    expect(find.text('Inclusiones por origen'), findsOneWidget);
  });
}
