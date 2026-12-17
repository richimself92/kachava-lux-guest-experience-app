import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/resort_strings.dart';
import '../components/components.dart';

/// `HH:mm` field with a 24-hour picker. Keys: [keyName], `<keyName>-pick`.
class SettingsTimeField extends StatelessWidget {
  const SettingsTimeField({
    super.key,
    required this.label,
    required this.controller,
    required this.keyName,
    required this.isEs,
    this.info,
    this.validator,
  });

  static final RegExp _hhmm = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');

  final String label;
  final String? info;
  final TextEditingController controller;
  final String keyName;
  final bool isEs;

  /// Runs on an empty or well-formed time.
  final FormFieldValidator<String>? validator;

  String? _validate(String? value) {
    final text = (value ?? '').trim();
    return text.isEmpty || _hhmm.hasMatch(text)
        ? validator?.call(text)
        : ResortStrings(isEs).timeFormat;
  }

  Future<void> _pick(BuildContext context) async {
    final parts = controller.text.split(':');
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
          hour: int.tryParse(parts.first) ?? 12,
          minute: parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0),
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!),
    );
    if (picked == null || !context.mounted) return;
    String two(int v) => v.toString().padLeft(2, '0');
    controller.text = '${two(picked.hour)}:${two(picked.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final s = ResortStrings(isEs);
    return AdminTextFormField(
      label: label,
      info: info,
      controller: controller,
      fieldKey: Key(keyName),
      hintText: s.notSet,
      keyboardType: TextInputType.datetime,
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9:]')),
        LengthLimitingTextInputFormatter(5),
      ],
      validator: _validate,
      suffixIcon: IconButton(
        key: Key('$keyName-pick'),
        tooltip: s.pickTime,
        icon: const Icon(Icons.schedule, size: 20),
        onPressed: () => _pick(context),
      ),
      isEs: isEs,
    );
  }
}
