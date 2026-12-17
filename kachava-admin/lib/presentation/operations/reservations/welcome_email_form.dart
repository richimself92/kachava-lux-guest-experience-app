import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/kachava_tokens.dart';
import '../../../core/welcome_email_strings.dart';
import '../../../domain/welcome_email.dart';
import '../../components/components.dart';

/// Address, language, title and greeting name of the email; an OTA message
/// only has its language and which letter to use.
class WelcomeEmailForm extends StatelessWidget {
  const WelcomeEmailForm({
    super.key,
    required this.draft,
    required this.to,
    required this.isOta,
    required this.enabled,
    required this.onChanged,
    required this.isEs,
    this.onEditAddress,
    this.addressEditor,
  });

  /// `SHORT_TEXT_MAX` of the API.
  static const int nameMaxLength = 200;
  static const String _noTitle = 'none';

  final WelcomeDraft draft;

  /// The address of the last preview; `null` until it loads.
  final String? to;
  final bool isOta;
  final bool enabled;
  final ValueChanged<WelcomeDraft> onChanged;
  final bool isEs;

  /// The pencil by "To"; `null` hides it (a closed stay).
  final VoidCallback? onEditAddress;

  /// Replaces the address while staff type another one.
  final Widget? addressEditor;

  WelcomeEmailStrings get _s => WelcomeEmailStrings(isEs);

  @override
  Widget build(BuildContext context) => IgnorePointer(
        ignoring: !enabled,
        child: ExcludeFocus(
          excluding: !enabled,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!isOta) _address(context),
              _segment(_s.language, _language()),
              if (isOta) _segment(_s.letter, _letter()),
              if (!isOta) ...[_segment(_s.guestTitle, _title()), _name()],
            ],
          ),
        ),
      );

  Widget _address(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: KachavaTokens.space4),
        child: Column(
          key: const Key('welcome-email-to'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AdminFieldLabel(_s.to, info: _s.toInfo),
            addressEditor ?? _addressLine(context),
          ],
        ),
      );

  Widget _addressLine(BuildContext context) => Row(children: [
        Expanded(
          child: Text((to ?? '').isEmpty ? '—' : to!,
              style: Theme.of(context).textTheme.bodyMedium),
        ),
        if (onEditAddress case final edit?)
          IconButton(
            key: const Key('welcome-email-to-edit'),
            tooltip: _s.editEmail,
            icon: const Icon(Icons.edit_outlined, size: 18),
            onPressed: edit,
          ),
      ]);

  Widget _segment(String label, Widget options) => Padding(
        padding: const EdgeInsets.only(bottom: KachavaTokens.space4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [AdminFieldLabel(label), options],
        ),
      );

  Widget _language() => TextSegmented<String>(
        key: const Key('welcome-email-language'),
        options: const {'en': 'EN', 'es': 'ES'},
        selected: draft.language,
        onChanged: (v) => onChanged(draft.withLanguage(v)),
      );

  Widget _letter() => TextSegmented<String>(
        key: const Key('welcome-email-ota-letter'),
        options: _s.letters,
        selected: draft.otaLetter ?? WelcomeDraft.defaultOtaLetter,
        onChanged: (v) => onChanged(draft.withOtaLetter(v)),
      );

  Widget _title() => TextSegmented<String>(
        key: const Key('welcome-email-title'),
        options: {
          for (final t in GuestTitle.forLanguage(draft.language ?? 'en'))
            t.name: _s.titleLabel(t),
          _noTitle: _s.titleLabel(null),
        },
        selected: draft.title?.name ?? _noTitle,
        onChanged: (v) => onChanged(draft
            .withTitle(v == _noTitle ? null : GuestTitle.values.byName(v))),
      );

  Widget _name() => AdminTextFormField(
        label: _s.greetingName,
        initialValue: draft.addressName,
        fieldKey: const Key('welcome-email-name'),
        inputFormatters: [LengthLimitingTextInputFormatter(nameMaxLength)],
        onChanged: (v) => onChanged(draft.withAddressName(v)),
        isEs: isEs,
      );
}
