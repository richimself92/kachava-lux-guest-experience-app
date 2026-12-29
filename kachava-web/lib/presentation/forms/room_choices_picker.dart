import 'package:flutter/material.dart';

import '../../core/i18n/l10n.dart';
import '../../core/theme/kachava_colors.dart';
import '../../core/theme/kachava_theme.dart';
import '../../domain/catalog.dart';
import '../../domain/room_choices.dart';
import '../../domain/service_questions.dart';
import '../common/widgets.dart';
import 'form_scaffold.dart';

/// One block per answer the villa has (e.g. each bedroom) with every item
/// to tick, so each bedroom keeps its own choice: the form reads as
/// bedroom → items.
class RoomChoicesPicker extends StatelessWidget {
  const RoomChoicesPicker({
    super.key,
    required this.l10n,
    required this.service,
    required this.question,
    required this.rooms,
    required this.onChanged,
    this.bedrooms,
  });

  final L10n l10n;
  final CatalogService service;
  final ServiceQuestion question;
  final RoomChoices rooms;
  final ValueChanged<RoomChoices> onChanged;
  final int? bedrooms;

  void _toggle(String room, String item) {
    final next = {
      for (final e in rooms.entries) e.key: {...e.value}
    };
    final chosen = next.putIfAbsent(room, () => {});
    chosen.contains(item) ? chosen.remove(item) : chosen.add(item);
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    if (service.items.isEmpty) return OneLineState(message: l10n.noItems);
    final help = l10n.text(question.help);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (help.isNotEmpty)
          Text(help,
              style: const TextStyle(fontSize: 14, color: KachavaColors.muted)),
        for (final room in optionsFor(question, bedrooms)) ...[
          const SizedBox(height: 16),
          Text(l10n.text(room.label), style: KachavaTheme.display(17)),
          const SizedBox(height: 8),
          for (final item in service.items) _card(room.id, item),
        ],
      ],
    );
  }

  Widget _card(String room, CatalogItem item) => ChoiceCard(
        key: Key('room-$room-${item.id}'),
        multiple: true,
        selected: rooms[room]?.contains(item.id) ?? false,
        title: l10n.text(item.name),
        subtitle: l10n.text(item.description),
        subtitleLines: 2,
        leading: item.image == null
            ? null
            : ServicePhoto.product(image: item.image, l10n: l10n),
        onTap: () => _toggle(room, item.id),
      );
}
