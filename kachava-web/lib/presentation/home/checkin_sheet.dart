import 'package:flutter/material.dart';

import '../../application/checkin_actions.dart';
import '../../application/portal_controller.dart';
import '../../core/i18n/home_l10n.dart';
import '../../core/i18n/l10n.dart';
import '../../core/platform/photo_picker.dart';
import '../../core/theme/kachava_colors.dart';
import '../../core/theme/kachava_theme.dart';
import '../../data/guest_api.dart';
import '../../domain/stay.dart';
import '../common/widgets.dart';
import 'waiver_text_box.dart';

/// "Expedite Villa Check-In": confirm the stay, add an ID photo (when the
/// resort asks for it) and sign the release waiver (when required), then
/// complete the digital check-in. Success only after the server confirms.
Future<void> showCheckInSheet(
    BuildContext context, PortalController controller, PhotoPicker picker) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    sheetAnimationStyle: KachavaTheme.sheetMotion,
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.9,
      child: CheckInSheet(
          controller: controller, picker: picker, hostContext: context),
    ),
  );
}

enum _Step { confirm, id, waiver }

class CheckInSheet extends StatefulWidget {
  const CheckInSheet({
    super.key,
    required this.controller,
    required this.picker,
    required this.hostContext,
  });

  final PortalController controller;
  final PhotoPicker picker;

  /// Home's context, for the success toast once the sheet closes.
  final BuildContext hostContext;

  @override
  State<CheckInSheet> createState() => _CheckInSheetState();
}

class _CheckInSheetState extends State<CheckInSheet> {
  late final GuestStay _stay = widget.controller.stay!;
  late final List<_Step> _steps = [
    _Step.confirm,
    if (_stay.checkInFlow.allowIdUpload) _Step.id,
    if (_stay.checkInFlow.needsWaiver) _Step.waiver,
  ];
  final _name = TextEditingController();
  int _index = 0;
  bool _confirmed = false;
  PickedPhoto? _photo;
  bool _sending = false;
  String? _error;

  L10n get _l10n => widget.controller.l10n;
  _Step get _step => _steps[_index];
  bool get _last => _index == _steps.length - 1;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _canContinue => switch (_step) {
        _Step.confirm => _confirmed,
        _Step.id => true,
        _Step.waiver => _name.text.trim().isNotEmpty,
      };

  Future<void> _pickPhoto() async {
    final photo = await widget.picker.pick();
    if (photo != null && mounted) setState(() => _photo = photo);
  }

  Future<void> _submit() async {
    setState(() {
      _sending = true;
      _error = null;
    });
    final result = await CheckInActions(widget.controller).checkIn(
      waiverName: _stay.checkInFlow.needsWaiver ? _name.text : null,
      idPhoto: _photo,
    );
    if (!mounted) return;
    if (result is ApiOk<void>) {
      Navigator.of(context).pop();
      if (widget.hostContext.mounted) {
        showPortalToast(widget.hostContext, _l10n.checkInDone);
      }
      return;
    }
    setState(() {
      _sending = false;
      _error = failureMessage(_l10n, result);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const Key('checkin-sheet'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
          child: Text(_l10n.villaCheckIn, style: KachavaTheme.display(22)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Text(_l10n.stepOf(_index + 1, _steps.length),
              style: const TextStyle(fontSize: 14, color: KachavaColors.muted)),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: switch (_step) {
              _Step.confirm => _confirmStep(),
              _Step.id => _idStep(),
              _Step.waiver => _waiverStep(),
            },
          ),
        ),
        _actions(),
      ],
    );
  }

  List<Widget> _confirmStep() {
    final party = [
      if (_stay.adults > 0) _l10n.adultsCount(_stay.adults),
      if (_stay.childrenUnder3 > 0) _l10n.childrenUnder3(_stay.childrenUnder3),
    ].join(' · ');
    return [
      Text(_l10n.yourStay, style: KachavaTheme.display(18)),
      const SizedBox(height: 8),
      Text(_stay.villaName,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
      if (_stay.datesLabel.isNotEmpty) Text(_stay.datesLabel),
      if (party.isNotEmpty) Text(party),
      const SizedBox(height: 12),
      CheckboxListTile(
        key: const Key('checkin-confirm'),
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: _confirmed,
        onChanged: (v) => setState(() => _confirmed = v ?? false),
        title: Text(_l10n.confirmDetails),
      ),
    ];
  }

  List<Widget> _idStep() => [
        Text(_l10n.idPhoto, style: KachavaTheme.display(18)),
        const SizedBox(height: 4),
        Text(_l10n.idPhotoInfo,
            style: const TextStyle(fontSize: 14, color: KachavaColors.muted)),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          key: const Key('checkin-id-pick'),
          onPressed: _sending ? null : _pickPhoto,
          icon: const Icon(Icons.badge_outlined, size: 20),
          label: Text(_l10n.choosePhoto),
        ),
        if (_photo != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_photo!.fileName,
                style: const TextStyle(fontSize: 14, color: KachavaColors.ink)),
          ),
      ];

  List<Widget> _waiverStep() => [
        Text(_l10n.releaseWaiver, style: KachavaTheme.display(18)),
        const SizedBox(height: 8),
        WaiverTextBox(text: _l10n.text(_stay.checkInFlow.waiverText)),
        const SizedBox(height: 12),
        TextField(
          key: const Key('checkin-waiver-name'),
          controller: _name,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: _l10n.fullNameSignature),
          onChanged: (_) => setState(() {}),
        ),
      ];

  Widget _actions() => StickyAction(
        top: _error == null
            ? null
            : Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(_error!,
                    key: const Key('checkin-error'),
                    style: const TextStyle(
                        fontSize: 14, color: KachavaColors.dangerText)),
              ),
        secondary: _index == 0
            ? null
            : TextButton(
                onPressed: _sending ? null : () => setState(() => _index--),
                child: Text(_l10n.back)),
        child: FilledButton(
          key: Key(_last ? 'checkin-submit' : 'checkin-next'),
          onPressed: !_canContinue || _sending
              ? null
              : _last
                  ? _submit
                  : () => setState(() => _index++),
          child: Text(_last
              ? (_sending ? _l10n.sending : _l10n.completeCheckIn)
              : _l10n.nextPage),
        ),
      );
}
