import 'package:flutter/material.dart';

import '../../application/portal_controller.dart';
import '../../core/i18n/welcome_l10n.dart';
import '../../core/platform/link_opener.dart';
import '../../core/platform/photo_picker.dart';
import '../../core/pwa/install_prompt_port.dart';
import '../../data/guest_api.dart';
import '../../domain/journey.dart';
import '../common/brand.dart';
import '../common/labels.dart';
import '../common/widgets.dart';
import '../shell/install_app_banner.dart';
import 'checkin_sheet.dart';
import 'contact_footer.dart';
import 'featured_carousel.dart';
import 'included_section.dart';
import 'journey_section.dart';
import 'quick_actions.dart';
import 'stay_action_sheets.dart';
import 'stay_dates_block.dart';
import 'villa_hero_card.dart';
import 'villa_summary_panel.dart';
import 'welcome_modal.dart';

/// Home: villa hero, Check-In → Check-Out dates with the check-in / check-out
/// action, the villa summary, the stay journey, quick actions, featured
/// slides and the Resort Host contact — with the sticky "Next" / "Not now".
/// What the stay includes goes before the summary for package stays and
/// after the journey for à la carte stays (ADR-015).
class HomeTab extends StatefulWidget {
  const HomeTab({
    super.key,
    required this.controller,
    required this.installPrompt,
    required this.photoPicker,
    required this.links,
    required this.onOpenTask,
    required this.onOpenServices,
    this.onOpenSection,
    required this.onMessageHost,
  });

  final PortalController controller;
  final InstallPromptPort installPrompt;
  final PhotoPicker photoPicker;
  final LinkOpener links;
  final ValueChanged<JourneyTask> onOpenTask;
  final VoidCallback onOpenServices;

  /// Opens the Services tab on one section.
  final ValueChanged<String>? onOpenSection;
  final VoidCallback onMessageHost;

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  bool _skipping = false;
  final _scroll = ScrollController();

  PortalController get _c => widget.controller;

  /// The resort's welcome opens by itself every time the app opens.
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _c.shouldShowWelcome) _openWelcome();
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Seen however it closes; "Personalize" continues with the next pending
  /// journey task, or brings the reservation hero into view when all is set.
  Future<void> _openWelcome() async {
    final choice = await showWelcomeModal(context, _c);
    _c.markWelcomeSeen();
    if (!mounted) return;
    if (choice == WelcomeChoice.experiences) return _openExperiences();
    if (choice == WelcomeChoice.host) return widget.onMessageHost();
    if (choice != WelcomeChoice.personalize) return;
    final next = _c.journey?.next;
    if (next != null) return widget.onOpenTask(next);
    if (_scroll.hasClients) {
      _scroll.animateTo(0,
          duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
    }
  }

  void _openExperiences() {
    final open = widget.onOpenSection;
    open == null ? widget.onOpenServices() : open('EXPERIENCES');
  }

  /// "Not now" is stored on the stay; the row moves only after the server
  /// confirms, otherwise a one-line error with Retry.
  Future<void> _skip(JourneyTask task) async {
    if (_skipping) return;
    setState(() => _skipping = true);
    final result = await _c.skip(task);
    if (!mounted) return;
    setState(() => _skipping = false);
    if (result is ApiFailed) {
      final l10n = _c.l10n;
      showPortalToast(context, failureMessage(l10n, result),
          error: true, onRetry: () => _skip(task), retryLabel: l10n.retry);
    }
  }

  @override
  Widget build(BuildContext context) {
    final next = _c.journey!.next;
    return Column(
      key: const Key('screen-home'),
      children: [
        Expanded(
          child: PageWidth(
            maxWidth: 720,
            child: SingleChildScrollView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _sections(context),
              ),
            ),
          ),
        ),
        if (next != null) _sticky(next),
      ],
    );
  }

  List<Widget> _sections(BuildContext context) {
    final stay = _c.stay!;
    final l10n = _c.l10n;
    final slides = stay.portal.slides;
    return [
      InstallAppBanner(port: widget.installPrompt, i18n: l10n),
      VillaHeroCard(stay: stay, l10n: l10n, allSet: _c.journey!.allSet),
      if (_c.canShowWelcome) _replayWelcome() else const SizedBox(height: 18),
      StayDatesBlock(
        stay: stay,
        l10n: l10n,
        today: _c.clock.today(),
        onCheckIn: () => showCheckInSheet(context, _c, widget.photoPicker),
        onCheckOut: () => confirmExpressCheckOut(context, _c),
      ),
      const SizedBox(height: 18),
      if (stay.isPackage) ..._included(),
      VillaSummaryPanel(stay: stay, l10n: l10n),
      const SizedBox(height: 24),
      JourneySection(
          journey: _c.journey!, l10n: l10n, onOpenTask: widget.onOpenTask),
      const SizedBox(height: 24),
      if (!stay.isPackage) ..._included(),
      QuickActions(
        stay: stay,
        l10n: l10n,
        links: widget.links,
        onSignWaiver: () => showWaiverSheet(context, _c),
        onOpenServices: widget.onOpenServices,
      ),
      if (slides.isNotEmpty) ...[
        const SizedBox(height: 28),
        FeaturedCarousel(controller: _c, slides: slides, links: widget.links),
      ],
      const SizedBox(height: 28),
      ContactFooter(
        l10n: l10n,
        contacts: stay.portal.contacts,
        links: widget.links,
        onMessageHost: widget.onMessageHost,
      ),
      const BotanicalDivider(),
    ];
  }

  /// ADR-015: package stays lead with their package; à la carte stays see
  /// what their stay includes after the villa essentials.
  List<Widget> _included() => [
        if (_c.includedServices.isNotEmpty) ...[
          IncludedSection(
              controller: _c,
              onOpenServices: widget.onOpenServices,
              onOpenSection: widget.onOpenSection),
          const SizedBox(height: 24),
        ],
      ];

  /// Quiet way back to the welcome story, right under the hero.
  Widget _replayWelcome() => Align(
        alignment: Alignment.centerRight,
        child: TextButton.icon(
          key: const Key('welcome-modal-replay'),
          onPressed: _openWelcome,
          icon: const Icon(Icons.auto_awesome_outlined, size: 18),
          label: Text(_c.l10n.welcomeReplay),
        ),
      );

  Widget _sticky(JourneyTask next) {
    final l10n = _c.l10n;
    return StickyAction(
      secondary: TextButton(
        key: const Key('journey-not-now'),
        onPressed: _skipping ? null : () => _skip(next),
        child: Text(l10n.notNow),
      ),
      child: FilledButton(
        key: const Key('journey-next'),
        onPressed: () => widget.onOpenTask(next),
        child: Text(l10n.next(taskName(l10n, next)),
            maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    );
  }
}
