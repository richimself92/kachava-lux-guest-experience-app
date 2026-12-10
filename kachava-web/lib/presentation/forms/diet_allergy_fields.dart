import 'package:flutter/material.dart';

import '../../core/i18n/diet_l10n.dart';
import '../../core/i18n/l10n.dart';
import '../../domain/dietary.dart';
import '../../domain/forms.dart';
import 'form_scaffold.dart';

/// 1.2 page 0: a diet dropdown and allergen chips, so the guest taps instead
/// of typing; "Other" opens one short text field for anything unusual.
class DietAllergyFields extends StatefulWidget {
  const DietAllergyFields({
    super.key,
    required this.l10n,
    required this.diet,
    required this.allergies,
    required this.showIssues,
    required this.onDiet,
    required this.onAllergies,
  });

  final L10n l10n;
  final DietAnswer diet;
  final AllergyAnswer allergies;
  final bool showIssues;
  /// Updates applied to the latest answer (safe with several fast taps).
  final void Function(DietAnswer Function(DietAnswer)) onDiet;
  final void Function(AllergyAnswer Function(AllergyAnswer)) onAllergies;

  @override
  State<DietAllergyFields> createState() => _DietAllergyFieldsState();
}

class _DietAllergyFieldsState extends State<DietAllergyFields> {
  late final TextEditingController _dietOther =
      TextEditingController(text: widget.diet.other);
  late final TextEditingController _allergyOther =
      TextEditingController(text: widget.allergies.other);
  late bool _otherAllergy = widget.allergies.other.isNotEmpty;

  @override
  void dispose() {
    _dietOther.dispose();
    _allergyOther.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [_dietField(), const SizedBox(height: 8), _allergyField()],
      );

  Widget _dietField() {
    final l10n = widget.l10n;
    final diet = widget.diet;
    final missing = widget.showIssues && !diet.isComplete;
    return LabeledField(
      label: l10n.diet,
      issue: missing ? l10n.issue(FormIssue.required) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<Diet>(
            key: const Key('diet-select'),
            initialValue: diet.diet,
            isExpanded: true,
            items: [
              for (final d in Diet.values)
                DropdownMenuItem(value: d, child: Text(l10n.dietLabel(d))),
            ],
            onChanged: (d) => widget.onDiet((a) => a.copyWith(diet: d)),
          ),
          if (diet.diet == Diet.other) ...[
            const SizedBox(height: 8),
            TextField(
              key: const Key('diet-other'),
              controller: _dietOther,
              decoration: InputDecoration(hintText: l10n.dietOtherHint),
              onChanged: (t) => widget.onDiet((a) => a.copyWith(other: t)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _allergyField() {
    final l10n = widget.l10n;
    final answer = widget.allergies;
    return LabeledField(
      label: l10n.allergies,
      info: l10n.allergiesInfo,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final a in Allergen.values)
              FilterChip(
                key: Key('allergy-${a.name.toLowerCase()}'),
                label: Text(l10n.allergenLabel(a)),
                selected: answer.allergens.contains(a),
                onSelected: (_) => widget.onAllergies((x) => x.toggle(a)),
              ),
            FilterChip(
              key: const Key('allergy-other'),
              label: Text(l10n.otherAllergy),
              selected: _otherAllergy,
              onSelected: _toggleOther,
            ),
          ]),
          if (_otherAllergy) ...[
            const SizedBox(height: 8),
            TextField(
              key: const Key('allergies-other'),
              controller: _allergyOther,
              decoration: InputDecoration(hintText: l10n.allergyOtherHint),
              onChanged: (t) => widget.onAllergies((x) => x.withOther(t)),
            ),
          ],
        ],
      ),
    );
  }

  /// Turning Other off also drops its text from the answer.
  void _toggleOther(bool on) {
    setState(() => _otherAllergy = on);
    if (!on) {
      _allergyOther.clear();
      widget.onAllergies((x) => x.withOther(''));
    }
  }
}
