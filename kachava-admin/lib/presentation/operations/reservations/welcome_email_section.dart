import 'package:flutter/material.dart';

import '../../../application/welcome_email_sender.dart';
import '../../../core/resort_time.dart';
import '../../../core/responsive_breakpoints.dart';
import '../../../core/theme/kachava_tokens.dart';
import '../../../core/welcome_email_strings.dart';
import '../../../domain/reservation.dart';
import '../../components/components.dart';
import 'welcome_email_dialog.dart';
import 'welcome_mark_line.dart';

/// "Welcome email" under the guest link: the state of the last attempt and
/// the button that opens the preview. Nothing is sent from here.
class WelcomeEmailSection extends StatefulWidget {
  const WelcomeEmailSection({
    super.key,
    required this.detail,
    required this.sender,
    required this.resortTime,
    required this.isEs,
    this.takeOpenRequest,
  });

  final StayDetail detail;
  final WelcomeEmailSender sender;
  final ResortTime resortTime;
  final bool isEs;

  /// `true` once when staff came here to approve the email: the dialog opens
  /// on its own.
  final bool Function()? takeOpenRequest;

  @override
  State<WelcomeEmailSection> createState() => _WelcomeEmailSectionState();
}

class _WelcomeEmailSectionState extends State<WelcomeEmailSection> {
  final FocusNode _openFocus = FocusNode(debugLabel: 'welcome-email-open');

  WelcomeEmailSender get sender => widget.sender;
  bool get isEs => widget.isEs;
  WelcomeEmailStrings get _s => WelcomeEmailStrings(isEs);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && (widget.takeOpenRequest?.call() ?? false)) _open();
    });
  }

  @override
  void dispose() {
    _openFocus.dispose();
    super.dispose();
  }

  /// Closing the dialog returns the focus here, not to a form field further
  /// down (which would scroll the status out of view).
  void _open() {
    _openFocus.requestFocus();
    showWelcomeEmailDialog(context,
        detail: widget.detail, sender: sender, isEs: isEs);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        key: const Key('welcome-email-section'),
        listenable: sender,
        builder: (_, __) => RuledSection(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _heading(),
              ..._status(),
              WelcomeMarkLine(
                detail: widget.detail,
                sender: sender,
                resortTime: widget.resortTime,
                isEs: isEs,
              ),
              if (sender.record?.linkOutdated ?? false) ...[
                const SizedBox(height: KachavaTokens.space2),
                WelcomeLinkOutdated(isEs: isEs),
              ],
            ],
          ),
        ),
      );

  Widget _heading() {
    final label = AdminFieldLabel(_s.title, info: _s.sectionInfo);
    final button = OutlinedButton(
      key: const Key('welcome-email-open'),
      focusNode: _openFocus,
      onPressed: _open,
      child: Text(sender.needsResend ? _s.resend : _s.open),
    );
    if (MediaQuery.sizeOf(context).width >= AdminBreakpoints.mobileMaxWidth) {
      return Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: KachavaTokens.space2,
        children: [label, button],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        label,
        const SizedBox(height: KachavaTokens.space2),
        SizedBox(height: 44, child: button),
      ],
    );
  }

  List<Widget> _status() {
    final record = sender.record;
    if (record == null && !sender.sending) return const [];
    final status = sender.sending ? WelcomeEmailStatus.sending : record!.status;
    return [
      const SizedBox(height: KachavaTokens.space2),
      Row(children: [
        StatusChip(
          key: const Key('welcome-email-chip'),
          label: _s.status(status),
          tone: _tone(status),
        ),
        const SizedBox(width: KachavaTokens.space2),
        if (record != null && !sender.sending) Expanded(child: _line(record)),
        if (status == WelcomeEmailStatus.unconfirmed)
          InfoTooltip(_s.unconfirmed),
      ]),
    ];
  }

  Widget _line(WelcomeEmailRecord record) => Semantics(
        liveRegion: true,
        child: Text(
          _s.statusLine(record, widget.resortTime.label(record.at, isEs: isEs)),
          key: const Key('welcome-email-status'),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      );

  static StatusTone _tone(WelcomeEmailStatus status) => switch (status) {
        WelcomeEmailStatus.sending => StatusTone.info,
        WelcomeEmailStatus.sent => StatusTone.success,
        WelcomeEmailStatus.failed => StatusTone.error,
        WelcomeEmailStatus.unconfirmed => StatusTone.warning,
      };
}

/// The emailed guest link no longer works.
class WelcomeLinkOutdated extends StatelessWidget {
  const WelcomeLinkOutdated({super.key, required this.isEs});

  final bool isEs;

  @override
  Widget build(BuildContext context) => Callout(
        key: const Key('welcome-email-link-outdated'),
        tone: StatusTone.warning,
        child: Text(WelcomeEmailStrings(isEs).linkOutdated,
            style: Theme.of(context).textTheme.bodyMedium),
      );
}
