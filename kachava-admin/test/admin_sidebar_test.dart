import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_admin_dashboard/core/theme/kachava_tokens.dart';
import 'package:kachava_admin_dashboard/domain/admin_enums.dart';
import 'package:kachava_admin_dashboard/main.dart';
import 'package:kachava_admin_dashboard/presentation/navigation/admin_nav_list.dart';
import 'support/fake_operations.dart';
import 'support/fake_resort_repositories.dart';

void main() {
  Future<void> pumpApp(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform, (MethodCall methodCall) async => null);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });
    await tester.pumpWidget(KachavaAdminApp(
        resort: fakeResortRepositories(),
        timeZones: testTimeZones,
        operations: FakeOperations().deps));
    await tester.pumpAndSettle();
  }

  Finder inSidebar(Finder f) => find.descendant(
      of: find.byKey(const Key('desktop-sidebar')), matching: f);

  group('Desktop sidebar (1440x900)', () {
    testWidgets('test_sidebar_showsHeaderSectionsAndOnlyBuiltModules',
        (tester) async {
      await pumpApp(tester, const Size(1440, 900));
      expect(find.byKey(const Key('desktop-sidebar')), findsOneWidget);
      expect(
          inSidebar(find.byKey(const Key('admin-logotype'))), findsOneWidget);
      expect(inSidebar(find.text('KACHAVA LUX')), findsNothing);
      expect(inSidebar(find.text('COMMAND CENTER')), findsOneWidget);
      for (final label in [
        'GUEST OPERATIONS',
        'OPERATIONS',
        'Dashboard',
        'Reservations',
        'Villas',
        'Services',
        'Experiences',
        'Dining',
        'Transportation',
        'Wellness',
        'Guests',
        'Tasks',
        'Notifications',
      ]) {
        expect(inSidebar(find.text(label)), findsOneWidget, reason: label);
      }
      for (final hidden in [
        'TEAM',
        'SANCTUARY COMMAND · ONLINE',
      ]) {
        expect(inSidebar(find.text(hidden)), findsNothing, reason: hidden);
      }
      final texts = tester
          .widgetList<Text>(inSidebar(find.byType(Text)))
          .map((t) => t.data ?? '');
      for (final text in texts) {
        expect(RegExp(r'^\d').hasMatch(text), isFalse, reason: text);
      }
      expect(find.byKey(const Key('nav-tab-admin-folio')), findsNothing);
    });

    testWidgets('test_header_logotypeFitsBeforeCompactPill', (tester) async {
      await pumpApp(tester, const Size(1440, 900));
      expect(
          tester.getSize(find.byKey(const Key('desktop-sidebar'))).width, 300);
      final logo = tester
          .widget<Image>(inSidebar(find.byKey(const Key('admin-logotype'))));
      expect((logo.image as AssetImage).assetName,
          'assets/brand/kachava-lux-logotype.png');
      expect(logo.semanticLabel, 'Kachava Lux');
      final logoBox =
          tester.getRect(inSidebar(find.byKey(const Key('admin-logotype'))));
      final pillBox = tester.getRect(inSidebar(find.text('COMMAND CENTER')));
      expect(logoBox.right, lessThanOrEqualTo(pillBox.left));
      expect(logoBox.height, greaterThan(0));
      final pill = tester.widget<Text>(inSidebar(find.text('COMMAND CENTER')));
      expect(pill.style?.fontSize, 11); // klLabel
      expect(pill.style?.color, KachavaTokens.muted);
      expect(tester.takeException(), isNull);
    });

    testWidgets('test_selectedItem_usesWashAndBrandLeftRule_andTapSwitches',
        (tester) async {
      await pumpApp(tester, const Size(1440, 900));
      final dashText = tester.widget<Text>(inSidebar(find.text('Dashboard')));
      expect(dashText.style?.fontWeight, FontWeight.w500);
      expect(dashText.style?.color, KachavaTokens.ink);
      final resText = tester.widget<Text>(inSidebar(find.text('Reservations')));
      expect(resText.style?.fontWeight, FontWeight.w400);
      expect(resText.style?.color, KachavaTokens.ink);

      final selectedBox = tester.widget<Ink>(find.descendant(
          of: find.byKey(const Key('nav-tab-admin-overview')),
          matching: find.byType(Ink)));
      final decoration = selectedBox.decoration! as BoxDecoration;
      // MUJI: active item = wash + 1px brand rule on the left, square corners.
      expect(decoration.color, KachavaTokens.wash);
      final border = decoration.border! as Border;
      expect(border.left.color, KachavaTokens.brand);
      expect(border.left.width, 1);
      expect(decoration.borderRadius, isNull);

      final idleBox = tester.widget<Ink>(find.descendant(
          of: find.byKey(const Key('nav-tab-admin-stays')),
          matching: find.byType(Ink)));
      expect((idleBox.decoration! as BoxDecoration).color, isNull);

      await tester.tap(find.byKey(const Key('nav-tab-admin-stays')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('workspace-admin-stays')), findsOneWidget);
      final resAfter =
          tester.widget<Text>(inSidebar(find.text('Reservations')));
      expect(resAfter.style?.fontWeight, FontWeight.w500);
    });

    testWidgets('test_navCountBadge_isPlainTabularNumber_pendingWhenPositive',
        (tester) async {
      await tester.pumpWidget(const MaterialApp(
          home: Scaffold(
              body: Column(children: [
        NavCountBadge(key: Key('n5'), count: 5),
        NavCountBadge(key: Key('n0'), count: 0),
      ]))));
      final five = tester.widget<Text>(find.text('5'));
      expect(five.style?.color, KachavaTokens.pending);
      expect(five.style?.fontFeatures,
          contains(const FontFeature.tabularFigures()));
      expect(tester.widget<Text>(find.text('0')).style?.color,
          KachavaTokens.muted);
      expect(
          find.descendant(
              of: find.byKey(const Key('n5')),
              matching: find.byType(DecoratedBox)),
          findsNothing);
    });

    testWidgets('test_scrollDownButton_appearsOnlyWhenListOverflows',
        (tester) async {
      Widget host(double height) => MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 280,
                height: height,
                child: AdminNavList(
                  activeTab: AdminWorkspaceTab.adminOverview,
                  isEs: false,
                  onSelect: (_) {},
                ),
              ),
            ),
          );
      // Tall enough for every visible menu item (Dining and Wellness too).
      tester.view.physicalSize = const Size(1440, 1500);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(host(1400));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sidebar-scroll-down')), findsNothing);

      await tester.pumpWidget(host(150));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sidebar-scroll-down')), findsOneWidget);
      // Each tap scrolls 80% of the viewport; it hides at the end.
      for (var i = 0;
          i < 20 &&
              find
                  .byKey(const Key('sidebar-scroll-down'))
                  .evaluate()
                  .isNotEmpty;
          i++) {
        await tester.tap(find.byKey(const Key('sidebar-scroll-down')),
            warnIfMissed: false);
        await tester.pumpAndSettle();
      }
      expect(find.byKey(const Key('sidebar-scroll-down')), findsNothing);
    });
  });

  group('Mobile drawer (375) and tablet rail (800)', () {
    testWidgets('test_mobile_drawer_opensFromMenu_listsItems_closesOnSelect',
        (tester) async {
      await pumpApp(tester, const Size(375, 812));
      expect(find.byKey(const Key('desktop-sidebar')), findsNothing);
      expect(find.byKey(const Key('mobile-bottom-nav')), findsNothing);
      expect(find.byKey(const Key('mobile-nav-drawer')), findsNothing);

      await tester.tap(find.byKey(const Key('mobile-nav-menu-button')));
      await tester.pumpAndSettle();
      final drawer = find.byKey(const Key('mobile-nav-drawer'));
      expect(drawer, findsOneWidget);
      for (final label in [
        'Dashboard',
        'Requests',
        'Messages',
        'Reservations'
      ]) {
        expect(find.descendant(of: drawer, matching: find.text(label)),
            findsOneWidget);
      }
      await tester.tap(find.byKey(const Key('nav-tab-admin-stays')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('mobile-nav-drawer')), findsNothing);
      expect(find.byKey(const Key('workspace-admin-stays')), findsOneWidget);
    });

    testWidgets('test_tablet_rail_showsIconButtonsWithTooltips',
        (tester) async {
      await pumpApp(tester, const Size(800, 900));
      expect(find.byKey(const Key('tablet-compact-rail')), findsOneWidget);
      for (final id in [
        'admin-overview',
        'admin-stays',
        'admin-villas',
        'admin-services',
        'admin-section-experiences',
        'admin-section-dining',
        'admin-section-wellness',
        'admin-guests',
        'admin-tasks',
        'admin-notifications',
      ]) {
        expect(find.byKey(Key('nav-tab-$id')), findsOneWidget, reason: id);
      }
      expect(find.byKey(const Key('nav-tab-admin-larder')), findsNothing);
      expect(find.byTooltip('Reservations'), findsOneWidget);
      expect(find.byTooltip('Tasks'), findsOneWidget);
      await tester.tap(find.byKey(const Key('nav-tab-admin-tasks')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('workspace-admin-tasks')), findsOneWidget);
    });
  });
}
