import 'package:flutter/material.dart';

import '../../application/portal_controller.dart';
import '../../core/i18n/l10n.dart';
import '../../core/i18n/welcome_l10n.dart';
import '../../core/theme/kachava_brand_assets.dart';
import '../../core/theme/kachava_colors.dart';
import '../../core/theme/kachava_theme.dart';
import '../../domain/portal_content.dart';
import 'welcome_carousel.dart';

/// How the guest left the welcome: the next step, the experiences, the
/// Resort Host, or closed (explore on their own).
enum WelcomeChoice { personalize, experiences, host, explore }

/// Opens the welcome with a quiet ~220ms fade (none when the platform asks
/// for reduced motion). Esc, the close button and the barrier dismiss it.
Future<WelcomeChoice?> showWelcomeModal(
    BuildContext context, PortalController controller) {
  final still = MediaQuery.disableAnimationsOf(context);
  return showGeneralDialog<WelcomeChoice>(
    context: context,
    barrierDismissible: true,
    barrierLabel: controller.l10n.close,
    barrierColor: KachavaColors.dialogBarrier,
    transitionDuration:
        still ? Duration.zero : const Duration(milliseconds: 220),
    transitionBuilder: (_, animation, __, child) =>
        FadeTransition(opacity: animation, child: child),
    pageBuilder: (_, __, ___) => WelcomeModalView(
      modal: controller.stay!.welcomeModal,
      l10n: controller.l10n,
      firstName: controller.stay!.guestFirstName,
      primaryLabel: controller.l10n.welcomePrimaryFor(controller.journey?.next),
    ),
  );
}

/// The story on top, the service photographs, then three ways forward.
class WelcomeModalView extends StatefulWidget {
  const WelcomeModalView({
    super.key,
    required this.modal,
    required this.l10n,
    required this.firstName,
    this.primaryLabel,
  });

  final WelcomeModal modal;
  final L10n l10n;
  final String firstName;

  /// Names what the primary button opens; null keeps "Personalize my stay".
  final String? primaryLabel;

  @override
  State<WelcomeModalView> createState() => _WelcomeModalViewState();
}

class _WelcomeModalViewState extends State<WelcomeModalView> {
  final _pages = PageController();
  final Set<String> _failed = {};
  int _index = 0;
  bool _checked = false;

  L10n get _l10n => widget.l10n;

  List<FeaturedSlide> get _slides =>
      widget.modal.slides.where((s) => !_failed.contains(s.id)).toList();

