import 'package:flutter/material.dart';

import '../../core/pms_strings.dart';
import '../../domain/pms.dart';
import '../components/components.dart';
import '../operations/ops_fields.dart';

/// Settings › Cloudbeds › Marketing agencies: Cloudbeds source names, one
/// per line, saved with "Save rule" (the list replaces the stored one).
/// Keyed by the server rule, so a confirmed save reloads the normalized
/// names and a failed one keeps the typed text.
class SettingsAgencyRuleEditor extends StatefulWidget {
  const SettingsAgencyRuleEditor({
    super.key,
    required this.rule,
    required this.onSave,
    required this.enabled,
    required this.isEs,
  });

  final AgencyRule rule;
  final ValueChanged<AgencyRule> onSave;
  final bool enabled;
  final bool isEs;

  @override
  State<SettingsAgencyRuleEditor> createState() =>
      _SettingsAgencyRuleEditorState();
}

class _SettingsAgencyRuleEditorState extends State<SettingsAgencyRuleEditor> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _names =
      TextEditingController(text: widget.rule.sourceNames.join('\n'));

  PmsStrings get _s => PmsStrings(widget.isEs);

  @override
  void dispose() {
    _names.dispose();
    super.dispose();
  }

  String? _validate(String? raw) =>
      VpoRule.lines(raw ?? '').length > VpoRule.maxEntries
          ? _s.tooMany(VpoRule.maxEntries)
          : null;

  void _submit() {
    if (!(_form.currentState?.validate() ?? false)) return;
    widget.onSave(AgencyRule(sourceNames: VpoRule.lines(_names.text)));
  }

  @override
  Widget build(BuildContext context) => Form(
        key: _form,
        child: Column(
          key: const Key('settings-pms-agency'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PanelHeading(_s.agencyRule, info: _s.agencyRuleInfo),
            AdminTextFormField(
              label: _s.agencySourceNames,
              controller: _names,
              maxLines: 3,
              hintText: _s.onePerLine,
              validator: _validate,
              fieldKey: const Key('settings-pms-agency-names'),
              isEs: widget.isEs,
            ),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton(
                key: const Key('settings-pms-agency-save'),
                onPressed: widget.enabled ? _submit : null,
                child: Text(_s.saveRule),
              ),
            ),
          ],
        ),
      );
}
