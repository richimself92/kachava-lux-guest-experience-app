import 'package:flutter/material.dart';

import '../../core/portal_strings.dart';
import '../../core/theme/kachava_tokens.dart';
import '../../domain/json_draft.dart';
import '../services/draft_text_fields.dart';
import 'settings_portal_validators.dart';

/// A catalog service a featured slide can open.
typedef ServiceOption = ({String id, String name});

/// Featured slides of the guest Home carousel: one framed card per slide
/// (title, subtitle, image, the catalog service or external link it opens).
class SettingsPortalSlides extends StatelessWidget {
  const SettingsPortalSlides({
    super.key,
    required this.slides,
    required this.services,
    required this.onAdd,
    required this.onRemove,
    required this.isEs,
    this.keyPrefix = 'portal-slide',
    this.showExternalLink = true,
  });

  final List<JsonDraft> slides;
  final List<ServiceOption> services;
  final VoidCallback onAdd;
  final ValueChanged<int> onRemove;
  final bool isEs;

  /// Keys of this list's cards and buttons (two lists share the Guest portal).
  final String keyPrefix;

  /// Home slides may open a page; the welcome slides only open services.
  final bool showExternalLink;

  PortalStrings get _s => PortalStrings(isEs);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (slides.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: KachavaTokens.space2),
            child: Text(_s.noSlides,
                style: const TextStyle(color: KachavaTokens.muted)),
          ),
        for (final (i, draft) in slides.indexed)
          KeyedSubtree(key: ObjectKey(draft), child: _card(i, draft)),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            key: Key('$keyPrefix-add'),
            onPressed: onAdd,
            icon: const Icon(Icons.add, size: 18),
            label: Text(_s.addSlide),
          ),
        ),
      ],
    );
  }

  Widget _card(int i, JsonDraft draft) {
    final v = PortalValidators(isEs);
    return Container(
      key: Key('$keyPrefix-$i'),
      margin: const EdgeInsets.only(bottom: KachavaTokens.space3),
      padding: const EdgeInsets.all(KachavaTokens.space3),
      decoration: BoxDecoration(
        border: Border.all(color: KachavaTokens.line),
        borderRadius: BorderRadius.circular(KachavaTokens.radius * 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _cardHeader(i),
          DraftLocalizedField(
              draft: draft, path: 'title', label: _s.title, isEs: isEs),
          DraftLocalizedField(
              draft: draft, path: 'subtitle', label: _s.subtitle, isEs: isEs),
          DraftTextField(
              draft: draft,
              path: 'imageUrlOrPath',
              label: _s.image,
              tip: _s.imageInfo,
              validator: v.requiredImage),
          _target(i, draft),
          if (showExternalLink)
            DraftTextField(
                draft: draft,
                path: 'externalUrl',
                label: _s.externalLink,
                nullIfBlank: true,
                validator: v.link),
        ],
      ),
    );
  }

  Widget _cardHeader(int i) => Row(children: [
        Expanded(
          child: Text(_s.slide(i + 1),
              style: const TextStyle(fontWeight: FontWeight.w500)),
        ),
        TextButton(
          key: Key('$keyPrefix-remove-$i'),
          onPressed: () => onRemove(i),
          child: Text(_s.remove),
        ),
      ]);

  /// Catalog services, plus a stored id the catalog no longer lists.
  Widget _target(int i, JsonDraft draft) {
    final current = draft.get('targetServiceId') as String?;
    final options = [
      ...services,
      if (current != null && services.every((o) => o.id != current))
        (id: current, name: current),
    ];
    return DraftLabelled(
      label: _s.opensService,
      child: DropdownButtonFormField<String?>(
        key: Key('$keyPrefix-target-$i'),
        initialValue: current,
        isDense: true,
        items: [
          DropdownMenuItem<String?>(value: null, child: Text(_s.noService)),
          for (final o in options)
            DropdownMenuItem<String?>(value: o.id, child: Text(o.name)),
        ],
        onChanged: (id) => draft.set('targetServiceId', id),
      ),
    );
  }
}
