import 'package:flutter/material.dart';

import '../../core/i18n/l10n.dart';
import '../../domain/forms.dart';
import '../../domain/service_questions.dart';
import 'form_scaffold.dart';

/// The visible service questions for one answer map (the booking's or one
/// guest's). A follow-up appears as soon as its condition holds.
class QuestionFields extends StatelessWidget {
  const QuestionFields({
    super.key,
    required this.l10n,
    required this.questions,
    required this.answers,
    required this.onChanged,
    this.context = const {},
    this.bedrooms,
    this.showIssues = false,
    this.keyPrefix = 'q',
  });

  final L10n l10n;
  final List<ServiceQuestion> questions;
  final Answers answers;

  /// Booking answers a per-guest condition may depend on.
  final Answers context;
  final int? bedrooms;
  final bool showIssues;
  final String keyPrefix;
  final ValueChanged<Answers> onChanged;

  void _set(String id, Object? value) => onChanged({...answers, id: value});

  @override
  Widget build(BuildContext context) {
    final missing = showIssues
        ? missingAnswers(questions, answers, context: this.context)
        : const <String>{};
    final visible = visibleQuestions(questions, {...this.context, ...answers});
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final q in visible)
          LabeledField(
            key: Key('$keyPrefix-${q.id}'),
            label: l10n.text(q.label),
            issue:
                missing.contains(q.id) ? l10n.issue(FormIssue.required) : null,
            child: q.help.isEmpty
                ? _input(q)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(l10n.text(q.help),
                            key: Key('$keyPrefix-${q.id}-help'),
                            style: const TextStyle(fontSize: 14)),
                      ),
                      _input(q),
                    ],
                  ),
          ),
      ],
    );
  }

  Widget _input(ServiceQuestion q) {
    final key = '$keyPrefix-${q.id}';
    final value = answers[q.id];
    switch (q.type) {
      case QuestionType.yesNo:
        return SegmentedButton<bool>(
          key: Key('$key-input'),
          emptySelectionAllowed: true,
          segments: [
            ButtonSegment(value: true, label: Text(l10n.yes)),
            ButtonSegment(value: false, label: Text(l10n.no)),
          ],
          selected: value is bool ? {value} : const {},
          onSelectionChanged: (s) => _set(q.id, s.isEmpty ? null : s.first),
        );
      case QuestionType.choice:
      case QuestionType.multiChoice:
        return _choices(q, key, value);
      case QuestionType.number:
      case QuestionType.text:
        return TextFormField(
          key: Key('$key-input'),
          initialValue: value == null ? '' : '$value',
          maxLength: q.type == QuestionType.text ? 300 : 6,
          keyboardType: q.type == QuestionType.number
              ? const TextInputType.numberWithOptions(decimal: true)
              : TextInputType.text,
          onChanged: (v) => _set(
              q.id,
              q.type == QuestionType.number
                  ? num.tryParse(v.trim())
                  : v.trim()),
        );
    }
  }

  Widget _choices(ServiceQuestion q, String key, Object? value) {
    final multiple = q.type == QuestionType.multiChoice;
    final chosen = multiple
        ? {...(value is List ? value.cast<String>() : const <String>[])}
        : {if (value is String) value};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final o in optionsFor(q, bedrooms))
          ChoiceCard(
            key: Key('$key-${o.id}'),
            multiple: multiple,
            selected: chosen.contains(o.id),
            title: l10n.text(o.label),
            subtitle: o.help.isEmpty ? null : l10n.text(o.help),
            onTap: () {
              if (!multiple) return _set(q.id, o.id);
              final next = {...chosen};
              next.contains(o.id) ? next.remove(o.id) : next.add(o.id);
              _set(q.id, next.toList());
            },
          ),
      ],
    );
  }
}
