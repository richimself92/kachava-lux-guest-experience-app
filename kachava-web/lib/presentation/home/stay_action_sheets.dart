import 'package:flutter/material.dart';

import '../../application/checkin_actions.dart';
import '../../application/portal_controller.dart';
import '../../core/i18n/home_l10n.dart';
import '../../core/theme/kachava_colors.dart';
import '../../data/guest_api.dart';
import '../common/widgets.dart';
import 'home_sheets.dart';
import 'waiver_text_box.dart';

/// "Sign Release Waiver": the resort text and a typed full-name signature.
Future<void> showWaiverSheet(BuildContext context, PortalController c) {
  final flow = c.stay!.checkInFlow;
  return showHomeSheet(context,
      sheetKey: 'waiver-sheet',
      title: c.l10n.releaseWaiver,
      children: [
        WaiverTextBox(text: c.l10n.text(flow.waiverText)),
        const SizedBox(height: 12),
        _WaiverSignature(controller: c, hostContext: context),
      ]);
}

class _WaiverSignature extends StatefulWidget {
  const _WaiverSignature({required this.controller, required this.hostContext});

  final PortalController controller;
  final BuildContext hostContext;

  @override
  State<_WaiverSignature> createState() => _WaiverSignatureState();
}

class _WaiverSignatureState extends State<_WaiverSignature> {
  final _name = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _sign() async {
    final l10n = widget.controller.l10n;
    setState(() {
      _sending = true;
      _error = null;
    });
    final result =
        await CheckInActions(widget.controller).signWaiver(_name.text);
    if (!mounted) return;
    if (result is ApiOk<void>) {
      Navigator.of(context).pop();
      if (widget.hostContext.mounted) {
        showPortalToast(widget.hostContext, l10n.waiverSigned);
      }
      return;
    }
    setState(() {
      _sending = false;
      _error = failureMessage(l10n, result);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.controller.l10n;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
        key: const Key('waiver-name'),
        controller: _name,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(labelText: l10n.fullNameSignature),
        onChanged: (_) => setState(() {}),
      ),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(_error!,
              style: const TextStyle(
                  fontSize: 14, color: KachavaColors.dangerText)),
        ),
      const SizedBox(height: 12),
      FilledButton(
        key: const Key('waiver-sign'),
        onPressed: _sending || _name.text.trim().isEmpty ? null : _sign,
        child: Text(_sending ? l10n.sending : l10n.sign),
      ),
    ]);
  }
}

/// Departure day: asks before requesting the express check-out.
Future<void> confirmExpressCheckOut(
    BuildContext context, PortalController c) async {
  final l10n = c.l10n;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l10n.checkOutConfirm),
      content: Text(l10n.checkOutConfirmInfo),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.back)),
        FilledButton(
          key: const Key('checkout-confirm'),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(l10n.request),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  final result = await CheckInActions(c).expressCheckOut();
  if (!context.mounted) return;
  if (result is ApiOk<void>) {
    showPortalToast(context, l10n.checkOutSent);
  } else {
    showPortalToast(context, failureMessage(l10n, result), error: true);
  }
}
