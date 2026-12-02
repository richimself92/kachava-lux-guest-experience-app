import 'package:flutter/material.dart';

import '../../core/theme/kachava_colors.dart';
import '../../core/theme/kachava_theme.dart';

/// The resort's release waiver text in a framed, scrollable box.
class WaiverTextBox extends StatelessWidget {
  const WaiverTextBox({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
        key: const Key('waiver-text'),
        constraints: const BoxConstraints(maxHeight: 220),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: KachavaColors.surface,
          border: Border.all(color: KachavaColors.lineStrong),
          borderRadius: KachavaTheme.borderRadius,
        ),
        child: SingleChildScrollView(
          child: Text(text, style: const TextStyle(fontSize: 15, height: 1.5)),
        ),
      );
}
