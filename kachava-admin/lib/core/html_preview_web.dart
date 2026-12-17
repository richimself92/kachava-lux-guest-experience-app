import 'dart:async';
import 'dart:js_interop';

import 'package:flutter/widgets.dart';

extension type _JsIFrame._(JSObject _) implements JSObject {
  external void setAttribute(String name, String value);
  external void addEventListener(String type, JSFunction listener);
}

/// An `<iframe sandbox="" srcdoc>`: the empty sandbox blocks scripts, forms,
/// popups and same-origin access. It scrolls its own document, so nothing of
/// the app may cover it (see `showWelcomeEmailDialog`).
class _WebHtmlPreview extends StatefulWidget {
  const _WebHtmlPreview({
    super.key,
    required this.html,
    required this.title,
    required this.interactive,
    this.onLoaded,
  });

  final String html;
  final String title;
  final bool interactive;
  final VoidCallback? onLoaded;

  /// A slow image must not keep the letter hidden for ever.
  static const Duration maxWait = Duration(seconds: 15);

  @override
  State<_WebHtmlPreview> createState() => _WebHtmlPreviewState();
}

class _WebHtmlPreviewState extends State<_WebHtmlPreview> {
  _JsIFrame? _frame;
  Timer? _giveUp;

  void _onCreated(Object element) {
    final frame = element as _JsIFrame;
    // The sandbox goes first: it applies to the document loaded next.
    frame.setAttribute('sandbox', '');
    frame.setAttribute('referrerpolicy', 'no-referrer');
    frame.setAttribute('tabindex', '0');
    frame.addEventListener('load', ((JSAny _) => _loaded()).toJS);
    _giveUp = Timer(_WebHtmlPreview.maxWait, _loaded);
    _frame = frame;
    _applyStyle();
    _applyContent();
  }

  void _loaded() {
    _giveUp?.cancel();
    if (mounted) widget.onLoaded?.call();
  }

  @override
  void dispose() {
    _giveUp?.cancel();
    super.dispose();
  }

  void _applyStyle() => _frame?.setAttribute(
      'style',
      'border:0;width:100%;height:100%;'
          'pointer-events:${widget.interactive ? 'auto' : 'none'}');

  void _applyContent() {
    _frame?.setAttribute('title', widget.title);
    _frame?.setAttribute('srcdoc', widget.html);
  }

  @override
  void didUpdateWidget(_WebHtmlPreview old) {
    super.didUpdateWidget(old);
    if (old.interactive != widget.interactive) _applyStyle();
    if (old.html != widget.html || old.title != widget.title) _applyContent();
  }

  @override
  Widget build(BuildContext context) => HtmlElementView.fromTagName(
      tagName: 'iframe', onElementCreated: _onCreated);
}

Widget buildPlatformHtmlPreview({
  Key? key,
  required String html,
  required String title,
  required VoidCallback? onLoaded,
  required bool interactive,
}) =>
    _WebHtmlPreview(
        key: key,
        html: html,
        title: title,
        onLoaded: onLoaded,
        interactive: interactive);
