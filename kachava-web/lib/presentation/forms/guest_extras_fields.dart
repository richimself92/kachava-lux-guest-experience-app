import 'package:flutter/material.dart';

import '../../core/i18n/l10n.dart';
import '../../core/theme/kachava_colors.dart';
import '../../domain/forms.dart';
import '../../domain/guest_extras.dart';
import 'form_scaffold.dart';

/// "Celebrating something?": one choice (including "Nothing this time"),
/// then the date, who it is for and a note.
class CelebrationFields extends StatelessWidget {
  const CelebrationFields({
    super.key,
    required this.l10n,
    required this.draft,
    required this.today,
    required this.showIssues,
    required this.update,
  });

  final L10n l10n;
  final CelebrationDraft draft;
  final DateTime today;
  final bool showIssues;
  final void Function(VoidCallback change) update;

  @override
  Widget build(BuildContext context) {
    final type = draft.type;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.celebrationQuestion,
            style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        for (final t in CelebrationType.values)
          ChoiceCard(
            key: Key('celebration-${t.wire}'),
            selected: type == t,
            title: l10n.celebrationType(t),
            onTap: () => update(() => draft.type = t),
          ),
        if (showIssues && type == null)
          IssueText(l10n.issue(FormIssue.required)),
        if (type != null && type != CelebrationType.none) ...[
          const SizedBox(height: 8),
          LabeledField(
            label: l10n.dateLabel,
            child: DateField(
              fieldKey: const Key('celebration-date'),
              l10n: l10n,
              value: draft.date,
              first: today.subtract(const Duration(days: 365)),
              last: today.add(const Duration(days: 730)),
              onChanged: (d) => update(() => draft.date = d),
            ),
          ),
          LabeledField(
            label: l10n.celebrationFor,
            child: TextFormField(
              key: const Key('celebration-honoree'),
              initialValue: draft.honoree,
              onChanged: (v) => draft.honoree = v,
            ),
          ),
          LabeledField(
            label: l10n.notes,
            child: TextFormField(
              key: const Key('celebration-note'),
              initialValue: draft.note,
              maxLines: 2,
              maxLength: 300,
              onChanged: (v) => draft.note = v,
            ),
          ),
        ],
      ],
    );
  }
}

/// "Traveling with pets?": yes / no, then one card per pet (species, name,
/// weight in lb) and a note.
class PetsFields extends StatelessWidget {
  const PetsFields({
    super.key,
    required this.l10n,
    required this.draft,
    required this.showIssues,
    required this.update,
    this.policy,
  });

  /// Without a resort policy; the server still refuses more than it allows.
  static const int maxCards = 4;

  final L10n l10n;
  final PetsDraft draft;
  final PetPolicy? policy;
  final bool showIssues;
  final void Function(VoidCallback change) update;

  void _answer(bool yes) => update(() {
        draft.travelling = yes;
        if (yes && draft.pets.isEmpty) draft.pets.add(PetDraft());
      });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.petsQuestion, style: Theme.of(context).textTheme.titleMedium),
        if (policy != null)
          Text(l10n.petPolicy(policy!.maxPets, policy!.maxCombinedLbs),
              key: const Key('pets-policy'),
              style: const TextStyle(fontSize: 14, color: KachavaColors.muted)),
        const SizedBox(height: 8),
        SegmentedButton<bool>(
          key: const Key('pets-travelling'),
          emptySelectionAllowed: true,
          segments: [
            ButtonSegment(value: true, label: Text(l10n.yes)),
            ButtonSegment(value: false, label: Text(l10n.no)),
          ],
          selected: draft.travelling == null ? const {} : {draft.travelling!},
          onSelectionChanged: (s) {
            if (s.isNotEmpty) _answer(s.first);
          },
        ),
        if (showIssues && draft.travelling == null)
          IssueText(l10n.issue(FormIssue.required)),
        if (draft.travelling == true) ...[
          const SizedBox(height: 12),
          for (var i = 0; i < draft.pets.length; i++) _pet(context, i),
          if (showIssues && !draft.fits(policy))
            IssueText(l10n.petsOverLimit(policy!.maxCombinedLbs)),
          if (draft.pets.length < (policy?.maxPets ?? maxCards))
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: const Key('pets-add'),
                onPressed: () => update(() => draft.pets.add(PetDraft())),
                child: Text(l10n.addPet),
              ),
            ),
          LabeledField(
            label: l10n.notes,
            child: TextFormField(
              key: const Key('pets-note'),
              initialValue: draft.note,
              maxLines: 2,
              maxLength: 300,
              onChanged: (v) => draft.note = v,
            ),
          ),
        ],
      ],
    );
  }

  Widget _pet(BuildContext context, int i) {
    final pet = draft.pets[i];
    final missing = showIssues && !pet.isComplete;
    return Padding(
      key: ValueKey(pet),
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(
                child: Text(l10n.petNumber(i + 1),
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w500))),
            if (draft.pets.length > 1)
              TextButton(
                key: Key('pet-$i-remove'),
                onPressed: () => update(() => draft.pets.removeAt(i)),
                child: Text(l10n.remove),
              ),
          ]),
          if (PetSpecies.offered.length > 1)
            Wrap(spacing: 8, children: [
              for (final s in PetSpecies.offered)
                ChoiceChip(
                  key: Key('pet-$i-${s.wire}'),
                  label: Text(l10n.petSpecies(s)),
                  selected: pet.species == s,
                  onSelected: (_) => update(() => pet.species = s),
                ),
            ]),
          const SizedBox(height: 8),
          LabeledField(
            label: l10n.petName,
            issue: missing && pet.name.trim().isEmpty
                ? l10n.issue(FormIssue.required)
                : null,
            child: TextFormField(
              key: Key('pet-$i-name'),
              initialValue: pet.name,
              onChanged: (v) => update(() => pet.name = v),
            ),
          ),
          LabeledField(
            label: l10n.petWeight,
            issue: missing && !(pet.weightLbs != null && pet.weightLbs! > 0)
                ? l10n.issue(FormIssue.required)
                : null,
            child: TextFormField(
              key: Key('pet-$i-weight'),
              initialValue: pet.weightLbs?.toString() ?? '',
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              onChanged: (v) =>
                  update(() => pet.weightLbs = double.tryParse(v.trim())),
            ),
          ),
        ],
      ),
    );
  }
}
