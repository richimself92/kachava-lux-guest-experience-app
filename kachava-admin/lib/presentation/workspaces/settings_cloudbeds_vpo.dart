import 'package:flutter/material.dart';

import '../../core/pms_strings.dart';
import '../../domain/pms.dart';
import '../components/components.dart';
import '../operations/ops_fields.dart';

/// Settings › Cloudbeds › VPO rule: Cloudbeds rate plan names and promo
/// codes, one per line, saved together with "Save rule" (both lists replace
/// the stored ones). Keyed by the server rule, so a confirmed save reloads
/// the normalized values and a failed one keeps the typed text.
class SettingsVpoRuleEditor extends StatefulWidget {
  const SettingsVpoRuleEditor({
    super.key,
    required this.rule,
    required this.onSave,
    required this.enabled,
    required this.isEs,
  });

  final VpoRule rule;
  final ValueChanged<VpoRule> onSave;
  final bool enabled;
  final bool isEs;

  @override
  State<SettingsVpoRuleEditor> createState() => _SettingsVpoRuleEditorState();
}

class _SettingsVpoRuleEditorState extends State<SettingsVpoRuleEditor> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _plans =
      TextEditingController(text: widget.rule.ratePlanNames.join('\n'));
  late final TextEditingController _codes =
      TextEditingController(text: widget.rule.promoCodes.join('\n'));

  PmsStrings get _s => PmsStrings(widget.isEs);

  @override
  void dispose() {
    _plans.dispose();
    _codes.dispose();
    super.dispose();
  }

  String? _validate(String? raw) =>
      VpoRule.lines(raw ?? '').length > VpoRule.maxEntries
          ? _s.tooMany(VpoRule.maxEntries)
          : null;

  void _submit() {
    if (!(_form.currentState?.validate() ?? false)) return;
    widget.onSave(VpoRule(
      ratePlanNames: VpoRule.lines(_plans.text),
      promoCodes: VpoRule.lines(_codes.text),
    ));
  }

  @override
  Widget build(BuildContext context) => Form(
        key: _form,
        child: Column(
          key: const Key('settings-pms-vpo'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PanelHeading(_s.vpoRule, info: _s.vpoRuleInfo),
            _lines(_s.vpoRatePlans, _plans, 'settings-pms-vpo-plans'),
            _lines(_s.vpoPromoCodes, _codes, 'settings-pms-vpo-codes'),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton(
                key: const Key('settings-pms-vpo-save'),
                onPressed: widget.enabled ? _submit : null,
                child: Text(_s.saveRule),
              ),
            ),
          ],
        ),
      );

  Widget _lines(String label, TextEditingController c, String key) =>
      AdminTextFormField(
        label: label,
        controller: c,
        maxLines: 3,
        hintText: _s.onePerLine,
        validator: _validate,
        fieldKey: Key(key),
        isEs: widget.isEs,
      );
}
