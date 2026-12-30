import 'package:flutter/material.dart';

import '../../core/portal_strings.dart';
import '../../core/theme/kachava_tokens.dart';
import '../../domain/json_draft.dart';
import '../services/draft_text_fields.dart';

/// Guest information beyond the directory (Edgar, item 6): frequent
/// questions and emergency numbers. Each list adds and removes its own
/// rows; the Guest portal tab saves them with the rest of the block.
class SettingsPortalGuestInfo extends StatefulWidget {
  const SettingsPortalGuestInfo({
    super.key,
    required this.faq,
    required this.emergencyContacts,
    required this.isEs,
  });

  /// `{question, answer}` drafts, edited in place.
  final List<JsonDraft> faq;

  /// `{label, phone}` drafts, edited in place.
  final List<JsonDraft> emergencyContacts;
  final bool isEs;

  @override
  State<SettingsPortalGuestInfo> createState() =>
      _SettingsPortalGuestInfoState();
}

class _SettingsPortalGuestInfoState extends State<SettingsPortalGuestInfo> {
  PortalStrings get _s => PortalStrings(widget.isEs);

  static Map<String, dynamic> get _blankText => {'en': '', 'es': ''};

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _list(
            rows: widget.faq,
            keyPrefix: 'portal-faq',
            rowTitle: _s.questionNumber,
            addLabel: _s.addFaq,
            blank: () => {'question': _blankText, 'answer': _blankText},
            fields: (draft) => [
              DraftLocalizedField(
                  draft: draft,
                  path: 'question',
                  label: _s.question,
                  isEs: widget.isEs),
              DraftLocalizedField(
                  draft: draft,
                  path: 'answer',
                  label: _s.answer,
                  maxLines: 3,
                  isEs: widget.isEs),
            ],
          ),
          const SizedBox(height: KachavaTokens.space4),
          Text(_s.emergencyNumbers,
              style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: KachavaTokens.space2),
          _list(
            rows: widget.emergencyContacts,
            keyPrefix: 'portal-emergency',
            rowTitle: _s.numberLabel,
            addLabel: _s.addNumber,
            blank: () => {'label': _blankText, 'phone': ''},
            fields: (draft) => [
              DraftLocalizedField(
                  draft: draft,
                  path: 'label',
                  label: _s.contactName,
                  isEs: widget.isEs),
              DraftTextField(draft: draft, path: 'phone', label: _s.phone),
            ],
          ),
        ],
      );

  Widget _list({
    required List<JsonDraft> rows,
    required String keyPrefix,
    required String Function(int n) rowTitle,
    required String addLabel,
    required Map<String, dynamic> Function() blank,
    required List<Widget> Function(JsonDraft draft) fields,
  }) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, draft) in rows.indexed)
            KeyedSubtree(
              key: ObjectKey(draft),
              child: _card('$keyPrefix-$i', rowTitle(i + 1),
                  () => setState(() => rows.removeAt(i)), fields(draft)),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              key: Key('$keyPrefix-add'),
              onPressed: () => setState(() => rows.add(JsonDraft(blank()))),
              icon: const Icon(Icons.add, size: 18),
              label: Text(addLabel),
            ),
          ),
        ],
      );

  Widget _card(
          String key, String title, VoidCallback onRemove, List<Widget> body) =>
      Container(
        key: Key(key),
        margin: const EdgeInsets.only(bottom: KachavaTokens.space3),
        padding: const EdgeInsets.all(KachavaTokens.space3),
        decoration: BoxDecoration(
          border: Border.all(color: KachavaTokens.line),
          borderRadius: BorderRadius.circular(KachavaTokens.radius * 2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Expanded(
                child: Text(title,
                    style: const TextStyle(fontWeight: FontWeight.w500)),
              ),
              TextButton(
                key: Key('$key-remove'),
                onPressed: onRemove,
                child: Text(_s.remove),
              ),
            ]),
            ...body,
          ],
        ),
      );
}
