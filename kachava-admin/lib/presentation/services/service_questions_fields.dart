import 'package:flutter/material.dart';

import '../../core/service_catalog_strings.dart';
import '../../core/theme/kachava_tokens.dart';
import '../../domain/json_draft.dart';
import '../../domain/service_questions.dart';
import 'draft_choice_fields.dart';
import 'draft_text_fields.dart';

/// A draft of one list entry that reports every write, so the parent list
/// in the service draft stays current.
class _EntryDraft extends JsonDraft {
  _EntryDraft(super.initial, this.onWrite);
  final VoidCallback onWrite;

  @override
  void set(String path, Object? value) {
    super.set(path, value);
    onWrite();
  }
}

/// "Booking questions": the service's extra questions (golf club rental,
/// pillow bedroom...). Writes `questions` on every change.
class ServiceQuestionsFields extends StatefulWidget {
  const ServiceQuestionsFields(
      {super.key, required this.draft, required this.isEs});

  final JsonDraft draft;
  final bool isEs;

  @override
  State<ServiceQuestionsFields> createState() => _ServiceQuestionsFieldsState();
}

class _ServiceQuestionsFieldsState extends State<ServiceQuestionsFields> {
  late final List<_EntryDraft> _questions = [
    for (final raw in (widget.draft.get('questions') as List? ?? const []))
      if (raw is Map<String, dynamic>) _entry(raw)
  ];
  int _keySeed = 0;
  late final List<int> _keys = [for (final _ in _questions) _keySeed++];

  ServiceCatalogStrings get _s => ServiceCatalogStrings(widget.isEs);

  _EntryDraft _entry(Map<String, dynamic> raw) =>
      _EntryDraft({...ServiceQuestionRules.blank(), ...raw}, _write);

  void _write() =>
      widget.draft.set('questions', [for (final q in _questions) q.json]);

  void _add() => setState(() {
        _questions.add(_entry(ServiceQuestionRules.blank()));
        _keys.add(_keySeed++);
        _write();
      });

  void _remove(int i) => setState(() {
        _questions.removeAt(i);
        _keys.removeAt(i);
        _write();
      });

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < _questions.length; i++)
            _QuestionCard(
              key: ValueKey('svc-question-${_keys[i]}'),
              index: i,
              draft: _questions[i],
              earlier: [
                for (final q in _questions.take(i))
                  if ('${q.get('id') ?? ''}'.isNotEmpty) '${q.get('id')}'
              ],
              isEs: widget.isEs,
              onRemove: () => _remove(i),
              onChanged: () => setState(() {}),
            ),
          if (_questions.length < ServiceQuestionRules.maxQuestions)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('svc-question-add'),
                onPressed: _add,
                icon: const Icon(Icons.add),
                label: Text(_s.addQuestion),
              ),
            ),
        ],
      );
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    super.key,
    required this.index,
    required this.draft,
    required this.earlier,
    required this.isEs,
    required this.onRemove,
    required this.onChanged,
  });

  final int index;
  final _EntryDraft draft;

  /// Codes of the questions above (a follow-up may depend on them).
  final List<String> earlier;
  final bool isEs;
  final VoidCallback onRemove;
  final VoidCallback onChanged;

  ServiceCatalogStrings get _s => ServiceCatalogStrings(isEs);

  @override
  Widget build(BuildContext context) {
    final type = QuestionType.parse(draft.get('type'));
    return Container(
      margin: const EdgeInsets.only(bottom: KachavaTokens.space3),
      padding: const EdgeInsets.all(KachavaTokens.space3),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).dividerColor),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(
                child: Text(_s.questionNumber(index + 1),
                    style: Theme.of(context).textTheme.titleSmall)),
            IconButton(
              key: Key('svc-question-$index-remove'),
              tooltip: _s.removeQuestion,
              onPressed: onRemove,
              icon: const Icon(Icons.delete_outline),
            ),
          ]),
          DraftLocalizedField(
              draft: draft,
              path: 'label',
              label: _s.questionLabel,
              isEs: isEs,
              requireOne: true),
          DraftTextField(
            draft: draft,
            path: 'id',
            label: _s.questionId,
            tip: _s.questionIdTip,
            validator: (v) => ServiceQuestionRules.id.hasMatch((v ?? '').trim())
                ? null
                : _s.questionIdFormat,
          ),
          DraftDropdown(
            draft: draft,
            path: 'type',
            label: _s.answerType,
            options: [
              for (final t in QuestionType.values)
                (t.wire, _s.answerTypeLabel(t))
            ],
            onChanged: (_) => WidgetsBinding.instance
                .addPostFrameCallback((_) => onChanged()),
          ),
          if (type.hasOptions)
            _OptionsFields(draft: draft, isEs: isEs, onChanged: onChanged),
          DraftSwitch(draft: draft, path: 'perGuest', label: _s.askEachGuest),
          DraftSwitch(draft: draft, path: 'required', label: _s.answerRequired),
          DraftDropdown(
            draft: draft,
            path: 'showIf.questionId',
            label: _s.onlyIf,
            noneLabel: _s.always,
            options: [for (final id in earlier) (id, id)],
          ),
          DraftTextField(
              draft: draft,
              path: 'showIf.equals',
              label: _s.answerEquals,
              tip: _s.answerEqualsTip),
        ],
      ),
    );
  }
}

/// The options of a choice question: code, EN/ES label, min. bedrooms.
class _OptionsFields extends StatefulWidget {
  const _OptionsFields(
      {required this.draft, required this.isEs, required this.onChanged});

  final JsonDraft draft;
  final bool isEs;
  final VoidCallback onChanged;

  @override
  State<_OptionsFields> createState() => _OptionsFieldsState();
}

class _OptionsFieldsState extends State<_OptionsFields> {
  late final List<_EntryDraft> _options = [
    for (final raw in (widget.draft.get('options') as List? ?? const []))
      if (raw is Map<String, dynamic>) _EntryDraft(raw, _write)
  ];

  ServiceCatalogStrings get _s => ServiceCatalogStrings(widget.isEs);

  void _write() =>
      widget.draft.set('options', [for (final o in _options) o.json]);

  void _add() => setState(() {
        _options.add(_EntryDraft({
          'id': '',
          'label': {'en': '', 'es': ''},
          'minVillaBedrooms': null,
        }, _write));
        _write();
      });

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(_s.options, style: Theme.of(context).textTheme.labelLarge),
          for (var i = 0; i < _options.length; i++)
            Row(
              key: ValueKey(_options[i]),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 120,
                  child: DraftTextField(
                      draft: _options[i], path: 'id', label: _s.questionId),
                ),
                const SizedBox(width: KachavaTokens.space2),
                Expanded(
                  child: DraftLocalizedField(
                      draft: _options[i],
                      path: 'label',
                      label: _s.name,
                      isEs: widget.isEs),
                ),
                const SizedBox(width: KachavaTokens.space2),
                SizedBox(
                  width: 110,
                  child: DraftIntField(
                      draft: _options[i],
                      path: 'minVillaBedrooms',
                      label: _s.minBedrooms,
                      tip: _s.minBedroomsTip,
                      isEs: widget.isEs,
                      min: 1,
                      max: 10),
                ),
                IconButton(
                  tooltip: _s.removeQuestion,
                  onPressed: () => setState(() {
                    _options.removeAt(i);
                    _write();
                  }),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const Key('svc-option-add'),
              onPressed: _add,
              icon: const Icon(Icons.add),
              label: Text(_s.addOption),
            ),
          ),
        ],
      );
}