  /// A slide whose photo cannot load leaves the carousel (never a blank frame).
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_checked) return;
    _checked = true;
    for (final slide in widget.modal.slides) {
      precacheImage(welcomeImage(slide), context, onError: (_, __) {
        if (mounted) setState(() => _failed.add(slide.id));
      });
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int delta) {
    final target = (_index + delta).clamp(0, _slides.length - 1);
    if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(target);
      return;
    }
    _pages.animateToPage(target,
        duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    final phone = MediaQuery.sizeOf(context).width < 600;
    final body = phone ? _phoneBody() : _body(phone);
    return phone
        ? Material(
            key: const Key('welcome-modal'),
            color: KachavaColors.paper,
            child: SafeArea(child: body))
        : Center(child: _desktopFrame(body));
  }

  Widget _desktopFrame(Widget body) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 860),
        child: Material(
          key: const Key('welcome-modal'),
          color: KachavaColors.surface,
          shape: const RoundedRectangleBorder(
            borderRadius: KachavaTheme.largeBorderRadius,
            side: BorderSide(color: KachavaColors.lineStrong),
          ),
          clipBehavior: Clip.antiAlias,
          child: body,
        ),
      );

  /// Phones: everything on one screen, nothing to scroll. The story sits on
  /// top, the photograph takes whatever height is left and both ways forward
  /// stay pinned below.
  Widget _phoneBody() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 12, 0),
            child: _topBar(),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _story(compact: true)),
          ),
          Expanded(
            child: _slides.isEmpty
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: WelcomeCarousel(
                      slides: _slides,
                      l10n: _l10n,
                      controller: _pages,
                      onPage: (i) => setState(() => _index = i),
                      compact: true,
                    ),
                  ),
          ),
          if (_slides.isNotEmpty)
            Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: _controls()),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _actions()),
          ),
        ],
      );

  /// Wider screens: the story and photographs scroll inside the framed card;
  /// the slide controls and both ways forward stay pinned below.
  Widget _body(bool phone) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _topBar(),
                  ..._story(),
                  const SizedBox(height: 16),
                  if (_slides.isNotEmpty) ...[
                    WelcomeCarousel(
                      slides: _slides,
                      l10n: _l10n,
                      controller: _pages,
                      onPage: (i) => setState(() => _index = i),
                      aspectRatio: 16 / 10,
                    ),
                  ],
                ],
              ),
            ),
          ),
          const Divider(height: 1, color: KachavaColors.line),
          if (_slides.isNotEmpty)
            Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: _controls()),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _actions()),
          ),
        ],
      );

  /// Mandala, the resort's eyebrow on a 1px gold rule (both decorative), close.
  Widget _topBar() {
    final eyebrow = _l10n.text(widget.modal.eyebrow);
    return Row(children: [
      ExcludeSemantics(
        child: Image.asset(KachavaBrandAssets.isotype,
            width: 24, height: 24, color: KachavaColors.goldEditorial),
      ),
      const SizedBox(width: 12),
      Expanded(child: eyebrow.isEmpty ? const SizedBox() : _eyebrow(eyebrow)),
      IconButton(
        key: const Key('welcome-modal-close'),
        tooltip: _l10n.close,
        icon: const Icon(Icons.close, color: KachavaColors.muted),
        onPressed: () => Navigator.of(context).pop(WelcomeChoice.explore),
      ),
    ]);
  }

  List<Widget> _story({bool compact = false}) {
    final modal = widget.modal;
    final story = _l10n.text(modal.story);
    final headline =
        modal.headlineFor(_l10n.text(modal.headline), widget.firstName);
    return [
      SizedBox(height: compact ? 0 : 6),
      Semantics(
        header: true,
        child: Text(headline,
            maxLines: compact ? 2 : null,
            overflow: compact ? TextOverflow.ellipsis : null,
            style: KachavaTheme.display(compact ? 22 : 26)),
      ),
      if (story.isNotEmpty) ...[
        SizedBox(height: compact ? 6 : 10),
        Text(story,
            maxLines: compact ? 4 : null,
            overflow: compact ? TextOverflow.ellipsis : null,
            style: TextStyle(
                fontSize: compact ? 14 : 15,
                height: compact ? 1.4 : 1.5,
                color: KachavaColors.muted)),
      ],
    ];
  }

  /// The eyebrow text, then a 1px editorial-gold rule to the close button.
  /// Long copy (or a narrow phone) shortens the text, never overflows the row.
  Widget _eyebrow(String text) => LayoutBuilder(
        builder: (context, box) => Row(children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: box.maxWidth - 36),
            child: Text(text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 12,
                    letterSpacing: 1.6,
                    fontWeight: FontWeight.w500,
                    color: KachavaColors.muted)),
          ),
          const SizedBox(width: 12),
          const Expanded(
              child: ExcludeSemantics(
                  child:
                      Divider(color: KachavaColors.goldEditorial, height: 1))),
        ]),
      );

  Widget _controls() {
    final total = _slides.length;
    final index = _index.clamp(0, total - 1);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(children: [
        IconButton(
          key: const Key('welcome-previous'),
          tooltip: _l10n.previousSlide,
          onPressed: index > 0 ? () => _go(-1) : null,
          icon: const Icon(Icons.chevron_left),
        ),
        Expanded(
          child: Semantics(
            liveRegion: true,
            label: _l10n.slideOf(index + 1, total),
            child: ExcludeSemantics(child: _pagination(index, total)),
          ),
        ),
        IconButton(
          key: const Key('welcome-next'),
          tooltip: _l10n.nextSlide,
          onPressed: index < total - 1 ? () => _go(1) : null,
          icon: const Icon(Icons.chevron_right),
        ),
      ]),
    );
  }

  Widget _pagination(int index, int total) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < total; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: i == index ? 20 : 8,
              height: 4,
              decoration: BoxDecoration(
                color:
                    i == index ? KachavaColors.brand : KachavaColors.lineStrong,
                borderRadius: KachavaTheme.borderRadius,
              ),
            ),
          const SizedBox(width: 12),
          Text('${index + 1} / $total',
              style: const TextStyle(fontSize: 14, color: KachavaColors.muted)),
        ],
      );

  List<Widget> _actions() => [
        FilledButton(
          key: const Key('welcome-modal-primary'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          onPressed: () => Navigator.of(context).pop(WelcomeChoice.personalize),
          child: Text(widget.primaryLabel ?? _l10n.welcomePrimary),
        ),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(
              child: _secondary('welcome-modal-experiences',
                  _l10n.welcomeExperiences, WelcomeChoice.experiences)),
          const SizedBox(width: 8),
          Expanded(
              child: _secondary(
                  'welcome-modal-host', _l10n.welcomeHost, WelcomeChoice.host)),
        ]),
      ];

  /// A quiet action beside its pair; long labels wrap to two lines.
  Widget _secondary(String key, String label, WelcomeChoice choice) =>
      TextButton(
        key: Key(key),
        style: TextButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            padding: const EdgeInsets.symmetric(horizontal: 8)),
        onPressed: () => Navigator.of(context).pop(choice),
        child: Text(label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis),
      );
}
