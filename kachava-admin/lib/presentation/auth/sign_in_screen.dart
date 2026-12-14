import 'package:flutter/material.dart';

import '../../core/auth_strings.dart';
import '../../core/theme/kachava_tokens.dart';

/// The only screen before sign-in: brand, one line and one action.
class SignInScreen extends StatelessWidget {
  const SignInScreen({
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
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Padding(
            padding: const EdgeInsets.all(KachavaTokens.space4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('KACHAVA LUX',
                    textAlign: TextAlign.center,
                    style:
                        theme.textTheme.titleLarge?.copyWith(letterSpacing: 4)),
                const SizedBox(height: KachavaTokens.space1),
                Text(strings.title.toUpperCase(),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelMedium
                        ?.copyWith(letterSpacing: 2)),
                const SizedBox(height: KachavaTokens.space4),
                if (checking)
                  const Center(child: CircularProgressIndicator())
                else ...[
                  Text(strings.subtitle,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium),
                  const SizedBox(height: KachavaTokens.space3),
                  FilledButton(
                    key: const Key('sign-in-microsoft'),
                    onPressed: busy ? null : onSignIn,
                    child: Text(busy ? strings.signingIn : strings.signIn),
                  ),
                  if (error != null) ...[
                    const SizedBox(height: KachavaTokens.space2),
                    Text(error!,
                        key: const Key('sign-in-error'),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: theme.colorScheme.error)),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
