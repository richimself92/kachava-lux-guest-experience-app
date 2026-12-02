import 'package:flutter/widgets.dart';

import '../../core/admin_list_strings.dart';
import '../../core/portal_strings.dart';

/// Field checks of the Guest portal form; the server repeats each of them.
class PortalValidators {
  const PortalValidators(this.isEs);

  final bool isEs;

  static final RegExp _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  /// Empty is allowed (clears the link); otherwise a full http(s) URL.
  FormFieldValidator<String> get link => (value) {
        final text = (value ?? '').trim();
        if (text.isEmpty) return null;
        final uri = Uri.tryParse(text);
        final ok = uri != null &&
            (uri.scheme == 'https' || uri.scheme == 'http') &&
            uri.host.contains('.');
        return ok ? null : PortalStrings(isEs).fullLink;
      };

  FormFieldValidator<String> get email => (value) {
        final text = (value ?? '').trim();
        return text.isEmpty || _email.hasMatch(text)
            ? null
            : PortalStrings(isEs).validEmail;
      };

  FormFieldValidator<String> get requiredImage => (value) =>
      (value ?? '').trim().isEmpty ? AdminListStrings(isEs).required : null;
}
