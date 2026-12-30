import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_admin_dashboard/application/image_upload_deps.dart';
import 'package:kachava_admin_dashboard/application/resort_settings_controller.dart';
import 'package:kachava_admin_dashboard/core/admin_theme.dart';
import 'package:kachava_admin_dashboard/domain/staff_member.dart';
import 'package:kachava_admin_dashboard/presentation/workspaces/settings_workspace.dart';

import '../support/fake_resort_repositories.dart';
import '../support/fake_staff_roster.dart';
import '../support/fake_uploads.dart';

void main() {
  late FakeStaffRoster roster;
  late int changes;

  setUp(() {
    roster = FakeStaffRoster();
    changes = 0;
  });

  Future<void> pumpStaff(WidgetTester tester,
      {Size size = const Size(1440, 900),
      bool isEs = false,
      bool wired = true,
      ImageUploadDeps? uploads}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final settings = ResortSettingsController(FakeSettingsRepository());
    addTearDown(settings.dispose);
    await settings.load();
    await tester.pumpWidget(MaterialApp(
      theme: KachavaAdminTheme.build(),
      home: Scaffold(
        body: SettingsWorkspace(
          settings: settings,
          timeZones: testTimeZones,
          isEs: isEs,
          staff: wired ? roster : null,
          onStaffChanged: () => changes++,
          photoUploads: uploads,
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('settings-form')), findsOneWidget);
    await tester.tap(find.byKey(const Key('settings-tab-staff')));
    await tester.pumpAndSettle();
  }

  Future<void> fill(WidgetTester tester, String key, String text) async {
    await tester.enterText(find.byKey(Key(key)), text);
    await tester.pump();
  }

  Future<void> choose(WidgetTester tester, String key, String option) async {
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
    await tester.tap(find.text(option).last);
    await tester.pumpAndSettle();
  }

  testWidgets('roster table: 6 columns, name order, empty line',
      (tester) async {
    await pumpStaff(tester);
    expect(find.text('No staff yet'), findsOneWidget);

    roster.staff.addAll([testMember(2), testMember(1, isActive: false)]);
    await tester.tap(find.byKey(const Key('settings-tab-general')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings-tab-staff')));
    await tester.pumpAndSettle();

    for (final h in [
      'Name',
      'Role',
      'Department',
      'Email',
      'Phone',
      'Active'
    ]) {
      expect(find.text(h.toUpperCase()), findsWidgets, reason: h); // klLabel
    }
    expect(roster.queries.last.sort?.wireValue, 'fullName:asc');
    expect(find.text('Member 1'), findsOneWidget);
    expect(find.text('member2@test.local'), findsOneWidget);
    expect(find.text('Resort Host'), findsWidgets);
    expect(find.text('Inactive'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('create: required fields, then saved and pickers reloaded',
      (tester) async {
    await pumpStaff(tester);
    await tester.tap(find.byKey(const Key('primary-staff')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(roster.created, isEmpty);
    expect(find.text('Required'), findsWidgets);

    await fill(tester, 'staff-name', 'Lucia Perez');
    await choose(tester, 'staff-role', 'Coordinator');
    await choose(tester, 'staff-department', 'Culinary');
    await fill(tester, 'staff-email', 'lucia@resort');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email'), findsOneWidget);

    await fill(tester, 'staff-email', 'lucia@resort.test');
    await fill(tester, 'staff-phone', '+52 998');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final m = roster.created.single;
    expect(m.fullName, 'Lucia Perez');
    expect(m.rbacRole, StaffRole.departmentCoordinator);
    expect(m.department, StaffDepartment.culinary);
    expect(m.email, 'lucia@resort.test');
    expect(m.phone, '+52 998');
    expect(changes, 1);
    expect(find.text('Staff saved'), findsOneWidget);
    expect(find.text('Lucia Perez'), findsOneWidget);
  });

  testWidgets('a used email keeps the form open with one line', (tester) async {
    roster.staff.add(testMember(1));
    await pumpStaff(tester);
    await tester.tap(find.byKey(const Key('primary-staff')));
    await tester.pumpAndSettle();
    await fill(tester, 'staff-name', 'Other');
    await choose(tester, 'staff-role', 'Host admin');
    await choose(tester, 'staff-department', 'Wellness');
    await fill(tester, 'staff-email', 'member1@test.local');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Email already used'), findsOneWidget);
    expect(changes, 0);
  });

  testWidgets('a profile photo uploads to the staff folder and saves',
      (tester) async {
    roster.staff.add(testMember(1));
    final signer = FakeUploadSigner();
    await pumpStaff(tester,
        uploads: ImageUploadDeps(
            signer: signer,
            transport: FakeSignedUploadTransport(),
            picker: FakeImageFilePicker(pickedImage(name: 'lucia.png'))));
    await tester.tap(find.byKey(const Key('row-staff-staff_1')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('upload-staff-photo-pick')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(signer.calls.single['folder'], 'staff');
    expect(roster.updated.single.photoPath, 'staff/lucia.png');
    expect(roster.updated.single.toWriteJson()['photoPath'], 'staff/lucia.png');
  });

  testWidgets('edit and deactivate from the detail', (tester) async {
    roster.staff.add(testMember(1));
    await pumpStaff(tester);
    await tester.tap(find.byKey(const Key('row-staff-staff_1')));
    await tester.pumpAndSettle();

    await fill(tester, 'staff-name', 'Member One');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(roster.updated.single.fullName, 'Member One');
    expect(roster.updated.single.staffId, 'staff_1');

    await tester.tap(find.byKey(const Key('row-staff-staff_1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('staff-actions')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('staff-action-deactivate')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Deactivate').last);
    await tester.pumpAndSettle();

    expect(roster.activations.single, ('staff_1', false));
    expect(changes, 2);
    expect(find.text('Staff deactivated'), findsOneWidget);
    expect(find.text('Inactive'), findsOneWidget);
  });

  Future<void> deleteFromDetail(WidgetTester tester, String id,
      {String confirm = 'Delete'}) async {
    await tester.tap(find.byKey(Key('row-staff-$id')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('staff-actions')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('staff-action-delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(confirm).last);
    await tester.pumpAndSettle();
  }

  testWidgets('delete asks first, then removes the member from the table',
      (tester) async {
    roster.staff.addAll([testMember(1), testMember(2)]);
    await pumpStaff(tester);
    await tester.tap(find.byKey(const Key('row-staff-staff_1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('staff-actions')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('staff-action-delete')));
    await tester.pumpAndSettle();
    expect(find.text('Delete Member 1 from staff?'), findsOneWidget);
    await tester.tap(find.text('Cancel').last);
    await tester.pumpAndSettle();
    expect(roster.deleted, isEmpty);

    await tester.tap(find.byKey(const Key('staff-actions')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('staff-action-delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();

    expect(roster.deleted.single, 'staff_1');
    expect(changes, 1);
    expect(find.text('Staff deleted'), findsOneWidget);
    expect(find.text('Member 1'), findsNothing);
    expect(find.text('Member 2'), findsOneWidget);
  });

  testWidgets('delete of a member with assigned work keeps it and says why',
      (tester) async {
    roster.staff.add(testMember(1));
    roster.blockedIds.add('staff_1');
    await pumpStaff(tester, isEs: true);

    expect(find.text('Member 1'), findsOneWidget);
    await deleteFromDetail(tester, 'staff_1', confirm: 'Eliminar');

    expect(
        find.text('¿Estás seguro de que deseas eliminar a Member 1 del staff?'),
        findsNothing);
    expect(roster.staff, hasLength(1));
    expect(changes, 0);
    expect(find.text('Tiene trabajo asignado: reasígnalo o desactívalo'),
        findsOneWidget);
  });

  testWidgets('mobile 375 and Spanish: compact rows, no overflow',
      (tester) async {
    roster.staff.add(testMember(1, department: StaffDepartment.housekeeping));
    await pumpStaff(tester, size: const Size(375, 812), isEs: true);

    expect(find.text('Member 1'), findsOneWidget);
    expect(find.text('Resort Host · Limpieza'), findsOneWidget);
    expect(find.text('Personal'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('without a roster the tab shows one error line', (tester) async {
    await pumpStaff(tester, wired: false);
    expect(find.byKey(const Key('staff-not-connected')), findsOneWidget);
  });
}
