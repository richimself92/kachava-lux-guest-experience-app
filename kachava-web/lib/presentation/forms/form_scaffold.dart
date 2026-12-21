import 'package:flutter/material.dart';

import '../../core/i18n/l10n.dart';
import '../../core/theme/kachava_colors.dart';
import '../../core/theme/kachava_theme.dart';
import '../common/widgets.dart';

/// Full-screen form/wizard frame: numbered title, "Step 2 of 4" + bar,
/// fields, sticky primary, optional "Save & exit", one-line error + Retry.
class FormScaffold extends StatelessWidget {
  const FormScaffold({
    super.key,
    required this.l10n,
    required this.title,
    required this.children,
    required this.primaryLabel,
    required this.onPrimary,
    this.page = 0,
    this.pages = 1,
    this.busy = false,
    this.error,
    this.onRetry,
    this.onBack,
    this.secondaryLabel,
    this.onSecondary,
    this.bottomTop,
    this.info,
  });

  final L10n l10n;
  final String title;
  final List<Widget> children;
  final String primaryLabel;
  final VoidCallback? onPrimary;
  final int page;
  final int pages;
  final bool busy;
  final String? error;
  final VoidCallback? onRetry;

  /// Previous page; null pops the route.
  final VoidCallback? onBack;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final Widget? bottomTop;
  final String? info;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: l10n.back,
          icon: const Icon(Icons.arrow_back),
          onPressed: onBack ?? () => Navigator.of(context).maybePop(),
        ),
        titleSpacing: 0,
        title: Text(title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: KachavaTheme.display(18)),
        actions: [if (info != null) InfoTip(info!)],
      ),
      body: Column(
        children: [
          if (pages > 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Row(
                children: [
                  Text(l10n.stepOf(page + 1, pages),
                      style: const TextStyle(
                          fontSize: 14,
                          color: KachavaColors.muted,
                          fontFeatures: KachavaTheme.tabular)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: LinearProgressIndicator(
                      value: (page + 1) / pages,
                      minHeight: 3,
                      borderRadius: BorderRadius.zero,
                      color: KachavaColors.brand,
                      backgroundColor: KachavaColors.line,
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: PageWidth(
              maxWidth: 640,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                // Builds the whole form so a pending field far below can be
                // scrolled into view (see [revealFirstIssue]).
                cacheExtent: 4000,
                children: children,
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: StickyAction(
        top: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (bottomTop != null) bottomTop!,
            if (error != null)
              InlineError(
                  message: error!, onRetry: onRetry, retryLabel: l10n.retry),
          ],
        ),
        secondary: secondaryLabel == null
            ? null
            : TextButton(
                onPressed: busy ? null : onSecondary,
                child: Text(secondaryLabel!)),
        child: FilledButton(
          key: const Key('form-primary'),
          onPressed: busy || onPrimary == null
              ? null
              : () {
                  onPrimary!();
                  revealFirstIssue(context);
                },
          child: Text(busy ? l10n.sending : primaryLabel),
        ),
      ),
    );
  }
}

/// A field's one-line issue ("Required", "Accept the terms"), in red.
/// [revealFirstIssue] scrolls the first one into view.
class IssueText extends StatelessWidget {
  const IssueText(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) => Text(message,
      style: const TextStyle(fontSize: 14, color: KachavaColors.dangerText));
}

/// After the primary action, scrolls the first [IssueText] under [context]
/// into view, so a pending field below the fold never looks like a dead
/// button.
void revealFirstIssue(BuildContext context) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!context.mounted) return;
    final issue = _firstIssue(context as Element);
    if (issue == null) return;
    Scrollable.ensureVisible(issue,
        alignment: 0.3, duration: const Duration(milliseconds: 220));
  });
}

Element? _firstIssue(Element root) {
  Element? found;
  void visit(Element e) {
    if (found != null) return;
    if (e.widget is IssueText) {
      found = e;
      return;
    }
    e.visitChildElements(visit);
  }

  root.visitChildElements(visit);
  return found;
}

/// Field label + control + inline issue (<= 5 words).
class LabeledField extends StatelessWidget {
  const LabeledField(
      {super.key,
      required this.label,
      required this.child,
      this.issue,
      this.info});
  final String label;
  final Widget child;
  final String? issue;
  final String? info;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            KlLabel(label),
            if (info != null) InfoTip(info!),
          ]),
          const SizedBox(height: 4),
          child,
          if (issue != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: IssueText(issue!),
            ),
        ],
      ),
    );
  }
}

/// Tappable date field (opens the date picker).
class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.l10n,
    required this.value,
    required this.onChanged,
    required this.first,
    required this.last,
    this.fieldKey,
  });

  final L10n l10n;
  final DateTime? value;
  final ValueChanged<DateTime> onChanged;
  final DateTime first;
  final DateTime last;
  final Key? fieldKey;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      key: fieldKey,
      style: OutlinedButton.styleFrom(
        alignment: Alignment.centerLeft,
        minimumSize: const Size.fromHeight(48),
        foregroundColor: KachavaColors.ink,
        textStyle:
            const TextStyle(fontSize: 16, fontFeatures: KachavaTheme.tabular),
      ),
      icon: const Icon(Icons.calendar_today_outlined, size: 18),
      label: Text(value == null ? l10n.pickDate : l10n.date(value!)),
      onPressed: () async {
        final initial = value ?? first;
        final picked = await showDatePicker(
          context: context,
          initialDate: initial.isBefore(first)
              ? first
              : (initial.isAfter(last) ? last : initial),
          firstDate: first,
          lastDate: last,
        );
        if (picked != null) {
          onChanged(DateTime.utc(picked.year, picked.month, picked.day));
        }
      },
    );
  }
}

/// Selectable card (radio / checkbox) with optional photo.
class ChoiceCard extends StatelessWidget {
  const ChoiceCard({
    super.key,
    required this.selected,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.leading,
    this.multiple = false,
    this.enabled = true,
    this.leadingWidth = 72,
    this.subtitleLines = 1,
    this.footer,
  });

  /// Extra content under the text (e.g. the bedroom of a chosen pillow).
  final Widget? footer;

  /// Width of the [leading] photo (preference menus show medium squares).
  final double leadingWidth;

  /// Lines of [subtitle] before it is cut (menus read their description whole).
  final int subtitleLines;

  final bool selected;
  final String title;
  final String? subtitle;
  final Widget? leading;
  final VoidCallback onTap;
  final bool multiple;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        selected: selected,
        inMutuallyExclusiveGroup: !multiple,
        button: true,
        child: InkWell(
          borderRadius: KachavaTheme.borderRadius,
          onTap: enabled ? onTap : null,
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: KachavaColors.surface,
              borderRadius: KachavaTheme.borderRadius,
              border: Border.all(
                color: selected ? KachavaColors.ink : KachavaColors.line,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  multiple
                      ? (selected
                          ? Icons.check_box
                          : Icons.check_box_outline_blank)
                      : (selected
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off),
                  color: selected ? KachavaColors.brand : KachavaColors.muted,
                ),
                const SizedBox(width: 10),
                if (leading != null) ...[
                  SizedBox(width: leadingWidth, child: leading),
                  const SizedBox(width: 10)
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w500)),
                      if (subtitle != null && subtitle!.isNotEmpty)
                        Text(subtitle!,
                            maxLines: subtitleLines,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 14, color: KachavaColors.muted)),
                      if (footer != null) footer!,
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
