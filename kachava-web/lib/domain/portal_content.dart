import 'catalog.dart';
import 'json_read.dart';

/// Social profiles the resort may link from the Home footer (in this order).
enum SocialNetwork { instagram, tiktok, facebook, youtube, spotify }

/// Editorial card of the Home carousel; opens a catalog service or a page.
class FeaturedSlide {
  const FeaturedSlide({
    required this.id,
    this.title = LocalizedText.empty,
    this.subtitle = LocalizedText.empty,
    this.imageUrl = '',
    this.targetServiceId,
    this.externalUrl,
  });

  factory FeaturedSlide.fromJson(Json json) => FeaturedSlide(
        id: asString(json['id']),
        title: LocalizedText.fromJson(json['title']),
        subtitle: LocalizedText.fromJson(json['subtitle']),
        imageUrl: asString(json['imageUrl']),
        targetServiceId: asStringOrNull(json['targetServiceId']),
        externalUrl: asStringOrNull(json['externalUrl']),
      );

  final String id;
  final LocalizedText title;
  final LocalizedText subtitle;

  /// Public URL, or a bundled `assets/…` image.
  final String imageUrl;
  final String? targetServiceId;
  final String? externalUrl;

  bool get isBundledAsset => imageUrl.startsWith('assets/');
}

/// [text] with `{firstName}` filled in, or without it (and its comma) when
/// the name is unknown. Used by the Home hero title and the welcome headline.
String greetByFirstName(String text, String firstName) => firstName.isEmpty
    ? text.replaceAll(RegExp(r',?\s*\{firstName\}'), '').trim()
    : text.replaceAll('{firstName}', firstName);

/// One-time welcome on the first visit: a short story and the services the
/// resort offers beyond lodging (all copy and slides come from the server).
class WelcomeModal {
  const WelcomeModal({
    this.enabled = false,
    this.eyebrow = LocalizedText.empty,
    this.headline = LocalizedText.empty,
    this.story = LocalizedText.empty,
    this.slides = const [],
    this.packageEyebrow = LocalizedText.empty,
    this.packageHeadline = LocalizedText.empty,
    this.packageStory = LocalizedText.empty,
  });

  factory WelcomeModal.fromJson(Object? raw) {
    final json = asJson(raw);
    final package = asJson(json['packageCopy']);
    return WelcomeModal(
      enabled: json['enabled'] == true,
      eyebrow: LocalizedText.fromJson(json['eyebrow']),
      headline: LocalizedText.fromJson(json['headline']),
      story: LocalizedText.fromJson(json['story']),
      slides: asJsonList(json['slides'])
          .map(FeaturedSlide.fromJson)
          .where((s) => s.id.isNotEmpty && s.imageUrl.isNotEmpty)
          .toList(),
      packageEyebrow: LocalizedText.fromJson(package['eyebrow']),
      packageHeadline: LocalizedText.fromJson(package['headline']),
      packageStory: LocalizedText.fromJson(package['story']),
    );
  }

  final bool enabled;
  final LocalizedText eyebrow;

  /// May contain `{firstName}`.
  final LocalizedText headline;
  final LocalizedText story;
  final List<FeaturedSlide> slides;

  /// ADR-015: the copy package stays read; empty = the general copy.
  final LocalizedText packageEyebrow;
  final LocalizedText packageHeadline;
  final LocalizedText packageStory;

  bool get canShow => enabled && slides.isNotEmpty;

  /// This welcome with the package copy wherever it is set.
  WelcomeModal withPackageCopy() => WelcomeModal(
        enabled: enabled,
        eyebrow: packageEyebrow.isEmpty ? eyebrow : packageEyebrow,
        headline: packageHeadline.isEmpty ? headline : packageHeadline,
        story: packageStory.isEmpty ? story : packageStory,
        slides: slides,
      );

  /// [text] with `{firstName}` filled in, or without it (and its comma).
  String headlineFor(String text, String firstName) =>
      greetByFirstName(text, firstName);
}

/// Resort Host contact and the circled social links of the Home footer.
class PortalContacts {
  const PortalContacts({
    this.messagingPhone = '',
    this.reservationsEmail = '',
    this.socials = const [],
    this.footerFinePrint = LocalizedText.empty,
    this.urgentPhone = '',
    this.responseTime = LocalizedText.empty,
  });

  factory PortalContacts.fromJson(Json json) => PortalContacts(
        messagingPhone: asString(json['messagingPhone']),
        reservationsEmail: asString(json['reservationsEmail']),
        socials: [
          for (final network in SocialNetwork.values)
            if (asString(json[network.name]).isNotEmpty)
              (network, asString(json[network.name])),
        ],
        footerFinePrint: LocalizedText.fromJson(json['footerFinePrint']),
        urgentPhone: asString(json['urgentPhone']),
        responseTime: LocalizedText.fromJson(json['responseTime']),
      );

