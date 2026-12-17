import 'package:flutter/material.dart';

/// Opens the welcome email dialog so the browser reaches the letter in it.
///
/// `showDialog` covers the window with an opaque semantics element
/// (`pointer-events: all`), and so does the dismiss action of the barrier.
/// Both lie above the preview's `<iframe>`, which then never gets the mouse
/// wheel or touch. This route has neither; a click outside and Esc still
/// close it, through the framework.
Future<void> showEmbeddedPageDialog(BuildContext context,
    {required WidgetBuilder builder}) {
  final navigator = Navigator.of(context, rootNavigator: true);
  final themes = InheritedTheme.capture(from: context, to: navigator.context);
  return navigator.push(_EmbeddedPageRoute(
    pageBuilder: (_, __, ___) =>
        SafeArea(child: themes.wrap(Builder(builder: builder))),
    barrierColor: DialogTheme.of(context).barrierColor ?? Colors.black54,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    transitionBuilder: (_, animation, __, child) =>
        FadeTransition(opacity: animation, child: child),
  ));
}

class _EmbeddedPageRoute extends RawDialogRoute<void> {
  _EmbeddedPageRoute({
    required super.pageBuilder,
    required super.barrierColor,
    required super.barrierLabel,
    required super.transitionBuilder,
  }) : super(
            transitionDuration: const Duration(milliseconds: 220),
            traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop);

  @override
  bool get semanticsDismissible => false;
}
