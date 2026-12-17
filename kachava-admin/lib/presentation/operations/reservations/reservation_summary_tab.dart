import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/admin_i18n.dart';
import '../../../core/pms_strings.dart';
import '../../../core/reservation_source_strings.dart';
import '../../../core/stay_strings.dart';
import '../../../core/theme/kachava_tokens.dart';
import '../../../domain/reservation.dart';
import '../../../domain/staff_member.dart';
import '../../components/components.dart';
import '../ops_fields.dart';
import 'reservation_checkin_badges.dart';
import 'reservation_party_guests.dart';
import 'stay_inclusions_section.dart';
import 'stay_pms_line.dart';
import 'stay_source_fields.dart';

/// Summary tab: guest link (Copy), [welcomeEmail], stay facts, the rate plan package, Resort
/// Host, party, Wi-Fi and internal notes. Edits are saved with one "Save"
/// (open stays only). A Cloudbeds-linked stay follows the Cloudbeds rate
/// plan on every sync, so its rate plan is read-only here.
class ReservationSummaryTab extends StatefulWidget {
  const ReservationSummaryTab({
    super.key,
    required this.detail,
    required this.staff,
    required this.onSave,
    required this.isEs,
    this.welcomeEmail,
    this.idDocumentUrl,
  });

  final StayDetail detail;
  final List<StaffMember> staff;

  /// Throws on failure (the edits stay in the form).
  final Future<void> Function(ReservationPatch patch) onSave;
  final bool isEs;

  /// Section under the guest link; it is not part of the form.
  final Widget? welcomeEmail;

  /// HOST_ADMIN: signs a preview link of a registered guest's passport
  /// photo (0 = lead guest).
  final Future<String> Function(int guest)? idDocumentUrl;

  @override
  State<ReservationSummaryTab> createState() => _ReservationSummaryTabState();
}

class _ReservationSummaryTabState extends State<ReservationSummaryTab> {
  late final TextEditingController _ssid =
      TextEditingController(text: widget.detail.wifiSsid);
  late final TextEditingController _password =
      TextEditingController(text: widget.detail.wifiPassword);
  late final TextEditingController _notes =
      TextEditingController(text: widget.detail.internalNotes);
  late String? _hostId = widget.detail.resortHostStaffId;
  late StaySource _source = widget.detail.row.source;
  bool _sourceTouched = false;
  List<EntitlementOverride>? _override;
  late final TextEditingController _adults =
      TextEditingController(text: _countText(widget.detail.adultsCount));
  late final TextEditingController _infants = TextEditingController(
      text: _countText(widget.detail.childrenUnder3Count));
  bool _saving = false;

  StayStrings get _s => StayStrings(widget.isEs);
  StayDetail get _d => widget.detail;
  bool get _editable => _d.row.isOpen;

  @override
  void dispose() {
    _ssid.dispose();
    _password.dispose();
    _notes.dispose();
    _adults.dispose();
    _infants.dispose();
    super.dispose();
  }

