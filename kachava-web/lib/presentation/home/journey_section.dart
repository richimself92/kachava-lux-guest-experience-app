import 'package:flutter/material.dart';

import '../../core/i18n/l10n.dart';
import '../../core/theme/kachava_colors.dart';
import '../../core/theme/kachava_theme.dart';
import '../../domain/journey.dart';
import '../common/labels.dart';
import '../common/widgets.dart';

/// Guided stay journey: "1 Before arrival · 2 During stay · 3 Departure" as
/// an accordion under champagne hairlines, Libre Baskerville step headers and
/// brown progress. The open step follows the resort calendar.
class JourneySection extends StatefulWidget {
  const JourneySection({
    super.key,
    required this.journey,
    required this.l10n,
    required this.onOpenTask,
  });

  final Journey journey;
  final L10n l10n;
  final ValueChanged<JourneyTask> onOpenTask;

  @override
  State<JourneySection> createState() => _JourneySectionState();
}

class _JourneySectionState extends State<JourneySection> {
  int? _expanded;
  int? _lastOpenStep;
  final Set<int> _showAll = {};

  @override
  Widget build(BuildContext context) {
    final journey = widget.journey;
    final l10n = widget.l10n;
    if (_lastOpenStep != journey.openStep) {
      _lastOpenStep = journey.openStep;
      _expanded = journey.openStep;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (journey.allSet)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(l10n.allSet,
                key: const Key('journey-all-set'),
                style: Theme.of(context).textTheme.titleLarge),
          ),
        for (final step in journey.steps) _stepCard(l10n, step),
        const Divider(height: 1, color: KachavaColors.lineStrong),
      ],
    );
  }

  /// One phase as a quiet section under a 1px rule (no card box).
  Widget _stepCard(L10n l10n, JourneyStep step) {
    final expanded = _expanded == step.number;
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: KachavaColors.lineStrong)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: expanded,
            label: l10n.stepSemantics(
                step.number, step.done, step.total, expanded),
            excludeSemantics: true,
            child: InkWell(
              key: Key('step-${step.number}'),
              onTap: () =>
                  setState(() => _expanded = expanded ? null : step.number),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: _stepHeader(l10n, step, expanded),
              ),
            ),
          ),
          if (expanded) ..._stepRows(l10n, step),
        ],
      ),
    );
  }

  List<Widget> _stepRows(L10n l10n, JourneyStep step) {
    final showAll = _showAll.contains(step.number);
    final rows = showAll || step.tasks.length <= journeyMaxRows
        ? step.tasks
        : step.tasks.take(journeyMaxRows).toList();
    return [
      for (final task in rows) _taskRow(l10n, task, step.locked),
      if (step.tasks.length > journeyMaxRows)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            key: Key('see-all-${step.number}'),
            onPressed: () => setState(() => showAll
                ? _showAll.remove(step.number)
                : _showAll.add(step.number)),
            child:
                Text(showAll ? l10n.showLess : l10n.seeAll(step.tasks.length)),
          ),
        ),
      const SizedBox(height: 8),
    ];
  }

  Widget _stepHeader(L10n l10n, JourneyStep step, bool expanded) {
    return Row(
      children: [
        Icon(expanded ? Icons.expand_more : Icons.chevron_right,
            color: KachavaColors.primary),
        const SizedBox(width: 6),
        Expanded(
          child: Text('${step.number} ${l10n.stepTitle(step.number)}',
              style: KachavaTheme.display(18)),
        ),
        if (step.locked)
          Text(l10n.opens(step.opensOn),
              style: const TextStyle(fontSize: 14, color: KachavaColors.muted))
        else if (step.total > 0) ...[
          SizedBox(
            width: 48,
            child: LinearProgressIndicator(
              value: step.done / step.total,
              minHeight: 3,
              borderRadius: BorderRadius.zero,
              color: KachavaColors.brand,
              backgroundColor: KachavaColors.line,
            ),
          ),
          const SizedBox(width: 8),
          Text(l10n.progress(step.done, step.total),
              key: Key('progress-${step.number}'),
              style: const TextStyle(
                  fontSize: 14,
                  color: KachavaColors.muted,
                  fontFeatures: KachavaTheme.tabular)),
        ],
      ],
    );
  }

  Widget _taskRow(L10n l10n, JourneyTask task, bool locked) {
    final title = taskTitle(l10n, task);
    final trailing = switch (task.state) {
      TaskState.done => taskSummary(l10n, task),
      TaskState.draft => l10n.draft,
      TaskState.skipped => l10n.skipped,
      TaskState.pending => task.section != null && task.services.length > 1
          ? '${task.services.length}'
          : '',
    };
    final stateWord = switch (task.state) {
      TaskState.done => l10n.done,
      TaskState.draft => l10n.draft,
      TaskState.skipped => l10n.skipped,
      TaskState.pending => l10n.pending,
    };
    return Semantics(
      button: true,
      enabled: !locked,
      label:
          '$title, $stateWord${trailing.isNotEmpty && trailing != stateWord ? ', $trailing' : ''}',
      excludeSemantics: true,
      child: InkWell(
        key: Key('task-${task.number}'),
        onTap: locked ? null : () => widget.onOpenTask(task),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 6, 0, 6),
            child: Row(
              children: [
                _TaskStateIcon(task),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 16,
                          color: locked
                              ? KachavaColors.muted
                              : KachavaColors.ink)),
                ),
                if (trailing.isNotEmpty)
                  Flexible(
                    child: Text(trailing,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: const TextStyle(
                            fontSize: 14, color: KachavaColors.muted)),
                  ),
                if (locked)
                  InfoTip(l10n.lockedInfo)
                else
                  const Icon(Icons.chevron_right, color: KachavaColors.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Done check, draft clock, skipped arrow or the numbered step circle.
class _TaskStateIcon extends StatelessWidget {
  const _TaskStateIcon(this.task);
  final JourneyTask task;

  @override
  Widget build(BuildContext context) {
    const size = 26.0;
    return switch (task.state) {
      TaskState.done =>
        const Icon(Icons.check_circle, color: KachavaColors.okText, size: size),
      TaskState.draft =>
        const Icon(Icons.timelapse, color: KachavaColors.primary, size: size),
      TaskState.skipped =>
        const Icon(Icons.redo, color: KachavaColors.muted, size: size),
      TaskState.pending => Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: KachavaColors.primary, width: 1.5),
          ),
          child: Text('${task.slot}',
              style: const TextStyle(
                  fontFeatures: KachavaTheme.tabular,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: KachavaColors.primary)),
        ),
    };
  }
}
