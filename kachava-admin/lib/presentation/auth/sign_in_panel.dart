import 'package:flutter/material.dart';

import '../../core/admin_theme.dart';
import '../../core/auth_strings.dart';
import '../components/section_head.dart';
import '../navigation/admin_nav_list.dart';

/// Brand, one line and the Microsoft button.
class SignInPanel extends StatelessWidget {
  const SignInPanel({
    super.key,
    required this.strings,
    required this.checking,
    required this.busy,
    required this.error,
    required this.onSignIn,
  });

  final AuthStrings strings;
  final bool checking;
  final bool busy;
  final String? error;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) => Container(
        key: const Key('sign-in-panel'),
        constraints: const BoxConstraints(maxWidth: 388),
        padding: const EdgeInsets.symmetric(
            horizontal: KachavaTokens.space6, vertical: KachavaTokens.space8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SignInBrand(title: strings.title),
            const SizedBox(height: KachavaTokens.space6),
            const Divider(height: 1, color: KachavaTokens.line),
            const SizedBox(height: KachavaTokens.space6),
            if (checking)
              const Center(child: CircularProgressIndicator())
            else
              ..._action(Theme.of(context).textTheme),
          ],
        ),
      );

  List<Widget> _action(TextTheme text) => [
        Text(strings.subtitle,
            textAlign: TextAlign.center, style: text.bodyMedium),
        const SizedBox(height: KachavaTokens.space6),
        FilledButton(
          key: const Key('sign-in-microsoft'),
          style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              // Desktop density would shrink it to 40px.
              visualDensity: VisualDensity.standard),
          onPressed: busy ? null : onSignIn,
          child: Text(busy ? strings.signingIn : strings.signIn,
              textAlign: TextAlign.center),
        ),
        if (error != null) ...[
          const SizedBox(height: KachavaTokens.space4),
          _SignInError(message: error!),
        ],
      ];
}

class _SignInBrand extends StatelessWidget {
  const _SignInBrand({required this.title});

  static const String _isotype = 'assets/brand/kachava-isotype.png';

  final String title;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Image.asset(_isotype,
              width: 72,
              height: 72,
              filterQuality: FilterQuality.medium,
              excludeFromSemantics: true),
          const SizedBox(height: KachavaTokens.space4),
          Image.asset(AdminNavHeader.logotypeAsset,
              width: 240,
              filterQuality: FilterQuality.medium,
              semanticLabel: 'Kachava Lux'),
          const SizedBox(height: KachavaTokens.space4),
          Text(title.toUpperCase(),
              textAlign: TextAlign.center, style: KachavaAdminTheme.klLabel),
        ],
      );
}

class _SignInError extends StatelessWidget {
  const _SignInError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        liveRegion: true,
        child: Callout(
          tone: StatusTone.error,
          child: Text(message,
              key: const Key('sign-in-error'),
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: KachavaTokens.danger)),
        ),
      );
}
