import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_admin_dashboard/application/paged_list_controller.dart';
import 'package:kachava_admin_dashboard/presentation/components/components.dart';
import 'package:kachava_admin_dashboard/presentation/components/list/admin_table_column.dart';

import '../support/list_example.dart';

void main() {
  final filter = AdminListFilter(
    key: 'range',
    label: 'Dates',
    options: const [AdminFilterOption('2026-11-03..2026-11-03', 'Today')],
    pick: AdminFilterPick(
      label: 'Choose dates…',
      choose: (_, __) async => '2026-12-20..2027-01-05',
      describe: (v) => describeDateRange(v, isEs: false),
    ),
  );

  test('a chosen range is described as its days', () {
    expect(filter.labelFor('2026-12-20..2027-01-05'), 'Dec 20 – Jan 5');
    expect(filter.labelFor('2026-11-03..2026-11-03'), 'Today');
    expect(describeDateRange('soon', isEs: false), isNull);
  });

  testWidgets('mobile sheet: "Choose dates…" sets the draft, Apply sends it',
      (tester) async {
    final controller = PagedListController<ExampleRow>(
        fetch: ExampleFetcher(exampleSource(3)).call);
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showAdminFilterSheet<ExampleRow>(
                context: context,
                entity: 'items',
                controller: controller,
                filters: [filter],
                sortColumns: const []),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('filter-sheet-range')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose dates…').last);
    await tester.pumpAndSettle();
    expect(find.text('Dec 20 – Jan 5'), findsOneWidget);
    await tester.tap(find.byKey(const Key('filter-sheet-apply')));
    await tester.pumpAndSettle();
    expect(controller.query.filters, {'range': '2026-12-20..2027-01-05'});
  });
}
