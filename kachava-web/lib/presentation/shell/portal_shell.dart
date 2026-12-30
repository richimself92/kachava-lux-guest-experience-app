import 'package:flutter/material.dart';

import '../../application/portal_controller.dart';
import '../../core/i18n/l10n.dart';
import '../../core/platform/link_opener.dart';
import '../../core/platform/photo_picker.dart';
import '../../core/pwa/install_prompt_port.dart';
import '../../core/theme/kachava_colors.dart';
import '../../domain/journey.dart';
import '../common/brand.dart';
import '../common/labels.dart';
import '../common/widgets.dart';
import '../home/home_tab.dart';
import '../host/host_tab.dart';
import '../requests/requests_tab.dart';
import '../services/service_actions.dart';
import '../services/services_tab.dart';
import 'access_restricted_screen.dart';
import 'reconnecting_indicator.dart';
import 'refresh_button.dart';
import 'tab_fade.dart';

/// Root screen: access screen, loading skeleton or the 4-tab portal.
class PortalRoot extends StatelessWidget {
  const PortalRoot({
    super.key,
    required this.controller,
    required this.installPrompt,
    required this.photoPicker,
    this.links,
  });

  final PortalController controller;
  final InstallPromptPort installPrompt;
  final PhotoPicker photoPicker;
  final LinkOpener? links;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => switch (controller.phase) {
        PortalPhase.loading => LoadingSkeleton(controller: controller),
        PortalPhase.ready => PortalShell(
            controller: controller,
            installPrompt: installPrompt,
            photoPicker: photoPicker,
            links: links ?? createLinkOpener(),
          ),
        final phase =>
          AccessRestrictedScreen(l10n: controller.l10n, phase: phase),
      },
    );
  }
}

enum PortalTab { home, services, requests, host }

class PortalShell extends StatefulWidget {
  const PortalShell({
    super.key,
    required this.controller,
    required this.installPrompt,
    required this.photoPicker,
    required this.links,
  });

  final PortalController controller;
  final InstallPromptPort installPrompt;
  final PhotoPicker photoPicker;
  final LinkOpener links;

  @override
  State<PortalShell> createState() => _PortalShellState();
}

class _PortalShellState extends State<PortalShell> {
  PortalTab _tab = PortalTab.home;
  ServicesFocus? _focus;
  String? _hostPrefill;