  final String messagingPhone;
  final String reservationsEmail;

  /// Only the networks the resort configured.
  final List<(SocialNetwork, String)> socials;
  final LocalizedText footerFinePrint;

  /// Called when something cannot wait; empty hides the button.
  final String urgentPhone;

  /// How soon the Resort Host answers, in the resort's words.
  final LocalizedText responseTime;
}

/// Guest Home content set in the Command Center (`portal` of the stay view).
/// Empty fields mean "not configured" and their blocks stay hidden.
class PortalContent {
  const PortalContent({
    this.welcomeTitle = LocalizedText.empty,
    this.welcomeSubtitle = LocalizedText.empty,
    this.heroImageUrl,
    this.checkInInstructions = LocalizedText.empty,
    this.villaInformation = LocalizedText.empty,
    this.houseRules = LocalizedText.empty,
    this.mapAddress = LocalizedText.empty,
    this.coordinatesLabel = '',
    this.mapUrl = '',
    this.slides = const [],
    this.contacts = const PortalContacts(),
    this.welcomeModal = const WelcomeModal(),
    this.checkInTime,
    this.checkOutTime,
    this.hostHours,
    this.faq = const [],
    this.emergencyContacts = const [],
  });

  factory PortalContent.fromJson(Object? raw) {
    final json = asJson(raw);
    final map = asJson(json['mapDirections']);
    final times = asJson(json['stayTimes']);
    return PortalContent(
      welcomeTitle: LocalizedText.fromJson(json['welcomeTitle']),
      welcomeSubtitle: LocalizedText.fromJson(json['welcomeSubtitle']),
      heroImageUrl: asStringOrNull(json['heroImageUrl']),
      checkInInstructions: LocalizedText.fromJson(json['checkInInstructions']),
      villaInformation: LocalizedText.fromJson(json['villaInformation']),
      houseRules: LocalizedText.fromJson(json['houseRules']),
      mapAddress: LocalizedText.fromJson(map['address']),
      coordinatesLabel: asString(map['coordinatesLabel']),
      mapUrl: asString(map['mapUrl']),
      slides: asJsonList(json['featuredSlides'])
          .map(FeaturedSlide.fromJson)
          .where((s) => s.id.isNotEmpty && s.imageUrl.isNotEmpty)
          .toList(),
      contacts: PortalContacts.fromJson(asJson(json['contactAndSocials'])),
      welcomeModal: WelcomeModal.fromJson(json['welcomeModal']),
      checkInTime: asStringOrNull(times['checkInTime']),
      checkOutTime: asStringOrNull(times['checkOutTime']),
      hostHours: _hours(asJson(json['hostHours'])),
      faq: [
        for (final e in asJsonList(json['faq']))
          (
            question: LocalizedText.fromJson(e['question']),
            answer: LocalizedText.fromJson(e['answer'])
          ),
      ].where((e) => !e.question.isEmpty).toList(),
      emergencyContacts: [
        for (final c in asJsonList(json['emergencyContacts']))
          (
            label: LocalizedText.fromJson(c['label']),
            phone: asString(c['phone'])
          ),
      ].where((c) => c.phone.isNotEmpty).toList(),
    );
  }

  final LocalizedText welcomeTitle;
  final LocalizedText welcomeSubtitle;

  /// Overrides the villa photo on the hero; null = villa photo or facade.
  final String? heroImageUrl;
  final LocalizedText checkInInstructions;
  final LocalizedText villaInformation;
  final LocalizedText houseRules;
  final LocalizedText mapAddress;
  final String coordinatesLabel;
  final String mapUrl;
  final List<FeaturedSlide> slides;
  final PortalContacts contacts;
  final WelcomeModal welcomeModal;

  /// `HH:mm` resort times; null when not configured.
  final String? checkInTime;
  final String? checkOutTime;

  /// When the Resort Host answers (`HH:mm` start, end); null when unknown.
  final (String, String)? hostHours;

  /// Frequent questions the resort answered (guest information).
  final List<({LocalizedText question, LocalizedText answer})> faq;

  /// Numbers for an emergency (Red Cross, clinic...).
  final List<({LocalizedText label, String phone})> emergencyContacts;

  static (String, String)? _hours(Json json) {
    final start = asString(json['start']), end = asString(json['end']);
    return start.isEmpty || end.isEmpty ? null : (start, end);
  }

  bool get hasDirectory =>
      !checkInInstructions.isEmpty ||
      !villaInformation.isEmpty ||
      !houseRules.isEmpty ||
      faq.isNotEmpty ||
      emergencyContacts.isNotEmpty;

  bool get hasMap =>
      mapUrl.isNotEmpty || !mapAddress.isEmpty || coordinatesLabel.isNotEmpty;
}
