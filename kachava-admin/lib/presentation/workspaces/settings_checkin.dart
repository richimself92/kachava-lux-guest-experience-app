import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/resort_strings.dart';
import '../../core/theme/kachava_tokens.dart';
import '../../domain/admin_settings.dart';
import '../../domain/catalog_values.dart';
import '../components/components.dart';

/// "Digital check-in" block of the General settings form: the window, ID
/// upload, the release waiver (text required in EN and ES when on), the
/// clean-villa auto check-in gate and express check-out. Saved with the form.
class SettingsCheckInSection extends StatefulWidget {
  const SettingsCheckInSection({
    super.key,
    required this.initial,
    required this.onChanged,
    required this.isEs,
  });

  final GuestCheckInOptions initial;
  final ValueChanged<GuestCheckInOptions> onChanged;
  final bool isEs;

  @override
  State<SettingsCheckInSection> createState() => _SettingsCheckInSectionState();
}

class _SettingsCheckInSectionState extends State<SettingsCheckInSection> {
  late final _days =
      TextEditingController(text: '${widget.initial.daysBeforeArrival}');
  late final _waiverEn =
      TextEditingController(text: widget.initial.releaseWaiverText.en);
  late final _waiverEs =
      TextEditingController(text: widget.initial.releaseWaiverText.es);
  late bool _idUpload = widget.initial.allowGuestIdUpload;
  late bool _waiver = widget.initial.requireReleaseWaiver;
  late bool _cleanVilla = widget.initial.autoCheckInRequiresCleanVilla;
  late bool _selfCheckOut = widget.initial.allowSelfCheckOut;

  ResortStrings get _s => ResortStrings(widget.isEs);

  @override
  void dispose() {
    for (final c in [_days, _waiverEn, _waiverEs]) {
      c.dispose();
    }
    super.dispose();
  }

  void _emit() => widget.onChanged(GuestCheckInOptions(
        daysBeforeArrival:
            int.tryParse(_days.text.trim()) ?? widget.initial.daysBeforeArrival,
        allowGuestIdUpload: _idUpload,
        requireReleaseWaiver: _waiver,
        releaseWaiverText:
            LocalizedText(en: _waiverEn.text.trim(), es: _waiverEs.text.trim()),
        autoCheckInRequiresCleanVilla: _cleanVilla,
        allowSelfCheckOut: _selfCheckOut,
      ));

  void _set(VoidCallback change) {
    setState(change);
    _emit();
  }

  String? _validateDays(String? value) {
    final days = int.tryParse((value ?? '').trim());
    return days == null || days < 0 || days > GuestCheckInOptions.maxDays
        ? _s.daysRange(GuestCheckInOptions.maxDays)
        : null;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const Key('settings-checkin'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RuledSection(child: SectionHead(title: _s.digitalCheckIn)),
        const SizedBox(height: KachavaTokens.space2),
        AdminTextFormField(
          label: _s.checkInDays,
          info: _s.checkInDaysInfo,
          controller: _days,
          fieldKey: const Key('settings-checkin-days'),
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          validator: _validateDays,
          onChanged: (_) => _emit(),
          isEs: widget.isEs,
        ),
        _switch('settings-checkin-id-upload', _s.allowIdUpload, _idUpload,
            (v) => _set(() => _idUpload = v)),
        _switch('settings-checkin-waiver', _s.requireWaiver, _waiver,
            (v) => _set(() => _waiver = v)),
        if (_waiver) ..._waiverTexts(),
        _switch('settings-checkin-clean-villa', _s.cleanVillaGate, _cleanVilla,
            (v) => _set(() => _cleanVilla = v),
            info: _s.cleanVillaGateInfo),
        _switch('settings-checkin-self-checkout', _s.allowSelfCheckOut,
            _selfCheckOut, (v) => _set(() => _selfCheckOut = v)),
      ],
    );
  }

  List<Widget> _waiverTexts() => [
        for (final (label, controller, key) in [
          (_s.waiverEn, _waiverEn, 'settings-checkin-waiver-en'),
          (_s.waiverEs, _waiverEs, 'settings-checkin-waiver-es'),
        ])
          AdminTextFormField(
            label: label,
            isRequired: true,
            controller: controller,
            maxLines: 5,
            fieldKey: Key(key),
            validator: AdminValidators.required(widget.isEs),
            onChanged: (_) => _emit(),
            isEs: widget.isEs,
          ),
      ];

  /// Label (+ ⓘ) and a trailing switch; a plain row keeps the form's paper.
  Widget _switch(String key, String label, bool value, ValueChanged<bool> on,
          {String? info}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: KachavaTokens.space1),
        child: Row(children: [
          Flexible(child: Text(label)),
          if (info != null) InfoTooltip(info),
          const Spacer(),
          Switch(key: Key(key), value: value, onChanged: on),
        ]),
      );
}
