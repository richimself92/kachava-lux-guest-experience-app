import 'link_opener_stub.dart'
    if (dart.library.js_interop) 'link_opener_web.dart';

/// Opens external links (map, email, SMS, social pages) outside the portal.
abstract interface class LinkOpener {
  void open(Uri uri);
}

/// Browser opener on the web; a no-op on headless platforms (tests).
LinkOpener createLinkOpener() => const _PlatformLinkOpener();

class _PlatformLinkOpener implements LinkOpener {
  const _PlatformLinkOpener();

  @override
  void open(Uri uri) => platformOpenLink(uri);
}