  PortalController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    _c.addListener(_tellStatusNews);
  }

  @override
  void dispose() {
    _c.removeListener(_tellStatusNews);
    super.dispose();
  }

  /// "<service> · Confirmed" when the resort moves a request (the latest one).
  void _tellStatusNews() {
    final news = _c.takeStatusNews();
    if (news.isEmpty) return;
    final r = news.last, l10n = _c.l10n;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        showPortalToast(
            context, '${requestName(l10n, r)} · ${l10n.status(r.status)}');
      }
    });
  }

  void _select(PortalTab tab) {
    setState(() {
      _tab = tab;
      if (tab != PortalTab.services) _focus = null;
    });
    if (tab == PortalTab.host) _c.markHostSeen();
    if (tab == PortalTab.home) _c.refresh();
  }

  void _openTask(JourneyTask task) {
    if (task.core != null) {
      openCoreTask(context, _c, task);
      return;
    }
    setState(() {
      _focus = ServicesFocus(
          section: task.section!, title: taskTitle(_c.l10n, task));
      _tab = PortalTab.services;
    });
  }

  /// Add-ons and "see all": every service, never the last section visited.
  void _openAllServices() => setState(() {
        _focus = null;
        _tab = PortalTab.services;
      });

  void _openSection(String section) => setState(() {
        _focus =
            ServicesFocus(section: section, title: _c.l10n.section(section));
        _tab = PortalTab.services;
      });

  void _askHost([String? about]) {
    setState(() => _hostPrefill = about);
    _select(PortalTab.host);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = _c.l10n;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: const BrandLockup(),
        actions: [
          RefreshButton(controller: _c),
          LanguageToggle(controller: _c),
          const SizedBox(width: 8),
        ],
        bottom: _c.isReconnecting
            ? PreferredSize(
                preferredSize: const Size.fromHeight(32),
                child: ReconnectingIndicator(label: l10n.reconnecting),
              )
            : null,
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: TabFade(
          index: _tab.index,
          child: IndexedStack(
            index: _tab.index,
            children: [
              HomeTab(
                controller: _c,
                installPrompt: widget.installPrompt,
                photoPicker: widget.photoPicker,
                links: widget.links,
                onOpenTask: _openTask,
                onOpenServices: _openAllServices,
                onOpenSection: _openSection,
                onMessageHost: () => _askHost(),
              ),
              ServicesTab(
                controller: _c,
                focus: _focus,
                onBack: () => _select(PortalTab.home),
                onAskHost: _askHost,
              ),
              RequestsTab(
                controller: _c,
                onBrowse: () => _select(PortalTab.services),
                onAskHost: _askHost,
              ),
              HostTab(
                  controller: _c,
                  photoPicker: widget.photoPicker,
                  links: widget.links,
                  prefill: _hostPrefill),
            ],
          ),
        ),
      ),
      bottomNavigationBar: _tabs(l10n),
    );
  }

  /// Paper bar under a hairline; active tab = ink on a square wash.
  Widget _tabs(L10n l10n) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: KachavaColors.line)),
      ),
      child: NavigationBar(
        key: const Key('portal-tabs'),
        selectedIndex: _tab.index,
        height: 64,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        onDestinationSelected: (i) => _select(PortalTab.values[i]),
        destinations: [
          NavigationDestination(
              icon: const Icon(Icons.home_outlined), label: l10n.tabHome),
          NavigationDestination(
              icon: const Icon(Icons.room_service_outlined),
              label: l10n.tabServices),
          NavigationDestination(
              icon: const Icon(Icons.receipt_long_outlined),
              label: l10n.tabRequests),
          NavigationDestination(
            icon: Badge(
              key: const Key('host-unread-dot'),
              isLabelVisible: _c.hasUnreadHostMessage,
              smallSize: 8,
              child: const Icon(Icons.support_agent),
            ),
            label: l10n.tabHost,
          ),
        ],
      ),
    );
  }
}

/// EN | ES, always in the header; 48px targets; remembered on the device.
class LanguageToggle extends StatelessWidget {
  const LanguageToggle({super.key, required this.controller});
  final PortalController controller;

  @override
  Widget build(BuildContext context) {
    Widget option(Lang lang, String label) {
      final selected = controller.lang == lang;
      return Semantics(
        selected: selected,
        button: true,
        label: label,
        excludeSemantics: true,
        child: TextButton(
          key: Key('lang-${lang.name}'),
          style: TextButton.styleFrom(
            minimumSize: const Size(48, 48),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            foregroundColor: selected ? KachavaColors.ink : KachavaColors.muted,
            textStyle: TextStyle(
                fontSize: 15,
                fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
                decoration:
                    selected ? TextDecoration.underline : TextDecoration.none,
                decorationColor: KachavaColors.ink),
          ),
          onPressed: () => controller.setLang(lang),
          child: Text(label),
        ),
      );
    }

    return Semantics(
      label: controller.l10n.languageToggle,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        option(Lang.en, 'EN'),
        const Text('|',
            style: TextStyle(fontSize: 15, color: KachavaColors.muted)),
        option(Lang.es, 'ES'),
      ]),
    );
  }
}

/// First load: skeletons in the final layout, never a lone spinner.
class LoadingSkeleton extends StatelessWidget {
  const LoadingSkeleton({super.key, required this.controller});
  final PortalController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = controller.l10n;
    return Scaffold(
      key: const Key('portal-loading'),
      appBar: AppBar(
        title: const SkeletonBox(width: 160, height: 20),
        actions: [
          LanguageToggle(controller: controller),
          const SizedBox(width: 8)
        ],
      ),
      body: Semantics(
        label: l10n.loading,
        liveRegion: true,
        child: PageWidth(
          maxWidth: 720,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (controller.isReconnecting)
                ReconnectingIndicator(label: l10n.reconnecting),
              const SkeletonBox(width: 220, height: 18),
              const SizedBox(height: 16),
              for (var i = 0; i < 3; i++) ...[
                const SkeletonBox(height: 52),
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
