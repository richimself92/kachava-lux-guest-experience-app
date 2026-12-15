import 'package:flutter/material.dart';

import '../../core/i18n/l10n.dart';
import '../../core/theme/kachava_colors.dart';
import '../../core/theme/kachava_theme.dart';
import '../../domain/catalog.dart';
import '../common/widgets.dart';
import 'form_scaffold.dart';

/// Dining menu: one dish per guest. Every dish shows its photo (a
/// medium square, like the aromatherapy menu), its full description and a
/// counter; the counters together stop at [maxDishes] (the guests).
class DishPicker extends StatelessWidget {
  const DishPicker({
    super.key,
    required this.l10n,
    required this.items,
    required this.chosen,
    required this.maxDishes,
    required this.showIssue,
    required this.onChanged,
  });

  final L10n l10n;
  final List<CatalogItem> items;

  /// Item id → how many; [onChanged] reports the new count of one dish.
  final Map<String, int> chosen;
  final int maxDishes;
  final bool showIssue;
  final void Function(String itemId, int count) onChanged;

  int get _total => chosen.values.fold(0, (sum, n) => sum + n);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.dishesChosen(_total, maxDishes),
            key: const Key('dish-count'),
            style: Theme.of(context).textTheme.titleMedium),
        if (showIssue && _total == 0) IssueText(l10n.chooseDish),
        const SizedBox(height: 8),
        for (final item in items) _dish(item),
      ],
    );
  }

  Widget _dish(CatalogItem item) {
    final count = chosen[item.id] ?? 0;
    final name = l10n.text(item.name);
    final description = l10n.text(item.description);
    return Padding(
      key: Key('dish-${item.id}'),
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: KachavaColors.surface,
          borderRadius: KachavaTheme.borderRadius,
          border: Border.all(
              color: count > 0 ? KachavaColors.ink : KachavaColors.line,
              width: count > 0 ? 1.5 : 1),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 112,
            child: ServicePhoto(
                image: item.image, l10n: l10n, radius: 8, aspectRatio: 1),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w500)),
                if (description.isNotEmpty)
                  Text(description,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 14, color: KachavaColors.muted)),
                Align(
                  alignment: Alignment.centerLeft,
                  child: QuantityStepper(
                    label: name,
                    value: count,
                    max: count + (maxDishes - _total),
                    onChanged: (v) => onChanged(item.id, v),
                  ),
                ),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}
