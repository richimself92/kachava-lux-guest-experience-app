import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../application/welcome_email_sender.dart';
import '../../../application/welcome_preview_controller.dart';
import '../../../core/welcome_email_strings.dart';
import '../../../domain/reservation.dart';
import '../../components/components.dart';
import 'welcome_email_dialog_frame.dart';
import 'welcome_email_form.dart';
import 'welcome_email_preview_pane.dart';
import 'welcome_email_route.dart';
import 'welcome_guest_email_field.dart';

/// Opens the welcome email of [detail]: staff see exactly what the guest
/// gets, then send it (or copy the message of an OTA stay).
Future<void> showWelcomeEmailDialog(
  BuildContext context, {
  required StayDetail detail,
  required WelcomeEmailSender sender,
  required bool isEs,
}) =>
    showEmbeddedPageDialog(
      context,
      builder: (_) =>
          WelcomeEmailDialog(detail: detail, sender: sender, isEs: isEs),
    );

class WelcomeEmailDialog extends StatefulWidget {
  const WelcomeEmailDialog({
    super.key,
    required this.detail,
    required this.sender,
    required this.isEs,
  });

  final StayDetail detail;
  final WelcomeEmailSender sender;
  final bool isEs;

  @override
  State<WelcomeEmailDialog> createState() => _WelcomeEmailDialogState();
}

class _WelcomeEmailDialogState extends State<WelcomeEmailDialog> {
  late final WelcomePreviewController _preview = WelcomePreviewController(
    port: widget.sender.port,
    stayId: widget.detail.id,
    draft: WelcomeDraft(language: _staffLanguage(widget.detail.language)),
  );

  /// From the click on Send (and its confirmation) to the answer.
  bool _submitting = false;
  bool _confirming = false;
  WelcomeSendFailure? _failure;
  String? _copiedText;

  /// Staff are typing another address: what they see is not who gets it.
  bool _editingEmail = false;

  WelcomeEmailStrings get _s => WelcomeEmailStrings(widget.isEs);
  bool get _sending => widget.sender.sending;
  bool get _isOta => _preview.last?.isOta ?? widget.detail.isOtaContact;

  /// `null` asks the server for its suggestion (Cloudbeds country).
  static String? _staffLanguage(String? language) =>
      const {'en', 'es'}.contains(language) ? language : null;

  /// False as soon as it starts closing: popping then would close the page.
  bool get _isOpen => ModalRoute.of(context)?.isCurrent ?? false;

  @override
  void initState() {
    super.initState();
    _preview.load();
  }

  @override
  void dispose() {
    _preview.dispose();
    super.dispose();
  }

  void _edit(WelcomeDraft draft) {
    _failure = null;
    _preview.edit(draft);
  }

  Future<void> _send(WelcomePreview shown) async {
    if (_submitting || _sending) return;
    setState(() {
      _submitting = true;
      _failure = null;
    });
    final draft = _preview.draft;
    final resend = widget.sender.needsResend;
    final confirmed = !resend || await _confirmResend(shown.to);
    if (!mounted) return;
    if (confirmed) await _submit(draft, shown.to, resend);
    if (mounted) setState(() => _submitting = false);
  }

  Future<bool> _confirmResend(String to) async {
    setState(() => _confirming = true);
    final outdated = widget.sender.record?.linkOutdated ?? false;
    final ok = await showConfirmDialog(context,
        title: _s.confirmResend(to),
        message: outdated ? _s.linkOutdated : '',
        confirmLabel: _s.resend,
        cancelLabel: _s.cancel);
    if (mounted) setState(() => _confirming = false);
    return ok;
  }

