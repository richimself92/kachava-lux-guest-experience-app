import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_admin_dashboard/application/list_query_store.dart';
import 'package:kachava_admin_dashboard/application/resort_settings_controller.dart';
import 'package:kachava_admin_dashboard/core/admin_theme.dart';
import 'package:kachava_admin_dashboard/core/resort_time.dart';
import 'package:kachava_admin_dashboard/domain/admin_settings.dart';
import 'package:kachava_admin_dashboard/domain/pms.dart';
import 'package:kachava_admin_dashboard/domain/reservation.dart';
import 'package:kachava_admin_dashboard/presentation/operations/reservations/reservations_screen.dart';
import 'package:kachava_admin_dashboard/presentation/workspaces/settings_workspace.dart';

import '../support/fake_operations.dart';
import '../support/fake_resort_repositories.dart';

StayDetail _linked(String? conflict, {int childrenToConfirm = 0}) {
  final base = testDetail(testRow('stay_a'));
  return StayDetail(
    row: base.row,
    nights: base.nights,
    guestsCount: base.guestsCount,
    email: base.email,
    phone: base.phone,
    language: base.language,
    occasion: base.occasion,
    resortHostStaffId: null,
    wifiSsid: base.wifiSsid,
    wifiPassword: base.wifiPassword,
    internalNotes: '',
    cancellationReason: null,
    statusHistory: const [],
    pms: StayPmsLink(
        provider: 'CLOUDBEDS',
        reservationId: 'CB-1001',
        conflict: conflict,
        childrenToConfirm: childrenToConfirm),
  );
}

