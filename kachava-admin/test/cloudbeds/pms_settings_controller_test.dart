import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_admin_dashboard/application/resort_settings_controller.dart';
import 'package:kachava_admin_dashboard/domain/admin_settings.dart';
import 'package:kachava_admin_dashboard/domain/pms.dart';

import '../support/fake_resort_repositories.dart';

void main() {
  test('savePms keeps the server answer and notifies', () async {
    final repo = FakeSettingsRepository(
        const AdminSettings(pms: PmsSettings(configured: true)));
    final c = ResortSettingsController(repo);
    addTearDown(c.dispose);
    await c.load();
    var notified = 0;
    c.addListener(() => notified++);
    await c
        .savePms(const PmsSettingsPatch(autoSync: true, intervalMinutes: 720));
    expect(c.settings?.pms?.autoSync, isTrue);
    expect(c.settings?.pms?.intervalMinutes, 720);
    expect(c.settings?.pms?.configured, isTrue);
    expect(notified, 1);
  });

  test('refresh is silent and keeps values on failure', () async {
    final repo = FakeSettingsRepository(const AdminSettings(timeZone: 'UTC'));
    final c = ResortSettingsController(repo);
    addTearDown(c.dispose);
    await c.load();
    final statuses = <ResortSettingsStatus>[];
    c.addListener(() => statuses.add(c.status));
    repo.stored = const AdminSettings(timeZone: 'America/Cancun');
    await c.refresh();
    expect(c.settings?.timeZone, 'America/Cancun');
    expect(statuses, [ResortSettingsStatus.ready]);

    repo.failFetch = Exception('offline');
    await c.refresh();
    expect(c.settings?.timeZone, 'America/Cancun');
    expect(c.status, ResortSettingsStatus.ready);
  });
}