  /// The dialog may be closed meanwhile: the result is then a toast.
  Future<void> _submit(WelcomeDraft draft, String to, bool resend) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final failure = await widget.sender.send(draft, to: to, resend: resend);
    if (failure == null) {
      showAdminToastOn(messenger, _s.sent);
      if (mounted && _isOpen) Navigator.of(context).pop();
      return;
    }
    if (!mounted || !_isOpen) {
      showAdminToastOn(messenger, _s.failure(failure),
          isError: true, isEs: widget.isEs);
      return;
    }
    setState(() => _failure = failure);
    if (_previewOutdatedBy(failure)) unawaited(_preview.load());
  }

  /// The stay or the server changed since the preview: show it as it is now.
  static bool _previewOutdatedBy(WelcomeSendFailure failure) =>
      failure == WelcomeSendFailure.conflict ||
      failure == WelcomeSendFailure.blocked ||
      failure == WelcomeSendFailure.notConfigured;

  Future<void> _copy(String text) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      await Clipboard.setData(ClipboardData(text: text));
    } catch (_) {
      showAdminToastOn(messenger, _s.copyFailed, isError: true);
      return;
    }
    final asked =
        widget.sender.mark?.kind == WelcomeMarkKind.contactRequested ||
            await widget.sender.setMark(WelcomeMarkKind.contactRequested);
    if (!asked) {
      showAdminToastOn(messenger, _s.copiedNotMarked, isError: true);
    } else if (mounted) {
      setState(() => _copiedText = text);
    }
  }

  /// Once the server has the address, the preview shows who gets what.
  Future<bool> _saveEmail(String email) async {
    final saved = await widget.sender.saveEmail(email);
    if (!saved || !mounted) return saved;
    setState(() => _editingEmail = false);
    unawaited(_preview.load());
    return true;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([widget.sender, _preview]),
        builder: (_, __) => PopScope(
          // Esc and the barrier wait for the answer; Cancel does not.
          canPop: !_sending,
          child: WelcomeEmailDialogFrame(
            key: const Key('welcome-email-dialog'),
            title: _s.title,
            form: _form(),
            preview: _pane,
            error: _error(),
            actions: [_cancelButton(), _isOta ? _copyButton() : _sendButton()],
          ),
        ),
      );

  Widget _form() => WelcomeEmailForm(
        draft: _preview.draft,
        to: _preview.last?.to,
        isOta: _isOta,
        enabled: !_sending,
        onChanged: _edit,
        onEditAddress: widget.detail.row.isOpen
            ? () => setState(() => _editingEmail = true)
            : null,
        addressEditor: _editingEmail || _missingEmail ? _emailField() : null,
        isEs: widget.isEs,
      );

  bool get _missingEmail =>
      _preview.last?.blocker == WelcomeBlocker.noEmail &&
      widget.detail.row.isOpen;

  /// An OTA relay address is not the guest's: that field starts empty.
  Widget _emailField() => WelcomeGuestEmailField(
        initial: _isOta ? '' : _preview.last?.to ?? '',
        onSave: _saveEmail,
        onCancel:
            _editingEmail ? () => setState(() => _editingEmail = false) : null,
        isEs: widget.isEs,
      );

  Widget _pane(double? height) => WelcomeEmailPreviewPane(
        preview: _preview,
        linkOutdated: widget.sender.record?.linkOutdated ?? false,
        interactive: !_confirming,
        height: height,
        below: _isOta && widget.detail.row.isOpen ? _emailField() : null,
        isEs: widget.isEs,
      );

  Widget? _error() {
    final failure = _failure;
    if (failure == null) return null;
    return WelcomeSendErrorLine(
        key: const Key('welcome-email-send-error'),
        failure: failure,
        isEs: widget.isEs);
  }

  Widget _cancelButton() => TextButton(
        key: const Key('welcome-email-cancel'),
        onPressed: () => Navigator.of(context).pop(),
        child: Text(_s.cancel),
      );

  Widget _copyButton() {
    final text = _preview.current?.text;
    return FilledButton(
      key: const Key('welcome-email-copy'),
      onPressed: text == null ? null : () => _copy(text),
      child: Text(text != null && text == _copiedText ? _s.copied : _s.copy),
    );
  }

  Widget _sendButton() {
    final shown = _preview.current;
    final ready = shown != null &&
        shown.canSend &&
        _preview.seen &&
        !_editingEmail &&
        !_submitting &&
        !_sending;
    return FilledButton(
      key: const Key('welcome-email-send'),
      onPressed: ready ? () => _send(shown) : null,
      child: Text(_sending ? _s.sending : _s.send),
    );
  }
}