  Future<void> _copyLink() async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    await Clipboard.setData(ClipboardData(text: _d.row.magicLinkUrl));
    showAdminToastOn(messenger, _s.linkCopied);
  }

  ReservationPatch _patch() {
    final host = widget.staff.where((m) => m.staffId == _hostId).firstOrNull;
    final source = _sourceFields();
    return ReservationPatch(
      resortHostStaffId: host?.staffId,
      resortHostName: host?.fullName,
      internalNotes:
          _notes.text.trim() == _d.internalNotes ? null : _notes.text.trim(),
      wifiSsid: _ssid.text.trim() == _d.wifiSsid ? null : _ssid.text.trim(),
      wifiPassword: _password.text == _d.wifiPassword ? null : _password.text,
      adultsCount: _changedCount(_adults, _d.adultsCount),
      childrenUnder3Count: _changedCount(_infants, _d.childrenUnder3Count),
      source: source.source,
      otaChannel: source.otaChannel,
      agencyName: source.agencyName,
      packageEntitlements: source.packageEntitlements,
    );
  }

  /// A new source (or confirming one under review) rebuilds the inclusions,
  /// so quantity overrides are only sent when the source stays the same.
  ({
    ReservationSource? source,
    OtaChannel? otaChannel,
    String? agencyName,
    List<EntitlementOverride>? packageEntitlements,
  }) _sourceFields() {
    final changed = _sourceTouched && !_sameSource(_source, _d.row.source);
    final send = changed || _d.row.source.needsReview;
    final s = _source.source;
    return (
      source: send ? s : null,
      otaChannel: send && s == ReservationSource.ota
          ? _source.otaChannel ?? OtaChannel.otherOta
          : null,
      agencyName: send && s == ReservationSource.marketingAgency
          ? _source.agencyName ?? ''
          : null,
      packageEntitlements: changed ? null : _override,
    );
  }

  static bool _sameSource(StaySource a, StaySource b) =>
      a.source == b.source &&
      a.otaChannel == b.otaChannel &&
      (a.agencyName ?? '').trim() == (b.agencyName ?? '').trim();

  static String _countText(int? count) => count == null ? '' : '$count';

  static int? _changedCount(TextEditingController field, int? stored) {
    final value = int.tryParse(field.text.trim());
    return value == stored ? null : value;
  }

  Future<void> _save() async {
    final patch = _patch();
    if (patch.toJson().isEmpty) return;
    setState(() => _saving = true);
    try {
      await widget.onSave(patch);
    } catch (_) {
      // The panel shows the one-line error toast.
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      key: const Key('reservation-summary'),
      padding: const EdgeInsets.all(KachavaTokens.space6),
      children: [
        _link(),
        const SizedBox(height: KachavaTokens.space4),
        if (widget.welcomeEmail case final section?) ...[
          section,
          const SizedBox(height: KachavaTokens.space4),
        ],
        StayPmsLine(link: _d.pms, origin: _d.row.origin, isEs: widget.isEs),
        ReservationCheckInBadges(
            detail: _d, isEs: widget.isEs, idDocumentUrl: widget.idDocumentUrl),
        ReservationPartyGuests(
            guests: _d.digitalCheckIn.partyGuests,
            isEs: widget.isEs,
            passportUrl: widget.idDocumentUrl),
        FactRow(label: _s.villa, value: _d.row.villaName),
        FactRow(
            label: _s.dates,
            value:
                '${_s.range(_d.row.checkIn, _d.row.checkOut)} (${_s.nights(_d.nights)})'),
        FactRow(
            label: _s.status,
            value: AdminI18n.statusLabel(_d.row.status, widget.isEs)),
        FactRow(label: _s.guests, value: '${_d.guestsCount}'),
        ..._package(),
        FactRow(label: _s.language, value: _s.languageLabel(_d.language)),
        if (_d.occasion.isNotEmpty)
          FactRow(label: _s.occasion, value: _d.occasion),
        if (_d.pets.isNotEmpty) FactRow(label: _s.pets, value: _d.pets),
        if (_d.cancellationReason case final reason?)
          FactRow(label: _s.reason, value: reason),
        const SizedBox(height: KachavaTokens.space2),
        ..._editor(),
      ],
    );
  }

  Widget _link() => Row(children: [
        Expanded(
          child: Text(_s.guestLink,
              style: Theme.of(context).textTheme.titleMedium),
        ),
        OutlinedButton.icon(
          key: const Key('reservation-copy-link'),
          onPressed: _d.row.magicLinkUrl.isEmpty ? null : _copyLink,
          icon: const Icon(Icons.copy, size: 18),
          label: Text(_s.copy),
        ),
      ]);

  /// Source (with the review flag), code and each inclusion with its usage.
  List<Widget> _package() => [
        _sourceFact(),
        if (_d.row.source.needsReview) _reviewFlag(),
        if (_d.reservationCode case final code?)
          FactRow(label: _s.reservationCode, value: code),
        StayInclusionsSection(
          entitlements: _d.packageEntitlements,
          editable: _editable,
          onOverride: (list) => _override = list,
          isEs: widget.isEs,
        ),
      ];

  /// Linked stays whose source staff never set: "Set in Cloudbeds".
  Widget _sourceFact() {
    final strings = ReservationSourceStrings(widget.isEs);
    final fact = FactRow(
        label: strings.sourceShort, value: strings.describe(_d.row.source));
    if (_d.pms == null || _d.row.source.setByStaff) {
      return KeyedSubtree(key: const Key('reservation-source'), child: fact);
    }
    return Row(
      key: const Key('reservation-source-cloudbeds'),
      children: [
        Expanded(child: fact),
        InfoTooltip(PmsStrings(widget.isEs).setInCloudbeds),
      ],
    );
  }

  Widget _reviewFlag() {
    final strings = ReservationSourceStrings(widget.isEs);
    return Row(
      key: const Key('reservation-source-review'),
      children: [
        const Icon(Icons.warning_amber_outlined,
            size: 18, color: KachavaTokens.danger),
        const SizedBox(width: KachavaTokens.space2),
        Expanded(
          child: Text(strings.needsReview,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: KachavaTokens.danger)),
        ),
        InfoTooltip(strings.needsReviewInfo),
        if (_editable)
          TextButton(
            key: const Key('reservation-source-confirm'),
            onPressed: _saving ? null : _save,
            child: Text(strings.confirm),
          ),
      ],
    );
  }

  List<Widget> _editor() => [
        _hostField(),
        StaySourceFields(
          initial: _source,
          keyPrefix: 'reservation-source-edit',
          onChanged: (v) => setState(() {
            _source = v;
            _sourceTouched = true;
          }),
          isEs: widget.isEs,
        ),
        _count(_s.adults, _adults, 'reservation-adults-edit'),
        _count(_s.childrenUnder3, _infants, 'reservation-infants-edit'),
        AdminTextFormField(
          label: _s.wifiName,
          controller: _ssid,
          fieldKey: const Key('reservation-wifi-ssid'),
          isEs: widget.isEs,
        ),
        AdminPasswordFormField(
          label: _s.wifiPassword,
          showLabel: _s.show,
          hideLabel: _s.hide,
          initialValue: _d.wifiPassword,
          onChanged: (v) => _password.text = v,
          fieldKey: const Key('reservation-wifi-password'),
          isEs: widget.isEs,
        ),
        AdminTextFormField(
          label: _s.internalNotes,
          info: _s.notesInfo,
          controller: _notes,
          maxLines: 4,
          fieldKey: const Key('reservation-notes'),
          isEs: widget.isEs,
        ),
        if (_editable)
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton(
              key: const Key('reservation-save'),
              onPressed: _saving ? null : _save,
              child: Text(_s.save),
            ),
          ),
      ];

  Widget _count(String label, TextEditingController c, String key) =>
      AdminTextFormField(
        label: label,
        controller: c,
        fieldKey: Key(key),
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        isEs: widget.isEs,
      );

  Widget _hostField() {
    if (widget.staff.isEmpty) {
      return FactRow(
          label: _s.resortHost, value: _d.row.resortHostName ?? _s.unassigned);
    }
    return AdminDropdownFormField<String>(
      label: _s.resortHost,
      fieldKey: const Key('reservation-host'),
      initialValue:
          widget.staff.any((m) => m.staffId == _hostId) ? _hostId : null,
      choices: [
        for (final m in widget.staff) AdminChoice(m.staffId, m.fullName)
      ],
      onChanged: (v) => setState(() => _hostId = v),
      isEs: widget.isEs,
    );
  }
}
