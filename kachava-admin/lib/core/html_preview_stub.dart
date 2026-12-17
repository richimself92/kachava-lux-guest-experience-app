import 'package:flutter/material.dart';

/// Placeholder where there is no browser (widget tests): "loaded" after its
/// first frame.
class StubHtmlPreview extends StatefulWidget {
  const StubHtmlPreview({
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

  @override
  State<StubHtmlPreview> createState() => _StubHtmlPreviewState();
}

class _StubHtmlPreviewState extends State<StubHtmlPreview> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onLoaded?.call();
    });
  }

  @override
  Widget build(BuildContext context) =>
      const Center(child: Icon(Icons.mail_outline));
}

Widget buildPlatformHtmlPreview({
  Key? key,
  required String html,
  required String title,
  required VoidCallback? onLoaded,
  required bool interactive,
}) =>
    StubHtmlPreview(
        key: key,
        html: html,
        title: title,
        onLoaded: onLoaded,
        interactive: interactive);
