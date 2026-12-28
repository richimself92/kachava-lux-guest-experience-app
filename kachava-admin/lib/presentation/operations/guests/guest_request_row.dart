import 'package:flutter/material.dart';

import '../../../core/request_strings.dart';
import '../../../core/theme/kachava_tokens.dart';
import '../../../domain/guest_profile.dart';
import '../../../domain/service_request.dart';
import '../../components/components.dart';

/// One line of the guest profile's requests: title and status, plus
/// "Confirm" on a booking still waiting for the Resort Host.
class GuestRequestRow extends StatefulWidget {
  const GuestRequestRow({
    super.key,
    required this.entry,
    required this.requests,
    required this.isEs,
    required this.onMoved,
  });

  final GuestRequestEntry entry;

  /// Null hides Confirm (e.g. no access to the Requests queue).
  final ServiceRequestRepository? requests;
  final bool isEs;

  /// Runs after a server-confirmed move (reload the profile).
  final VoidCallback onMoved;

  @override
  State<GuestRequestRow> createState() => _GuestRequestRowState();
}

class _GuestRequestRowState extends State<GuestRequestRow> {
  bool _busy = false;

  RequestStrings get _s => RequestStrings(widget.isEs);

  Future<void> _confirm(ServiceRequestRepository requests) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    setState(() => _busy = true);
    try {
      await requests.transition(widget.entry.id, RequestAction.confirm);
      showAdminToastOn(messenger, _s.moved);
      widget.onMoved();
    } catch (_) {
      showAdminToastOn(messenger, _s.actionFailed,
          isError: true, isEs: widget.isEs);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.entry;
    final requests = widget.requests;
    return Padding(
      padding: const EdgeInsets.only(bottom: KachavaTokens.space2),
      child: Row(children: [
        Expanded(child: Text(r.title)),
        if (requests != null && r.awaitsConfirmation)
          Padding(
            padding: const EdgeInsets.only(right: KachavaTokens.space2),
            child: TextButton(
              key: Key('guest-request-confirm-${r.id}'),
              onPressed: _busy ? null : () => _confirm(requests),
              child: Text(_s.action(RequestAction.confirm)),
            ),
          ),
        StatusChip.fromStatus(r.status, isEs: widget.isEs),
      ]),
    );
  }
}
