import 'package:flutter/material.dart';

import '../../application/resort_settings_controller.dart';
import '../../core/pms_strings.dart';
import '../../core/resort_time.dart';
import '../../core/theme/kachava_tokens.dart';
import '../../domain/pms.dart';
import '../components/components.dart';
import '../operations/ops_fields.dart';
import 'settings_cloudbeds_agency.dart';
import 'settings_cloudbeds_vpo.dart';

/// Settings › Cloudbeds: auto-sync switch and frequency (each change is one
/// `PATCH /admin/settings {pms}`; the UI shows only server-confirmed
/// values; frequencies below the server check `checkEveryMinutes` are not
/// offered, and a single option is plain text), the VPO rule
/// ([SettingsVpoRuleEditor]), the marketing agency sources
/// ([SettingsAgencyRuleEditor]), the last sync in resort time, its status and
/// error, and the connection ("Connected" / "No API key").
class SettingsCloudbedsSection extends StatefulWidget {
  const SettingsCloudbedsSection({
    super.key,
    required this.settings,
    required this.resortTime,
    required this.isEs,
  });

  final ResortSettingsController settings;
  final ResortTime resortTime;
  final bool isEs;

  @override
  State<SettingsCloudbedsSection> createState() =>
      _SettingsCloudbedsSectionState();
}

class _SettingsCloudbedsSectionState extends State<SettingsCloudbedsSection> {
  bool _saving = false;

  PmsStrings get _s => PmsStrings(widget.isEs);
  PmsSettings get _pms => widget.settings.settings?.pms ?? const PmsSettings();

  /// The stored frequency, or the nearest one the server check allows.
  int get _interval {
    final options = _pms.frequencyOptions;
    final current = _pms.intervalMinutes;
    return options.firstWhere((m) => m >= current, orElse: () => options.last);
  }

  Future<void> _save(
      {bool? autoSync,
      int? intervalMinutes,
      VpoRule? vpoRule,
      AgencyRule? agencyRule}) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    setState(() => _saving = true);
    try {
      await widget.settings.savePms(PmsSettingsPatch(
        autoSync: autoSync ?? _pms.autoSync,
        intervalMinutes: intervalMinutes ?? _interval,
        vpoRule: vpoRule,
        agencyRule: agencyRule,
      ));
      showAdminToastOn(messenger, _s.saved);
    } catch (error) {
      debugPrint('Cloudbeds settings not saved: $error');
      showAdminToastOn(messenger, _s.saveFailed,
          isError: true, isEs: widget.isEs);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.settings,
        builder: (context, _) => ListView(
          key: const Key('settings-cloudbeds'),
          padding: const EdgeInsets.all(KachavaTokens.space6),
          children: [
            Text(_s.cloudbeds,
                style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: KachavaTokens.space4),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _autoSync(),
                  _frequency(),
                  _vpoRule(),
                  _agencyRule(),
                  ..._facts(),
                ],
              ),
            ),
          ],
        ),
      );

  /// Own transparent Material: the page paints paper behind the tile.
  Widget _autoSync() => Material(
        type: MaterialType.transparency,
        child: SwitchListTile(
          key: const Key('settings-pms-auto'),
          contentPadding: EdgeInsets.zero,
          value: _pms.autoSync,
          onChanged: _saving ? null : (v) => _save(autoSync: v),
          title: Row(children: [
            Flexible(child: Text(_s.autoSync)),
            InfoTooltip(_s.autoSyncInfo),
          ]),
        ),
      );

  Widget _frequency() {
    final options = _pms.frequencyOptions;
    if (options.length == 1) return _fixedFrequency(options.single);
    return KeyedSubtree(
      key: ValueKey('pms-interval-${_pms.intervalMinutes}-$_saving'),
      child: AdminDropdownFormField<int>(
        label: _s.frequency,
        fieldKey: const Key('settings-pms-interval'),
        initialValue: options.contains(_pms.intervalMinutes)
            ? _pms.intervalMinutes
            : null,
        choices: [for (final m in options) AdminChoice(m, _s.interval(m))],
        onChanged: _saving
            ? null
            : (v) {
                if (v != null && v != _pms.intervalMinutes) {
                  _save(intervalMinutes: v);
                }
              },
        isEs: widget.isEs,
      ),
    );
  }

  /// The only frequency the server check allows: nothing to choose.
  Widget _fixedFrequency(int minutes) => Row(
        key: const Key('settings-pms-interval-fixed'),
        children: [
          Expanded(
              child: FactRow(label: _s.frequency, value: _s.every(minutes))),
          InfoTooltip(_s.checkInfo(_pms.checkEveryMinutes)),
        ],
      );

  Widget _vpoRule() {
    final rule = _pms.vpoRule;
    return SettingsVpoRuleEditor(
      key: ValueKey('pms-vpo-${rule.toJson()}'),
      rule: rule,
      enabled: !_saving,
      onSave: (next) => _save(vpoRule: next),
      isEs: widget.isEs,
    );
  }

  Widget _agencyRule() {
    final rule = _pms.agencyRule;
    return SettingsAgencyRuleEditor(
      key: ValueKey('pms-agency-${rule.toJson()}'),
      rule: rule,
      enabled: !_saving,
      onSave: (next) => _save(agencyRule: next),
      isEs: widget.isEs,
    );
  }

  List<Widget> _facts() {
    final pms = _pms;
    final at = pms.lastSyncAt;
    return [
      PanelHeading(_s.lastSyncLabel),
      FactRow(
          key: const Key('settings-pms-last-sync'),
          label: _s.lastSyncLabel,
          value: at == null
              ? _s.never
              : widget.resortTime.label(at, isEs: widget.isEs)),
      FactRow(
          key: const Key('settings-pms-status'),
          label: _s.status,
          value: _s.syncStatus(pms.lastSyncStatus)),
      if (pms.lastError case final error?)
        FactRow(
            key: const Key('settings-pms-error'),
            label: _s.lastError,
            value: error),
      _connection(pms.configured),
    ];
  }

  Widget _connection(bool configured) => Row(
        key: const Key('settings-pms-connection'),
        children: [
          Expanded(
            child: FactRow(
                label: _s.connection,
                value: configured ? _s.connected : _s.noApiKey),
          ),
          InfoTooltip(_s.apiKeyInfo),
        ],
      );
}
