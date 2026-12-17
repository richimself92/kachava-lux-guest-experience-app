import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/kachava_tokens.dart';
import '../../../core/welcome_email_strings.dart';
import '../../../domain/welcome_email.dart';

/// Title, body and sticky footer of the welcome email dialog: form beside
/// preview from 840px, otherwise a full-screen sheet with both stacked.
class WelcomeEmailDialogFrame extends StatelessWidget {
  const WelcomeEmailDialogFrame({
    super.key,
    required this.title,
    required this.form,
    required this.preview,
    required this.actions,
    this.error,
  });

  static const double _wideFrom = 840;
  static const double _width = 720;
  static const double _maxHeight = 680;
  static const double _formWidth = 280;
  static const double _stackedPreviewHeight = 420;
  static const double _touchTarget = 44;

  final String title;
  final Widget form;

  /// Builds the preview with a fixed height, or filling it when `null`.
  final Widget Function(double? height) preview;
  final List<Widget> actions;

  /// One line above the footer.
  final Widget? error;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    if (size.width < _wideFrom) {
      return Dialog.fullscreen(
        backgroundColor: KachavaTokens.surface,
        child: SafeArea(child: _content(context, _stacked(), touch: true)),
      );
    }
    return Dialog(
      child: SizedBox(
        width: _width,
        height: math.min(_maxHeight, size.height - 48),
        child: _content(context, _columns()),
      ),
    );
  }

  Widget _content(BuildContext context, Widget body, {bool touch = false}) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(context),
          const Divider(),
          Expanded(child: body),
          const Divider(),
          if (error case final line?) line,
          _footer(touch),
        ],
      );

  /// Takes the focus on open, so screen readers start at the title.
  Widget _header(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: KachavaTokens.space6, vertical: KachavaTokens.space4),
        child: Focus(
          autofocus: true,
          child: Semantics(
            header: true,
            child: Text(title, style: Theme.of(context).textTheme.titleLarge),
          ),
        ),
      );

  Widget _columns() => Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: _formWidth,
            child: SingleChildScrollView(
                padding: const EdgeInsets.all(KachavaTokens.space6),
                child: form),
          ),
          const VerticalDivider(width: 1),
          Expanded(
            child: Padding(
                padding: const EdgeInsets.all(KachavaTokens.space6),
                child: preview(null)),
          ),
        ],
      );

  Widget _stacked() => SingleChildScrollView(
        padding: const EdgeInsets.all(KachavaTokens.space4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [form, preview(_stackedPreviewHeight)],
        ),
      );

  Widget _footer(bool touch) => Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: KachavaTokens.space6, vertical: KachavaTokens.space3),
        child: Wrap(
          alignment: WrapAlignment.end,
          spacing: KachavaTokens.space3,
          runSpacing: KachavaTokens.space2,
          children: [
            for (final action in actions)
              ConstrainedBox(
                constraints:
                    BoxConstraints(minHeight: touch ? _touchTarget : 0),
                child: action,
              ),
          ],
        ),
      );
}

/// Why the last attempt did not end as "sent"; an unconfirmed one is not a
/// plain failure (it may have been sent).
class WelcomeSendErrorLine extends StatelessWidget {
  const WelcomeSendErrorLine(
      {super.key, required this.failure, required this.isEs});

  final WelcomeSendFailure failure;
  final bool isEs;

  @override
  Widget build(BuildContext context) {
    final color = failure == WelcomeSendFailure.unconfirmed
        ? KachavaTokens.pending
        : KachavaTokens.danger;
    final style =
        Theme.of(context).textTheme.bodyMedium?.copyWith(color: color);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          KachavaTokens.space6, KachavaTokens.space3, KachavaTokens.space6, 0),
      child: Semantics(
        liveRegion: true,
        child: Row(children: [
          Icon(Icons.error_outline, size: 18, color: color),
          const SizedBox(width: KachavaTokens.space2),
          Expanded(
            child:
                Text(WelcomeEmailStrings(isEs).failure(failure), style: style),
          ),
        ]),
      ),
    );
  }
}
