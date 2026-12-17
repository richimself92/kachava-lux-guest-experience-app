import 'package:flutter/widgets.dart';

import 'html_preview_stub.dart'
    if (dart.library.js_interop) 'html_preview_web.dart';

/// Shows server-rendered [html] isolated from the app: no scripts, no access
/// to the session, no popups. [title] names it for screen readers.
///
/// [onLoaded] runs once the letter and its images are on screen.
///
/// Set [interactive] to false while a dialog covers it: on web the browser
/// would otherwise hand the dialog's clicks to the preview.
Widget buildHtmlPreview({
  Key? key,
  required String html,
  required String title,
  VoidCallback? onLoaded,
  bool interactive = true,
}) =>
    buildPlatformHtmlPreview(
        key: key,
        html: html,
        title: title,
        onLoaded: onLoaded,
        interactive: interactive);
