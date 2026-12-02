import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_admin_dashboard/application/list_query_store.dart';
import 'package:kachava_admin_dashboard/core/admin_theme.dart';
import 'package:kachava_admin_dashboard/domain/admin_catalog_repositories.dart';
import 'package:kachava_admin_dashboard/domain/admin_villa.dart';
import 'package:kachava_admin_dashboard/domain/pms.dart';
import 'package:kachava_admin_dashboard/presentation/workspaces/villas_workspace.dart';

import '../support/fake_pms.dart';
import '../support/fake_resort_repositories.dart';

const PmsRoom _kan = PmsRoom(
    roomId: '668083-0',
    roomName: 'KAN(1)',
    roomTypeName: "Villa Ka'an — Heaven");
const PmsRoom _sel = PmsRoom(
    roomId: '668083-1', roomName: 'SEL(1)', roomTypeName: 'Villa Selva');
const String _kanLabel = "KAN(1) · Villa Ka'an — Heaven";

AdminVilla _villa({PmsRoom? room}) => AdminVilla.fromJson({
      'id': 'v1',
      'name': 'Villa 101',
      'category': 'Ocean',
      'capacity': 4,
      'operationalStatus': 'AVAILABLE',
      'housekeepingStatus': 'CLEAN',
      'maintenanceStatus': 'OK',
      'pmsRoom': room?.toJson(),
    });

void main() {
  late FakePmsRepository pms;

  setUp(() => pms = FakePmsRepository()..roomList.addAll([_kan, _sel]));

  Future<void> pump(WidgetTester tester, FakeVillaRepository repo,
      {bool withPms = true, bool isEs = false}) async {
    tester.view.physicalSize = const Size(1440, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: KachavaAdminTheme.build(),
      home: Scaffold(
        body: VillasWorkspace(
          repository: repo,
          queries: ListQueryStore(),
          pmsRooms: withPms ? pms.rooms : null,
          isEs: isEs,
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('row-villas-v1')));
    await tester.pumpAndSettle();
  }

  Future<void> choose(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.byKey(const Key('villa-pms-room')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('villa-pms-room')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('form-save')));
    await tester.pumpAndSettle();
  }

  testWidgets(
      '"Cloudbeds Villa Mapping": None first, choose one, save sends it',
      (tester) async {
    final repo = FakeVillaRepository([_villa()]);
    await pump(tester, repo);
    expect(find.text('CLOUDBEDS VILLA MAPPING'), findsOneWidget);
    expect(
        find.byTooltip('Link this villa to its Cloudbeds villa to suggest it '
            'when assigning reservations.'),
        findsOneWidget);
    expect(find.text('None'), findsOneWidget);
    await choose(tester, _kanLabel);
    await save(tester);
    expect(repo.villas.single.pmsRoom?.roomId, '668083-0');
    expect(repo.villas.single.pmsRoom?.roomName, 'KAN(1)');
  });

  testWidgets('a linked villa shows its room; None unlinks it', (tester) async {
    final repo = FakeVillaRepository([_villa(room: _kan)]);
    await pump(tester, repo);
    expect(find.text(_kanLabel), findsOneWidget);
    await choose(tester, 'None');
    await save(tester);
    expect(repo.villas.single.pmsRoom, isNull);
  });

  testWidgets('rooms unavailable: current value read-only, saving still works',
      (tester) async {
    pms.roomsError = const PmsNotConfiguredException();
    final repo = FakeVillaRepository([_villa(room: _kan)]);
    await pump(tester, repo);
    expect(find.text(_kanLabel), findsOneWidget);
    expect(find.text("Couldn't load Cloudbeds villas"), findsOneWidget);
    expect(find.byType(DropdownButtonFormField<String>).evaluate().length,
        3); // villa type + status + housekeeping, no Cloudbeds picker
    await save(tester);
    expect(find.byKey(const Key('detail-panel')), findsNothing);
    expect(repo.villas.single.pmsRoom?.roomId, '668083-0');
  });

  testWidgets('409: the room is linked to another villa, inline',
      (tester) async {
    final repo = FakeVillaRepository([_villa()]);
    await pump(tester, repo);
    await choose(tester, _kanLabel);
    repo.failWith = const PmsRoomTakenException('');
    await save(tester);
    expect(find.byKey(const Key('form-save-error')), findsOneWidget);
    expect(find.text('That Cloudbeds villa is linked to another villa'),
        findsOneWidget);

    repo.failWith = const PmsRoomTakenException('Room used by Villa 102');
    await save(tester);
    expect(find.text('Room used by Villa 102'), findsOneWidget);
  });

  testWidgets('without Cloudbeds wiring the field is hidden', (tester) async {
    await pump(tester, FakeVillaRepository([_villa()]), withPms: false);
    expect(find.byKey(const Key('villa-pms-room')), findsNothing);
  });

  testWidgets('Spanish', (tester) async {
    await pump(tester, FakeVillaRepository([_villa()]), isEs: true);
    expect(find.text('MAPEO DE VILLA EN CLOUDBEDS'), findsOneWidget);
    expect(find.text('Ninguna'), findsOneWidget);
  });
}
