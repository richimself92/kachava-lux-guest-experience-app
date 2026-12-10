import 'package:web/web.dart' as web;

/// Web pages open in a new tab; `mailto:` / `sms:` / `tel:` hand off to the
/// device app.
void platformOpenLink(Uri uri) {
  if (uri.scheme == 'http' || uri.scheme == 'https') {
    web.window.open(uri.toString(), '_blank', 'noopener');
  } else {
    web.window.location.href = uri.toString();
  }
}
