import 'package:flutter/material.dart';

import '../../../application/resort_settings_controller.dart';
import '../../../core/pms_strings.dart';
import '../../../core/theme/kachava_tokens.dart';
import '../../../domain/pms.dart';
import '../../components/components.dart';

/// "Sync with Cloudbeds" (HOST_ADMIN only) with its progress and one-line
/// outcome, plus "Last sync X min ago" from `settings.pms.lastSyncAt`.
/// A sync that brought new reservations offers "See N to assign".
class CloudbedsSyncBar extends StatefulWidget {
  const CloudbedsSyncBar({
    super.key,
    required this.pms,
    required this.canSync,
    required this.onSynced,
    required this.isEs,
    this.settings,
    this.clock = DateTime.now,
    this.onSeePending,
  });

  final PmsRepository pms;
  final bool canSync;

  /// Runs after a server-confirmed sync (reload the lists).
  final VoidCallback onSynced;
  final bool isEs;
  final ResortSettingsController? settings;
  final DateTime Function() clock;

  /// Opens "To assign"; `null` hides the shortcut (e.g. already there).
  final VoidCallback? onSeePending;

  @override
  State<CloudbedsSyncBar> createState() => _CloudbedsSyncBarState();
}

class _CloudbedsSyncBarState extends State<CloudbedsSyncBar> {
  bool _syncing = false;
  String? _outcome;
  bool _failed = false;
  int _newPending = 0;

  PmsStrings get _s => PmsStrings(widget.isEs);

  Future<void> _sync() async {
    setState(() {
      _syncing = true;
      _outcome = null;
      _newPending = 0;
    });
    try {
      final summary = await widget.pms.sync();
      _newPending = summary.newPending;
      _show(_s.summary(summary), failed: false);
      widget.onSynced();
    } catch (error) {
      _show(_failure(error), failed: true);
    }
    await widget.settings?.refresh();
  }

  void _show(String text, {required bool failed}) {
    if (!mounted) return;
    setState(() {
      _syncing = false;
      _outcome = text;
      _failed = failed;
    });
  }

  String _failure(Object error) => switch (error) {
        PmsNotConfiguredException() => _s.notConfigured,
        PmsSyncFailedException(:final message) when message.isNotEmpty =>
          message,
        _ => _s.syncFailed,
      };

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: KachavaTokens.space2,
      runSpacing: KachavaTokens.space1,
      children: [
        if (_outcome case final text?) _outcomeLine(text),
        if (_seePending() case final button?) button,
        _lastSync(),
        if (widget.canSync) _button(),
        InfoTooltip(_s.syncInfo),
      ],
    );
  }

  Widget _outcomeLine(String text) => Text(
        text,
        key: Key(_failed ? 'pms-sync-error' : 'pms-sync-summary'),
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: _failed ? KachavaTokens.danger : KachavaTokens.ink),
      );

  Widget? _seePending() {
    final open = widget.onSeePending;
    if (open == null || _failed || _newPending <= 0) return null;
    return TextButton(
      key: const Key('pms-see-pending'),
      onPressed: open,
      child: Text(_s.seePending(_newPending)),
    );
  }

  Widget _lastSync() {
    final settings = widget.settings;
    Widget line() => Text(
          _s.lastSync(settings?.settings?.pms?.lastSyncAt, widget.clock()),
          key: const Key('pms-last-sync'),
          style: Theme.of(context)
              .textTheme
              .bodySmall
              ?.copyWith(color: KachavaTokens.muted),
        );
    if (settings == null) return line();
    return ListenableBuilder(listenable: settings, builder: (_, __) => line());
  }

  Widget _button() => OutlinedButton(
        key: const Key('pms-sync'),
        onPressed: _syncing ? null : _sync,
        child: _syncing
            ? Row(mainAxisSize: MainAxisSize.min, children: [
                const SizedBox.square(
                    key: Key('pms-sync-progress'),
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2)),
                const SizedBox(width: KachavaTokens.space2),
                Text(_s.syncing),
              ])
            : Text(_s.syncNow),
      );
}
