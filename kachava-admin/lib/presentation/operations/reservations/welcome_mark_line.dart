import 'package:flutter/material.dart';

import '../../../application/welcome_email_sender.dart';
import '../../../core/resort_time.dart';
import '../../../core/theme/kachava_tokens.dart';
import '../../../core/welcome_email_strings.dart';
import '../../../domain/reservation.dart';
import '../../components/components.dart';

/// The staff mark of a welcome with "Undo", or the quiet "Already welcomed"
/// action while the stay still needs one.
class WelcomeMarkLine extends StatefulWidget {
  const WelcomeMarkLine({
    super.key,
    required this.detail,
    required this.sender,
    required this.resortTime,
    required this.isEs,
  });

  final StayDetail detail;
  final WelcomeEmailSender sender;
  final ResortTime resortTime;
  final bool isEs;

  @override
  State<WelcomeMarkLine> createState() => _WelcomeMarkLineState();
}

class _WelcomeMarkLineState extends State<WelcomeMarkLine> {
  bool _saving = false;

  WelcomeEmailStrings get _s => WelcomeEmailStrings(widget.isEs);
  bool get _busy => _saving || widget.sender.sending;

  /// The mark still says something: "waiting" ends once staff have the
  /// guest's own address.
  WelcomeMark? get _mark {
    final mark = widget.sender.mark;
    final outdated = mark?.kind == WelcomeMarkKind.contactRequested &&
        !widget.detail.isOtaContact;
    return outdated ? null : mark;
  }

  /// Only arrivals are in the queue, and an email with a current link
  /// already took the stay out of it.
  bool get _canMark {
    final record = widget.sender.record;
    final welcomed = record != null &&
        record.status == WelcomeEmailStatus.sent &&
        !record.linkOutdated;
    return widget.detail.row.status == StayValues.preArrival &&
        !welcomed &&
        widget.sender.mark?.kind != WelcomeMarkKind.handled;
  }

  Future<void> _save(WelcomeMarkKind? kind) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    setState(() => _saving = true);
    final saved = await widget.sender.setMark(kind);
    if (!saved) {
      showAdminToastOn(messenger, _s.markFailed,
          isError: true, isEs: widget.isEs);
    }
    if (mounted) setState(() => _saving = false);
  }

  Future<void> _markWelcomed() async {
    final ok = await showConfirmDialog(context,
        title: _s.confirmWelcomed,
        confirmLabel: _s.mark,
        cancelLabel: _s.cancel);
    if (ok && mounted) await _save(WelcomeMarkKind.handled);
  }

  @override
  Widget build(BuildContext context) {
    final mark = _mark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (mark != null) _marked(mark),
        if (_canMark)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              key: const Key('welcome-email-handled'),
              onPressed: _busy ? null : _markWelcomed,
              child: Text(_s.alreadyWelcomed),
            ),
          ),
      ],
    );
  }

  Widget _marked(WelcomeMark mark) => Padding(
        padding: const EdgeInsets.only(top: KachavaTokens.space2),
        child: Wrap(
          key: const Key('welcome-email-mark'),
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: KachavaTokens.space2,
          runSpacing: KachavaTokens.space1,
          children: [
            StatusChip(label: _s.markChip(mark.kind), tone: StatusTone.neutral),
            Text(
              [
                widget.resortTime.label(mark.at, isEs: widget.isEs),
                if (mark.by.isNotEmpty) mark.by,
              ].join(' · '),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            TextButton(
              key: const Key('welcome-email-undo'),
              onPressed: _busy ? null : () => _save(null),
              child: Text(_s.undo),
            ),
          ],
        ),
      );
}
