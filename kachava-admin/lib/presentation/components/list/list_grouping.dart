import 'package:flutter/material.dart';

import '../../../core/theme/kachava_tokens.dart';
import '../admin_data_table.dart' show TruncatedText;

/// Rows of a page shown under header lines, e.g. one reservation's
/// requests. Groups follow the page order of their first row; rows keep
/// their order inside the group.
class ListGrouping<T> {
  const ListGrouping({required this.keyOf, required this.label, this.onOpen});

  final String Function(T item) keyOf;

  /// The header text of a group, from its rows.
  final String Function(List<T> rows) label;

  /// Tapping a header (e.g. the reservation's profile); `null`: not a link.
  final ValueChanged<List<T>>? onOpen;
}

/// One line of a grouped list: a header or a row.
sealed class ListEntry<T> {
  const ListEntry();
}

final class ListGroupHeader<T> extends ListEntry<T> {
  const ListGroupHeader(this.groupKey, this.label, {this.onTap});
  final String groupKey;
  final String label;
  final VoidCallback? onTap;
}

final class ListRowEntry<T> extends ListEntry<T> {
  const ListRowEntry(this.item);
  final T item;
}

/// [rows] as lines: plain rows without [grouping], else each group's header
/// followed by its rows.
List<ListEntry<T>> listEntries<T>(List<T> rows, ListGrouping<T>? grouping) {
  if (grouping == null) return [for (final r in rows) ListRowEntry<T>(r)];
  final groups = <String, List<T>>{};
  for (final r in rows) {
    groups.putIfAbsent(grouping.keyOf(r), () => []).add(r);
  }
  return [
    for (final MapEntry(:key, :value) in groups.entries) ...[
      ListGroupHeader<T>(key, grouping.label(value),
          onTap: grouping.onOpen == null
              ? null
              : () => grouping.onOpen!(List.unmodifiable(value))),
      for (final r in value) ListRowEntry<T>(r),
    ],
  ];
}

/// The header line of a group (`group-<entity>-<key>`): a quiet label on
/// the wash, ruled below.
class ListGroupHeaderLine extends StatelessWidget {
  const ListGroupHeaderLine({
    super.key,
    required this.entity,
    required this.groupKey,
    required this.label,
    this.height,
    this.onTap,
  });

  final String entity;
  final String groupKey;
  final String label;
  final double? height;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        header: true,
        child: InkWell(
          key: Key('group-$entity-$groupKey'),
          onTap: onTap,
          child: _line(context),
        ),
      );

  Widget _line(BuildContext context) => Container(
        height: height,
        padding: const EdgeInsets.symmetric(
            horizontal: KachavaTokens.space4, vertical: KachavaTokens.space2),
        alignment: Alignment.centerLeft,
        decoration: const BoxDecoration(
          color: KachavaTokens.wash,
          border: Border(bottom: BorderSide(color: KachavaTokens.line)),
        ),
        child: Row(children: [
          Expanded(
            child: TruncatedText(label,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(fontWeight: FontWeight.w500)),
          ),
          if (onTap != null)
            const Icon(Icons.chevron_right,
                size: 18, color: KachavaTokens.muted),
        ]),
      );
}