void main() {
  group('stay detail', () {
    late FakeReservationRepository reservations;

    setUp(() => reservations = FakeReservationRepository()
      ..rows.add(testRow('stay_a')));

    Future<void> open(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: KachavaAdminTheme.build(),
        home: Scaffold(
          body: ReservationsScreen(
            reservations: reservations,
            guests: FakeGuestRepository(),
            villas: FakeVillaRepository(),
            queries: ListQueryStore(),
            staff: const [],
            isEs: false,
          ),
        ),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('row-reservations-stay_a')));
      await tester.pumpAndSettle();
    }

    testWidgets('linked stay: Cloudbeds chip and the overlap warning',
        (tester) async {
      reservations.details['stay_a'] = _linked(StayPmsLink.datesOverlap);
      await open(tester);
      expect(find.text('Cloudbeds #CB-1001'), findsOneWidget);
      expect(
          find.text('Dates changed in Cloudbeds overlap another stay — '
              'review the villa'),
          findsOneWidget);
    });

    testWidgets('no conflict: chip only; local stay: neither', (tester) async {
      reservations.details['stay_a'] = _linked(null);
      await open(tester);
      expect(find.byKey(const Key('stay-pms-chip')), findsOneWidget);
      expect(find.byKey(const Key('stay-pms-conflict')), findsNothing);
    });

    testWidgets('local stay has no chip', (tester) async {
      await open(tester);
      expect(find.byKey(const Key('stay-pms-chip')), findsNothing);
    });

    testWidgets('children without ages: one warning with the count',
        (tester) async {
      reservations.details['stay_a'] = _linked(null, childrenToConfirm: 2);
      await open(tester);
      expect(find.byKey(const Key('stay-pms-children-to-confirm')),
          findsOneWidget);
      expect(
          find.text('Confirm the ages of 2 children (only under 3 are free)'),
          findsOneWidget);
      expect(find.byKey(const Key('stay-pms-conflict')), findsNothing);
    });

    testWidgets('no children to confirm: no warning', (tester) async {
      reservations.details['stay_a'] = _linked(null);
      await open(tester);
      expect(
          find.byKey(const Key('stay-pms-children-to-confirm')), findsNothing);
    });

    testWidgets('linked stay: source set in Cloudbeds, staff can correct it',
        (tester) async {
      reservations.details['stay_a'] = _linked(null);
      await open(tester);
      expect(find.byKey(const Key('reservation-source-cloudbeds')),
          findsOneWidget);
      expect(find.byTooltip('Set in Cloudbeds'), findsOneWidget);
      expect(find.byKey(const Key('reservation-source-edit')), findsOneWidget);
    });

    testWidgets('manual stay: editable source, no Cloudbeds hint',
        (tester) async {
      await open(tester);
      expect(find.byKey(const Key('reservation-source-edit')), findsOneWidget);
      expect(
          find.byKey(const Key('reservation-source-cloudbeds')), findsNothing);
    });

    testWidgets('folio: payments managed in Cloudbeds when linked',
        (tester) async {
      reservations.folioView = const StayFolio(
          services: [],
          rating: null,
          ratingNote: '',
          charges: [],
          totalUSD: 0,
          pmsIntegrated: true);
      await open(tester);
      await tester.ensureVisible(find.text('Folio'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Folio'));
      await tester.pumpAndSettle();
      expect(find.text('Managed in Cloudbeds'), findsOneWidget);
      expect(find.text('No PMS integration'), findsNothing);
    });
  });

  /// The focused multi-line field keeps scrolling itself into view: blur it first.
  Future<void> tapAgencySave(WidgetTester tester) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    final save = find.byKey(const Key('settings-pms-agency-save'));
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
  }

  group('settings › Cloudbeds', () {
    Future<FakeSettingsRepository> pump(WidgetTester tester, PmsSettings pms,
        {bool isEs = false}) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = FakeSettingsRepository(
          AdminSettings(timeZone: 'America/Cancun', pms: pms));
      final controller = ResortSettingsController(repo);
      addTearDown(controller.dispose);
      await controller.load();
      await tester.pumpWidget(MaterialApp(
        theme: KachavaAdminTheme.build(),
        home: Scaffold(
          body: SettingsWorkspace(
            settings: controller,
            timeZones: testTimeZones,
            zoneResolver: const FixedOffsetResolver(Duration(hours: -5)),
            isEs: isEs,
          ),
        ),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings-tab-cloudbeds')));
      await tester.pumpAndSettle();
      return repo;
    }

    testWidgets('status, last sync in resort time, error and connection',
        (tester) async {
      await pump(
          tester,
          PmsSettings(
            configured: true,
            lastSyncAt: DateTime.utc(2026, 11, 25, 15),
            lastSyncStatus: PmsSettings.statusError,
            lastError: 'Cloudbeds HTTP 500',
          ));
      expect(find.text('Connected'), findsOneWidget);
      expect(find.text('Nov 25 · 10:00'), findsOneWidget);
      expect(find.text('Error'), findsOneWidget);
      expect(find.text('Cloudbeds HTTP 500'), findsOneWidget);
      expect(
          find.byTooltip(
              'The API key is managed by the technical team in Secret Manager.'),
          findsOneWidget);
    });

    testWidgets('no API key; never synced', (tester) async {
      await pump(tester, const PmsSettings());
      expect(find.text('No API key'), findsOneWidget);
      expect(find.text('Never'), findsOneWidget);
    });

    testWidgets('switch and frequency PATCH {pms:{autoSync, intervalMinutes}}',
        (tester) async {
      final repo = await pump(
          tester, const PmsSettings(configured: true, checkEveryMinutes: 15));
      await tester.tap(find.byKey(const Key('settings-pms-auto')));
      await tester.pumpAndSettle();
      expect(repo.pmsUpdates.last.toJson(), {
        'pms': {'autoSync': true, 'intervalMinutes': 60}
      });
      await tester.tap(find.byKey(const Key('settings-pms-interval')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('3 h').last);
      await tester.pumpAndSettle();
      expect(repo.pmsUpdates.last.toJson(), {
        'pms': {'autoSync': true, 'intervalMinutes': 180}
      });
      expect(repo.stored.pms?.intervalMinutes, 180);
      expect(find.text('Saved'), findsOneWidget);
    });

    testWidgets('only frequencies >= the server check are offered',
        (tester) async {
      await pump(
          tester,
          const PmsSettings(
              configured: true, checkEveryMinutes: 360, intervalMinutes: 720));
      await tester.tap(find.byKey(const Key('settings-pms-interval')));
      await tester.pumpAndSettle();
      expect(find.text('6 h'), findsWidgets);
      expect(find.text('24 h'), findsWidgets);
      expect(find.text('3 h'), findsNothing);
      expect(find.text('15 min'), findsNothing);
    });

    testWidgets('a daily check renders "Every 24 h" as text with a tooltip',
        (tester) async {
      final repo = await pump(tester, const PmsSettings(configured: true));
      expect(find.byKey(const Key('settings-pms-interval')), findsNothing);
      expect(
          find.byKey(const Key('settings-pms-interval-fixed')), findsOneWidget);
      expect(find.text('Every 24 h'), findsOneWidget);
      expect(
          find.byTooltip(
              'Automatic check runs once a day; use Sync for anything sooner.'),
          findsOneWidget);
      await tester.tap(find.byKey(const Key('settings-pms-auto')));
      await tester.pumpAndSettle();
      expect(repo.pmsUpdates.last.toJson(), {
        'pms': {'autoSync': true, 'intervalMinutes': 1440}
      });
    });

    testWidgets('a failed save keeps the server value', (tester) async {
      final repo = await pump(tester, const PmsSettings(configured: true));
      repo.failUpdate = Exception('offline');
      await tester.tap(find.byKey(const Key('settings-pms-auto')));
      await tester.pumpAndSettle();
      final toggle = tester.widget<Switch>(find.descendant(
          of: find.byKey(const Key('settings-pms-auto')),
          matching: find.byType(Switch)));
      expect(toggle.value, isFalse);
      expect(find.text("Couldn't save"), findsOneWidget);
    });

    testWidgets('Spanish', (tester) async {
      await pump(tester, const PmsSettings(), isEs: true);
      expect(find.text('Sin API key'), findsOneWidget);
      expect(find.text('Sincronización automática'), findsOneWidget);
      expect(find.text('Cada 24 h'), findsOneWidget);
      expect(
          find.byTooltip('Una reserva de Cloudbeds es VPO cuando su plan de '
              'tarifa o código promocional está en esta lista.'),
          findsOneWidget);
    });

    testWidgets('VPO rule: shows the stored lists, one per line',
        (tester) async {
      await pump(
          tester,
          const PmsSettings(
              vpoRule: VpoRule(
                  ratePlanNames: ['VPO Owners', 'Friends'],
                  promoCodes: ['VPO2026'])));
      expect(find.text('VPO rule'), findsOneWidget);
      expect(
          find.byTooltip('A Cloudbeds booking is VPO when its rate plan name '
              'or promo code is listed here.'),
          findsOneWidget);
      final plans = tester.widget<TextField>(find.descendant(
          of: find.byKey(const Key('settings-pms-vpo-plans')),
          matching: find.byType(TextField)));
      expect(plans.controller?.text, 'VPO Owners\nFriends');
      expect(find.text('VPO2026'), findsOneWidget);
    });

    testWidgets('VPO rule: Save sends both lists with the current choice',
        (tester) async {
      final repo = await pump(
          tester, const PmsSettings(configured: true, autoSync: true));
      await tester.enterText(
          find.byKey(const Key('settings-pms-vpo-plans')), ' VPO Owners \n\n');
      await tester.enterText(
          find.byKey(const Key('settings-pms-vpo-codes')), 'vpo2026\nowner');
      await tester
          .ensureVisible(find.byKey(const Key('settings-pms-vpo-save')));
      await tester.tap(find.byKey(const Key('settings-pms-vpo-save')));
      await tester.pumpAndSettle();
      expect(repo.pmsUpdates.last.toJson(), {
        'pms': {
          'autoSync': true,
          'intervalMinutes': 1440,
          'vpoRule': {
            'ratePlanNames': ['VPO Owners'],
            'promoCodes': ['vpo2026', 'owner'],
          },
        }
      });
      expect(repo.stored.pms?.vpoRule.promoCodes, ['VPO2026', 'OWNER']);
      expect(find.text('Saved'), findsOneWidget);
    });

    testWidgets('VPO rule: more than 20 entries is refused locally',
        (tester) async {
      final repo = await pump(tester, const PmsSettings(configured: true));
      await tester.enterText(find.byKey(const Key('settings-pms-vpo-codes')),
          List.generate(21, (i) => 'C$i').join('\n'));
      await tester
          .ensureVisible(find.byKey(const Key('settings-pms-vpo-save')));
      await tester.tap(find.byKey(const Key('settings-pms-vpo-save')));
      await tester.pumpAndSettle();
      expect(repo.pmsUpdates, isEmpty);
    });

    testWidgets('the switch alone does not send vpoRule', (tester) async {
      final repo = await pump(tester, const PmsSettings(configured: true));
      await tester.tap(find.byKey(const Key('settings-pms-auto')));
      await tester.pumpAndSettle();
      final sent = repo.pmsUpdates.last.toJson()['pms'] as Map;
      expect(sent.containsKey('vpoRule'), isFalse);
      expect(sent.containsKey('agencyRule'), isFalse);
    });

    testWidgets('agency sources: shows the stored names, one per line',
        (tester) async {
      await pump(
          tester,
          const PmsSettings(
              agencyRule: AgencyRule(sourceNames: ['SAIL', 'Lux Travel'])));
      expect(find.text('Marketing agencies'), findsOneWidget);
      expect(
          find.byTooltip('A Cloudbeds booking comes from a marketing agency '
              'when its source is listed here.'),
          findsOneWidget);
      final names = tester.widget<TextField>(find.descendant(
          of: find.byKey(const Key('settings-pms-agency-names')),
          matching: find.byType(TextField)));
      expect(names.controller?.text, 'SAIL\nLux Travel');
    });

    testWidgets('agency sources: Save sends the list with the current choice',
        (tester) async {
      final repo = await pump(
          tester, const PmsSettings(configured: true, autoSync: true));
      await tester.enterText(
          find.byKey(const Key('settings-pms-agency-names')), ' SAIL \n\n');
      await tapAgencySave(tester);
      await tester.pumpAndSettle();
      expect(repo.pmsUpdates.last.toJson(), {
        'pms': {
          'autoSync': true,
          'intervalMinutes': 1440,
          'agencyRule': {
            'sourceNames': ['SAIL'],
          },
        }
      });
      expect(repo.stored.pms?.agencyRule.sourceNames, ['SAIL']);
      expect(find.text('Saved'), findsOneWidget);
    });

    testWidgets('agency sources: more than 20 names is refused locally',
        (tester) async {
      final repo = await pump(tester, const PmsSettings(configured: true));
      await tester.enterText(find.byKey(const Key('settings-pms-agency-names')),
          List.generate(21, (i) => 'A$i').join('\n'));
      await tapAgencySave(tester);
      await tester.pumpAndSettle();
      expect(repo.pmsUpdates, isEmpty);
    });

    testWidgets('agency sources in Spanish', (tester) async {
      await pump(tester, const PmsSettings(), isEs: true);
      expect(find.text('Agencias de marketing'), findsOneWidget);
    });
  });
}
