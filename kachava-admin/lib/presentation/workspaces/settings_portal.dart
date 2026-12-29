import 'package:flutter/material.dart';

import '../../application/resort_settings_controller.dart';
import '../../core/portal_strings.dart';
import '../../core/resort_strings.dart';
import '../../core/theme/kachava_tokens.dart';
import '../../domain/json_draft.dart';
import '../components/components.dart';
import '../services/draft_choice_fields.dart' show DraftSwitch;
import '../services/draft_text_fields.dart';
import 'settings_portal_guest_info.dart';
import 'settings_portal_slides.dart';
import 'settings_portal_validators.dart';

export 'settings_portal_slides.dart' show ServiceOption;

/// Settings → Guest portal: the guest Home content (welcome banner, villa &
/// guest directory, map, featured slides, contact & socials) in one form
/// with one Save. It sends the whole `portalContent` block.
class SettingsPortalTab extends StatefulWidget {
  const SettingsPortalTab({
    super.key,
    required this.controller,
    required this.isEs,
    this.loadServiceOptions,
  });

  final ResortSettingsController controller;
  final bool isEs;

  /// Catalog services a slide can open; `null` offers none.
  final Future<List<ServiceOption>> Function()? loadServiceOptions;

  @override
  State<SettingsPortalTab> createState() => _SettingsPortalTabState();
}

class _SettingsPortalTabState extends State<SettingsPortalTab> {
  final _formKey = GlobalKey<FormState>();
  late final Map<String, dynamic> _initial =
      widget.controller.settings?.portalContent ?? const {};
  late final Map<String, dynamic> _welcome =
      Map<String, dynamic>.from(_initial['welcomeModal'] as Map? ?? const {});
  late final JsonDraft _draft = JsonDraft({..._initial}
    ..remove('featuredSlides')
    ..remove('faq')
    ..remove('emergencyContacts')
    ..['welcomeModal'] = ({..._welcome}..remove('slides')));
  late final List<JsonDraft> _slides = _drafts(_initial['featuredSlides']);
  late final List<JsonDraft> _welcomeSlides = _drafts(_welcome['slides']);
  late final List<JsonDraft> _faq = _drafts(_initial['faq']);
  late final List<JsonDraft> _emergency =
      _drafts(_initial['emergencyContacts']);
  List<ServiceOption> _services = const [];
  bool _saving = false;

  PortalStrings get _s => PortalStrings(widget.isEs);
  PortalValidators get _v => PortalValidators(widget.isEs);

  @override
  void initState() {
    super.initState();
    widget.loadServiceOptions?.call().then((options) {
      if (mounted) setState(() => _services = options);
    }, onError: (_) {});
  }

  static List<JsonDraft> _drafts(Object? raw) => [
        for (final s in (raw as List?) ?? const [])
          if (s is Map) JsonDraft(Map<String, dynamic>.from(s)),
      ];

  /// A blank slide for [list] (Home or welcome); ids stay unique per list.
  void _addSlide(List<JsonDraft> list) => setState(() => list.add(JsonDraft({
        'id': 'slide-${DateTime.now().microsecondsSinceEpoch}',
        'title': {'en': '', 'es': ''},
        'subtitle': {'en': '', 'es': ''},
        'imageUrlOrPath': '',
        'targetServiceId': null,
        'externalUrl': null,
      })));

