import 'package:flutter/material.dart';

import '../../application/check_in_party.dart';
import '../../core/i18n/home_l10n.dart';
import '../../core/i18n/l10n.dart';
import '../../core/platform/photo_picker.dart';
import '../../core/theme/kachava_colors.dart';
import '../../core/theme/kachava_theme.dart';

/// Check-in "Guests" step: one card per person on the reservation, the lead
/// guest first, all required, each with name, nationality, date of birth,
/// passport number and (when the resort asks for it) a passport photo.
class CheckInGuestsStep extends StatefulWidget {
  const CheckInGuestsStep({
    super.key,
    required this.party,
    required this.l10n,
    required this.picker,
    required this.withPhotos,
    required this.enabled,
    required this.onChanged,
  });

  final List<PartyGuestDraft> party;
  final L10n l10n;
  final PhotoPicker picker;
  final bool withPhotos;
  final bool enabled;
  final VoidCallback onChanged;

  @override
  State<CheckInGuestsStep> createState() => _CheckInGuestsStepState();
}

class _CheckInGuestsStepState extends State<CheckInGuestsStep> {
  /// Name, nationality and passport number of each guest, seeded from the
  /// drafts so going Back and forth keeps what was typed.
  late final List<List<TextEditingController>> _fields = [
    for (final g in widget.party)
      [
        TextEditingController(text: g.fullName),
        TextEditingController(text: g.nationality),
        TextEditingController(text: g.passportNumber),
      ]
  ];

  L10n get _l10n => widget.l10n;

  @override
  void dispose() {
    for (final c in _fields.expand((f) => f)) {
      c.dispose();
    }
    super.dispose();
  }

  void _changed(VoidCallback update) {
    setState(update);
    widget.onChanged();
  }

  Future<void> _pickBirthDate(PartyGuestDraft guest) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialEntryMode: DatePickerEntryMode.input,
      initialDate: guest.dateOfBirth,
      firstDate: DateTime(1900),
      lastDate: DateTime(now.year, now.month, now.day - 1),
      helpText: _l10n.dateOfBirth,
    );
    if (picked != null && mounted) _changed(() => guest.dateOfBirth = picked);
  }

  Future<void> _pickPhoto(PartyGuestDraft guest) async {
    final photo = await widget.picker.pick();
    if (photo != null && mounted) _changed(() => guest.photo = photo);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(_l10n.partyGuests, style: KachavaTheme.display(18)),
        const SizedBox(height: 4),
        Text(_l10n.partyGuestsInfo,
            style: const TextStyle(fontSize: 14, color: KachavaColors.muted)),
        for (var i = 0; i < widget.party.length; i++) _card(i),
      ],
    );
  }

  Widget _card(int i) {
    final guest = widget.party[i];
    return Container(
      key: Key('checkin-guest-$i'),
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        border: Border.all(color: KachavaColors.line),
        borderRadius: KachavaTheme.borderRadius,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(_l10n.partyGuestTitle(i + 1, lead: i == 0),
              style:
                  const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
          _text('checkin-guest-$i-name', _l10n.passportFullName,
              controller: _fields[i][0],
              words: true,
              onChanged: (v) => guest.fullName = v),
          _text('checkin-guest-$i-nationality', _l10n.nationality,
              controller: _fields[i][1],
              words: true,
              onChanged: (v) => guest.nationality = v),
          _text('checkin-guest-$i-passport', _l10n.passportNumber,
              controller: _fields[i][2],
              onChanged: (v) => guest.passportNumber = v),
          _birthDate(i, guest),
          if (widget.withPhotos) _photo(i, guest),
        ],
      ),
    );
  }

  Widget _text(String key, String label,
          {required TextEditingController controller,
          bool words = false,
          required ValueChanged<String> onChanged}) =>
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: TextField(
          key: Key(key),
          controller: controller,
          enabled: widget.enabled,
          textCapitalization:
              words ? TextCapitalization.words : TextCapitalization.characters,
          decoration: InputDecoration(labelText: label),
          onChanged: (v) => _changed(() => onChanged(v)),
        ),
      );

  Widget _birthDate(int i, PartyGuestDraft guest) {
    final day = guest.dateOfBirth;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: OutlinedButton.icon(
        key: Key('checkin-guest-$i-dob'),
        onPressed: widget.enabled ? () => _pickBirthDate(guest) : null,
        icon: const Icon(Icons.cake_outlined, size: 20),
        label: Text(day == null
            ? _l10n.dateOfBirth
            : '${_l10n.dateOfBirth} · ${_l10n.longDate(day)}'),
      ),
    );
  }

  Widget _photo(int i, PartyGuestDraft guest) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: OutlinedButton.icon(
          key: Key('checkin-guest-$i-photo'),
          onPressed: widget.enabled ? () => _pickPhoto(guest) : null,
          icon: const Icon(Icons.badge_outlined, size: 20),
          label: Text(guest.photo == null
              ? _l10n.addPassportPhoto
              : _l10n.passportPhotoAdded),
        ),
      );
}
