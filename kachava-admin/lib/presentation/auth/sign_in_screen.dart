import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/auth_strings.dart';
import '../../core/theme/kachava_tokens.dart';
import 'sign_in_panel.dart';

/// The only screen before sign-in: the villa and, beside it, one action.
/// From [wideFrom] the panel sits on the right; below, under the photo.
class SignInScreen extends StatelessWidget {
  const SignInScreen({
    super.key,
    required this.strings,
    required this.checking,
    required this.busy,
    required this.error,
    required this.onSignIn,
  });

  static const double wideFrom = 900;
  static const double panelWidth = 480;

  final AuthStrings strings;
  final bool checking;
  final bool busy;
  final String? error;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    final panel = SignInPanel(
      strings: strings,
      checking: checking,
      busy: busy,
      error: error,
      onSignIn: onSignIn,
    );
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, size) => size.maxWidth >= wideFrom
            ? _SideBySide(panel: panel, height: size.maxHeight)
            : _Stacked(panel: panel, height: size.maxHeight),
      ),
    );
  }
}

class _SideBySide extends StatelessWidget {
  const _SideBySide({required this.panel, required this.height});

  final Widget panel;
  final double height;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Expanded(child: SignInPhoto(alignment: Alignment(0.55, 0))),
          Container(
            width: SignInScreen.panelWidth,
            decoration: const BoxDecoration(
              color: KachavaTokens.paper,
              border: Border(left: BorderSide(color: KachavaTokens.lineStrong)),
            ),
            child: SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: height),
                child: Center(child: panel),
              ),
            ),
          ),
        ],
      );
}

class _Stacked extends StatelessWidget {
  const _Stacked({required this.panel, required this.height});

  final Widget panel;
  final double height;

  /// Short screens (landscape phones, high zoom) give the room to the action.
  double get _photoHeight =>
      height < 480 ? 96 : math.min(height * 0.38, 420).toDouble();

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        child: Column(
          children: [
            Container(
              height: _photoHeight,
              width: double.infinity,
              decoration: const BoxDecoration(
                border:
                    Border(bottom: BorderSide(color: KachavaTokens.lineStrong)),
              ),
              child: const SignInPhoto(alignment: Alignment(0.2, 0.3)),
            ),
            ConstrainedBox(
              constraints:
                  BoxConstraints(minHeight: math.max(0, height - _photoHeight)),
              child: Center(child: panel),
            ),
          ],
        ),
      );
}

/// Official villa facade, decorative: it fades in over a warm fill, which is
/// also what remains if the photo cannot load.
class SignInPhoto extends StatelessWidget {
  const SignInPhoto({super.key, required this.alignment});

  static const String asset = 'assets/brand/kachava-villa-hero.jpg';

  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return ColoredBox(
      color: KachavaTokens.wash,
      child: Image.asset(
        asset,
        key: const Key('sign-in-photo'),
        fit: BoxFit.cover,
        alignment: alignment,
        width: double.infinity,
        height: double.infinity,
        filterQuality: FilterQuality.medium,
        excludeFromSemantics: true,
        errorBuilder: (_, __, ___) => const SizedBox.expand(),
        frameBuilder: (_, child, frame, loaded) => AnimatedOpacity(
          opacity: loaded || frame != null ? 1 : 0,
          duration: still ? Duration.zero : KachavaTokens.motion,
          curve: KachavaTokens.easeQuiet,
          child: child,
        ),
      ),
    );
  }
}