  Map<String, dynamic> _collect() {
    final json = _draft.json;
    return {
      ...json,
      'featuredSlides': [for (final s in _slides) s.json],
      'faq': [for (final e in _faq) e.json],
      'emergencyContacts': [for (final c in _emergency) c.json],
      'welcomeModal': {
        ...Map<String, dynamic>.from(json['welcomeModal'] as Map? ?? const {}),
        'slides': [for (final s in _welcomeSlides) s.json],
      },
    };
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final current = widget.controller.settings;
    if (current == null) return;
    final strings = ResortStrings(widget.isEs);
    setState(() => _saving = true);
    try {
      await widget.controller.save(current.withPortalContent(_collect()));
      if (mounted) showAdminToast(context, strings.settingsSaved);
    } catch (_) {
      if (!mounted) return;
      showAdminToast(context, strings.saveFailed,
          isError: true, onRetry: _save, isEs: widget.isEs);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(KachavaTokens.space6,
              KachavaTokens.space6, KachavaTokens.space6, KachavaTokens.space2),
          child: _header(),
        ),
        Expanded(child: _body()),
      ]),
    );
  }

  /// The long form scrolls under the fixed title + Save row.
  Widget _body() => ListView(
        key: const Key('settings-portal-form'),
        padding: const EdgeInsets.all(KachavaTokens.space6),
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ..._welcomeBanner(),
                ..._welcomeModal(),
                ..._directory(),
                _section(_s.guestInfo, info: _s.guestInfoTip),
                SettingsPortalGuestInfo(
                    faq: _faq,
                    emergencyContacts: _emergency,
                    isEs: widget.isEs),
                ..._map(),
                ..._featured(),
                ..._contact(),
              ],
            ),
          ),
        ],
      );

  Widget _header() => Row(children: [
        Expanded(
          child: Row(children: [
            Flexible(
              child: Text(_s.guestPortal,
                  style: Theme.of(context).textTheme.headlineSmall),
            ),
            InfoTooltip(_s.guestPortalInfo),
          ]),
        ),
        FilledButton(
          key: const Key('portal-save'),
          onPressed: _saving ? null : _save,
          child: Text(ResortStrings(widget.isEs).save),
        ),
      ]);

  Widget _section(String title, {String? info}) => Padding(
        padding: const EdgeInsets.only(
            top: KachavaTokens.space4, bottom: KachavaTokens.space2),
        child: RuledSection(
          child: Row(children: [
            Flexible(child: SectionHead(title: title)),
            if (info != null) InfoTooltip(info),
          ]),
        ),
      );

  Widget _localized(String path, String label, {int maxLines = 1}) =>
      DraftLocalizedField(
          draft: _draft,
          path: path,
          label: label,
          maxLines: maxLines,
          isEs: widget.isEs);

  Widget _text(String path, String label,
          {String? tip, FormFieldValidator<String>? validator}) =>
      DraftTextField(
          draft: _draft,
          path: path,
          label: label,
          tip: tip,
          validator: validator);

  List<Widget> _welcomeBanner() => [
        _section(_s.welcomeBanner),
        _localized('welcomeTitle', _s.title),
        Text(_s.headlineInfo, style: Theme.of(context).textTheme.bodySmall),
        _localized('welcomeSubtitle', _s.subtitle),
        _text('heroImageUrlOrPath', _s.heroImage, tip: _s.heroImageInfo),
      ];

  /// The first-visit story and its service slides (reusing the slide editor).
  List<Widget> _welcomeModal() => [
        _section(_s.welcomeModal, info: _s.welcomeModalInfo),
        DraftSwitch(
            draft: _draft,
            path: 'welcomeModal.enabled',
            label: _s.showOnFirstVisit),
        _localized('welcomeModal.eyebrow', _s.eyebrow),
        _localized('welcomeModal.headline', _s.headline),
        Text(_s.headlineInfo, style: Theme.of(context).textTheme.bodySmall),
        _localized('welcomeModal.story', _s.story, maxLines: 4),
        ..._packageCopy(),
        const SizedBox(height: KachavaTokens.space2),
        SettingsPortalSlides(
          slides: _welcomeSlides,
          services: _services,
          onAdd: () => _addSlide(_welcomeSlides),
          onRemove: (i) => setState(() => _welcomeSlides.removeAt(i)),
          isEs: widget.isEs,
          keyPrefix: 'welcome-slide',
          showExternalLink: false,
        ),
      ];

  /// ADR-015: the welcome words PACKAGE stays read (empty = the general copy).
  List<Widget> _packageCopy() => [
        const SizedBox(height: KachavaTokens.space3),
        Row(children: [
          Flexible(
              child: Text(_s.packageCopy,
                  style: Theme.of(context).textTheme.titleSmall)),
          InfoTooltip(_s.packageCopyInfo),
        ]),
        _localized('welcomeModal.packageCopy.eyebrow', _s.eyebrow),
        _localized('welcomeModal.packageCopy.headline', _s.headline),
        _localized('welcomeModal.packageCopy.story', _s.story, maxLines: 4),
      ];

  List<Widget> _directory() => [
        _section(_s.directory),
        _localized('checkInInstructions', _s.checkInInstructions, maxLines: 4),
        _localized('villaInformation', _s.villaInformation, maxLines: 4),
        _localized('houseRules', _s.houseRules, maxLines: 6),
      ];

  List<Widget> _map() => [
        _section(_s.mapDirections),
        _localized('mapDirections.address', _s.address, maxLines: 2),
        _text('mapDirections.coordinatesLabel', _s.coordinates),
        _text('mapDirections.mapUrl', _s.mapLink, validator: _v.link),
      ];

  List<Widget> _featured() => [
        _section(_s.featured, info: _s.featuredInfo),
        SettingsPortalSlides(
          slides: _slides,
          services: _services,
          onAdd: () => _addSlide(_slides),
          onRemove: (i) => setState(() => _slides.removeAt(i)),
          isEs: widget.isEs,
        ),
      ];

  List<Widget> _contact() => [
        _section(_s.contact),
        _text('contactAndSocials.messagingPhone', _s.messagingPhone),
        _text('contactAndSocials.urgentPhone', _s.urgentPhone,
            tip: _s.urgentPhoneTip),
        _localized('contactAndSocials.responseTime', _s.responseTime),
        Text(_s.responseTimeTip, style: Theme.of(context).textTheme.bodySmall),
        _text('contactAndSocials.reservationsEmail', _s.reservationsEmail,
            validator: _v.email),
        for (final (key, label) in const [
          ('instagram', 'Instagram'),
          ('tiktok', 'TikTok'),
          ('facebook', 'Facebook'),
          ('youtube', 'YouTube'),
          ('spotify', 'Spotify'),
        ])
          _text('contactAndSocials.$key', label, validator: _v.link),
        _localized('contactAndSocials.footerFinePrint', _s.footerFinePrint,
            maxLines: 2),
      ];
}
