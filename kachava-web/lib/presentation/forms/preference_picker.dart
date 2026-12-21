import 'package:flutter/material.dart';

import '../../core/i18n/l10n.dart';
import '../../core/theme/kachava_colors.dart';
import '../../domain/catalog.dart';
import '../../domain/forms.dart';
import '../../domain/service_questions.dart';
import 'form_scaffold.dart';
import 'preference_forms.dart';
import 'question_fields.dart';

/// A PREFERENCE service's choice cards and questions. A single-choice
/// service asks its one-answer questions (e.g. the bedroom of a pillow)
/// inside the chosen card; every other question follows the cards.
class PreferencePicker extends StatelessWidget {
  const PreferencePicker({
    super.key,
    required this.l10n,
    required this.service,
    required this.selected,
    required this.onChanged,
    required this.answers,
    required this.onAnswers,
    this.bedrooms,
    this.showIssues = false,
  });

  final L10n l10n;
  final CatalogService service;
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;
  final Answers answers;
  final ValueChanged<Answers> onAnswers;
  final int? bedrooms;
  final bool showIssues;

  /// Top-level (multi-)choice questions of a single-choice service.
  List<ServiceQuestion> get _inline => service.multipleChoice
      ? const []
      : [
          for (final q in bookingQuestions(service.questions))
            if ((q.type == QuestionType.choice ||
                    q.type == QuestionType.multiChoice) &&
                q.showIfId == null)
              q
        ];

  @override
  Widget build(BuildContext context) {
    final inline = _inline;
    final rest = [
      for (final q in bookingQuestions(service.questions))
        if (!inline.contains(q)) q
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PreferenceChoices(
          l10n: l10n,
          service: service,
          selected: selected,
          onChanged: onChanged,
          footerOf: inline.isEmpty
              ? null
              : (item) => selected.contains(item.id)
                  ? _InlineQuestions(this, item.id, inline)
                  : null,
        ),
        if (rest.isNotEmpty) ...[
          const SizedBox(height: 16),
          QuestionFields(
            key: ValueKey('pref-questions-${service.id}'),
            l10n: l10n,
            questions: rest,
            answers: answers,
            bedrooms: bedrooms,
            showIssues: showIssues,
            onChanged: onAnswers,
          ),
        ],
      ],
    );
  }
}

/// "Select the bedroom" over one chip per option the villa has.
class _InlineQuestions extends StatelessWidget {
  const _InlineQuestions(this.picker, this.itemId, this.questions);

  final PreferencePicker picker;
  final String itemId;
  final List<ServiceQuestion> questions;

  @override
  Widget build(BuildContext context) {
    final l10n = picker.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final q in questions) ...[
          const SizedBox(height: 8),
          Text(l10n.text(q.label),
              style: const TextStyle(fontSize: 14, color: KachavaColors.muted)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final o in optionsFor(q, picker.bedrooms)) _chip(q, o),
          ]),
          if (picker.showIssues &&
              missingAnswers([q], picker.answers).isNotEmpty)
            IssueText(l10n.issue(FormIssue.required)),
        ],
      ],
    );
  }

  Widget _chip(ServiceQuestion q, QuestionOption o) {
    final value = picker.answers[q.id];
    final multiple = q.type == QuestionType.multiChoice;
    final chosen = multiple
        ? {...(value is List ? value.cast<String>() : const <String>[])}
        : {if (value is String) value};
    return ChoiceChip(
      key: Key('choice-$itemId-${q.id}-${o.id}'),
      label: Text(picker.l10n.text(o.label)),
      selected: chosen.contains(o.id),
      showCheckmark: false,
      onSelected: (_) {
        if (!multiple) return picker.onAnswers({...picker.answers, q.id: o.id});
        chosen.contains(o.id) ? chosen.remove(o.id) : chosen.add(o.id);
        picker.onAnswers({...picker.answers, q.id: chosen.toList()});
      },
    );
  }
}
