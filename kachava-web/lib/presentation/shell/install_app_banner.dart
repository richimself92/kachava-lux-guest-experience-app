import 'package:flutter/material.dart';

import '../../core/i18n/l10n.dart';
import '../../core/pwa/install_prompt_port.dart';
import '../../core/theme/kachava_colors.dart';
import '../common/kit.dart';
import '../home/home_sheets.dart' show showHomeSheet;

/// One-line, dismissible hint to install the portal: a native "Install app"
/// button on Chromium; on iOS (no install prompt) a "How" button and the line
/// itself open the Add to Home Screen steps. Nothing when already installed.
class InstallAppBanner extends StatelessWidget {
  const InstallAppBanner({super.key, required this.port, required this.i18n});

  final InstallPromptPort port;
  final L10n i18n;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: port,
      builder: (context, _) {
        final mode = InstallBannerMode.of(port);
        if (mode == InstallBannerMode.hidden) return const SizedBox.shrink();
        return _buildBanner(context, mode);
      },
    );
  }

  Widget _buildBanner(BuildContext context, InstallBannerMode mode) {
    final isNative = mode == InstallBannerMode.nativePrompt;
    return Padding(
      key: const Key('install-app-banner'),
      padding: const EdgeInsets.only(bottom: 10),
      child: Callout(
        rule: KachavaColors.brand,
        child: Row(
          children: [
            Icon(isNative ? Icons.install_mobile : Icons.ios_share,
                size: 18, color: KachavaColors.primary),
            const SizedBox(width: 10),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: isNative ? null : () => _showIosSteps(context),
                child: Text(
                  i18n.installAppHint,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    color: KachavaColors.ink,
                  ),
                ),
              ),
            ),
            if (isNative)
              _buildInstallButton()
            else
              _buildIosHowButton(context),
            _buildDismissButton(),
          ],
        ),
      ),
    );
  }

  Widget _buildInstallButton() {
    return TextButton(
      key: const Key('install-app-btn'),
      style: TextButton.styleFrom(
        foregroundColor: KachavaColors.primary,
        minimumSize: const Size(48, 48),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
      ),
      onPressed: port.promptNative,
      child: Text(i18n.installAppAction),
    );
  }

  Widget _buildIosHowButton(BuildContext context) {
    return TextButton(
      key: const Key('install-ios-how'),
      style: TextButton.styleFrom(
        foregroundColor: KachavaColors.primary,
        minimumSize: const Size(48, 48),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
      ),
      onPressed: () => _showIosSteps(context),
      child: Text(i18n.installIosHow),
    );
  }

  /// Safari has no install prompt: the numbered Add to Home Screen steps.
  Future<void> _showIosSteps(BuildContext context) {
    final steps = i18n.installIosSteps;
    return showHomeSheet(context,
        sheetKey: 'install-ios-sheet',
        title: i18n.installIosTitle,
        children: [
          for (var i = 0; i < steps.length; i++)
            Padding(
              key: Key('install-ios-step-${i + 1}'),
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 28,
                    child: Text('${i + 1}',
                        style: const TextStyle(
                            fontSize: 16, color: KachavaColors.primary)),
                  ),
                  Expanded(
                    child: Text(steps[i],
                        style: const TextStyle(fontSize: 16, height: 1.5)),
                  ),
                ],
              ),
            ),
        ]);
  }

  Widget _buildDismissButton() {
    return IconButton(
      key: const Key('install-app-dismiss'),
      tooltip: i18n.dismiss,
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      onPressed: port.dismiss,
      icon: const Icon(Icons.close, size: 16, color: KachavaColors.muted),
    );
  }
}
