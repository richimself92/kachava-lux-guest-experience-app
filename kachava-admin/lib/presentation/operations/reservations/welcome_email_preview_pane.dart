import 'package:flutter/material.dart';

import '../../../application/welcome_preview_controller.dart';
import '../../../core/html_preview_port.dart';
import '../../../core/theme/kachava_tokens.dart';
import '../../../core/welcome_email_strings.dart';
import '../../../domain/welcome_email.dart';
import '../../components/components.dart';
import 'welcome_email_section.dart';
import 'welcome_office_hours_line.dart';

/// What the guest will receive, under the reasons it cannot be sent.
class WelcomeEmailPreviewPane extends StatelessWidget {
  const WelcomeEmailPreviewPane({
    super.key,
    required this.preview,
    required this.linkOutdated,
    required this.interactive,
    required this.isEs,
    this.height,
    this.below,
  });

  final WelcomePreviewController preview;
  final bool linkOutdated;

  /// False while another dialog covers the preview.
  final bool interactive;
  final bool isEs;

  /// Fixed height of the preview area; `null` fills the space left.
  final double? height;

  /// Under the preview (the guest's email field of an OTA stay).
  final Widget? below;

  WelcomeEmailStrings get _s => WelcomeEmailStrings(isEs);

  @override
  Widget build(BuildContext context) {
    final box = Container(
      decoration: BoxDecoration(
        border: Border.all(color: KachavaTokens.lineStrong),
        borderRadius: BorderRadius.circular(KachavaTokens.radius),
      ),
      child: _content(context),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final notice in _notices(context)) ...[
          // Its own node, so screen readers reach it.
          Semantics(container: true, child: notice),
          const SizedBox(height: KachavaTokens.space3),
        ],
        if (height == null)
          Expanded(child: box)
        else
          SizedBox(height: height, child: box),
        if (below case final widget?) ...[
          const SizedBox(height: KachavaTokens.space4),
          widget,
        ],
      ],
    );
  }

  List<Widget> _notices(BuildContext context) {
    final shown = preview.current;
    return [
      if (preview.last?.officeHours case final hours? when !hours.open)
        WelcomeOfficeHoursLine(
            hours: hours, padding: EdgeInsets.zero, isEs: isEs),
      if (preview.last?.notConfirmed ?? false)
        _callout(context, 'not-confirmed', _s.notConfirmed,
            tone: StatusTone.warning),
      if (linkOutdated) WelcomeLinkOutdated(isEs: isEs),
      if (shown?.blocker case final blocker?) _blocker(context, blocker),
      if (shown != null && !shown.isOta && !shown.configured)
        _callout(context, 'not-configured', _s.notConfigured),
    ];
  }

  /// An OTA stay is not a problem: staff paste the message in Cloudbeds.
  Widget _blocker(BuildContext context, WelcomeBlocker blocker) => _callout(
        context,
        'blocker',
        _s.blocker(blocker),
        tone: blocker == WelcomeBlocker.otaStay
            ? StatusTone.info
            : StatusTone.error,
      );

  Widget _callout(BuildContext context, String key, String text,
          {StatusTone tone = StatusTone.error}) =>
      Callout(
        key: Key('welcome-email-$key'),
        tone: tone,
        child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
      );

  Widget _content(BuildContext context) {
    if (preview.failed) return _error(context);
    final shown = preview.current;
    if (shown == null) return _PreviewSkeleton(label: _s.loadingPreview);
    if (shown.isOta) return _message(context, shown.text);
    return _letter(shown);
  }

  /// The skeleton covers the letter until the browser has painted it. Every
  /// preview gets its own frame, so "loaded" is never about an older one.
  Widget _letter(WelcomePreview shown) => Stack(
        fit: StackFit.expand,
        children: [
          KeyedSubtree(
            key: ObjectKey(shown),
            child: buildHtmlPreview(
              key: const Key('welcome-email-preview'),
              html: shown.html,
              title: shown.subject,
              onLoaded: () => preview.markRendered(shown),
              interactive: interactive,
            ),
          ),
          if (!preview.seen)
            ColoredBox(
                color: KachavaTokens.surface,
                child: _PreviewSkeleton(label: _s.loadingPreview)),
        ],
      );

  Widget _message(BuildContext context, String text) => SingleChildScrollView(
        padding: const EdgeInsets.all(KachavaTokens.space4),
        // On the web a selectable text exposes no content to screen readers.
        child: Semantics(
          label: text,
          child: ExcludeSemantics(
            child: SelectableText(text,
                key: const Key('welcome-email-ota-text'),
                style: Theme.of(context).textTheme.bodyMedium),
          ),
        ),
      );

  Widget _error(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(KachavaTokens.space4),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: KachavaTokens.space3,
            runSpacing: KachavaTokens.space2,
            children: [
              const Icon(Icons.error_outline,
                  size: 18, color: KachavaTokens.danger),
              Text(_s.previewFailed,
                  style: Theme.of(context).textTheme.bodyMedium),
              OutlinedButton(
                key: const Key('welcome-email-retry'),
                onPressed: preview.load,
                child: Text(_s.retry),
              ),
            ],
          ),
        ),
      );
}

/// Quiet bars the size of the preview (no spinner).
class _PreviewSkeleton extends StatelessWidget {
  const _PreviewSkeleton({required this.label});

  static const List<double> _widths = [0.5, 1, 0.9, 0.95, 0.6];

  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
        label: label,
        child: ListView(
          key: const Key('welcome-email-preview-loading'),
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.all(KachavaTokens.space6),
          children: [
            for (final width in _widths)
              Padding(
                padding: const EdgeInsets.only(bottom: KachavaTokens.space4),
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: width,
                  child: Container(height: 12, color: KachavaTokens.wash),
                ),
              ),
          ],
        ),
      );
}
