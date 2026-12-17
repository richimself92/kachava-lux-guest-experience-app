import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/kachava_tokens.dart';
import '../../../core/welcome_email_strings.dart';
import '../../components/components.dart';

/// Types the guest's real email; it is kept only once the server confirms.
class WelcomeGuestEmailField extends StatefulWidget {
  const WelcomeGuestEmailField({
    super.key,
    required this.initial,
    required this.onSave,
    required this.isEs,
    this.onCancel,
  });

  /// Limit of the API.
  static const int maxLength = 254;

  final String initial;

  /// Whether the server stored it.
  final Future<bool> Function(String email) onSave;

  /// `null` hides Cancel (there is no address to go back to).
  final VoidCallback? onCancel;
  final bool isEs;

  @override
  State<WelcomeGuestEmailField> createState() => _WelcomeGuestEmailFieldState();
}

class _WelcomeGuestEmailFieldState extends State<WelcomeGuestEmailField> {
  static final RegExp _email =
      RegExp(r'^[^\s@,;<>]+@[^\s@,;<>]+\.[^\s@,;<>.]+$');

  late final TextEditingController _text =
      TextEditingController(text: widget.initial);
  bool _saving = false;
  String? _error;

  WelcomeEmailStrings get _s => WelcomeEmailStrings(widget.isEs);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final email = _text.text.trim();
    if (!_email.hasMatch(email)) {
      setState(() => _error = _s.invalidEmail);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final saved = await widget.onSave(email);
    if (!mounted) return;
    setState(() {
      _saving = false;
      _error = saved ? null : _s.emailNotSaved;
    });
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminFieldLabel(_s.guestEmail, readByInput: true),
          const SizedBox(height: KachavaTokens.space1),
          Semantics(
            label: _s.guestEmail,
            child: TextField(
              key: const Key('welcome-email-to-field'),
              controller: _text,
              enabled: !_saving,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              onSubmitted: (_) => _save(),
              inputFormatters: [
                LengthLimitingTextInputFormatter(
                    WelcomeGuestEmailField.maxLength)
              ],
              decoration: InputDecoration(isDense: true, errorText: _error),
            ),
          ),
          const SizedBox(height: KachavaTokens.space2),
          _actions(),
        ],
      );

  Widget _actions() => Wrap(
        spacing: KachavaTokens.space2,
        runSpacing: KachavaTokens.space2,
        children: [
          OutlinedButton(
            key: const Key('welcome-email-to-save'),
            onPressed: _saving ? null : _save,
            child: Text(_s.save),
          ),
          if (widget.onCancel case final cancel?)
            TextButton(
              key: const Key('welcome-email-to-cancel'),
              onPressed: _saving ? null : cancel,
              child: Text(_s.cancel),
            ),
        ],
      );
}
