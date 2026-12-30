import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../application/image_upload_deps.dart';
import '../../application/list_query_store.dart';
import '../../application/resort_settings_controller.dart';
import '../../core/reservation_source_strings.dart';
import '../../core/admin_list_strings.dart';
import '../../core/pms_strings.dart';
import '../../core/portal_strings.dart';
import '../../core/resort_strings.dart';
import '../../core/resort_time.dart';
import '../../core/staff_strings.dart';
import '../../core/theme/kachava_tokens.dart';
import '../../core/time_zone_catalog.dart';
import '../../domain/admin_catalog_repositories.dart';
import '../../domain/admin_settings.dart';
import '../../domain/staff_member.dart';
import '../components/components.dart';
import 'settings_airports.dart';
import 'settings_checkin.dart';
import 'settings_cloudbeds.dart';
import '../services/source_inclusions_matrix.dart';
import 'settings_portal.dart';
import 'settings_time_field.dart';
import 'staff_tab.dart';

/// Settings (top bar gear), in two tabs:
/// - General: check-in/out times, office hours, time zone, airports, the trip alert lead
///   time and the digital check-in options, in one form with one Save. Unset values show "Not set";
///   nothing is pre-filled.
/// - Staff: the roster that feeds every owner picker ([StaffTab]).
/// - Cloudbeds: auto-sync and the last sync ([SettingsCloudbedsSection]).
/// - Guest portal: the guest Home content ([SettingsPortalTab]).
/// - Source inclusions (HOST_ADMIN): what each reservation source includes
///   ([SourceInclusionsMatrix], ADR-015).
class SettingsWorkspace extends StatefulWidget {
  const SettingsWorkspace({
    super.key,
    required this.settings,
    required this.timeZones,
    required this.isEs,
    this.staff,
    this.onStaffChanged,
    this.photoUploads,
    this.queries,
    this.zoneResolver,
    this.loadServiceOptions,
    this.inclusions,
  });

  final ResortSettingsController settings;
  final TimeZoneCatalog timeZones;
  final bool isEs;

  /// The staff roster; `null` shows one error line in the Staff tab.
  final StaffRosterRepository? staff;

  /// Runs after a roster change (reload the owner pickers).
  final VoidCallback? onStaffChanged;

  /// Staff profile photo uploads; `null` hides the photo field.
  final ImageUploadDeps? photoUploads;
  final ListQueryStore? queries;

  /// Resort time of the last Cloudbeds sync (platform resolver by default).
  final ZoneOffsetResolver? zoneResolver;

  /// Catalog services a featured slide can open (Guest portal tab).
  final Future<List<ServiceOption>> Function()? loadServiceOptions;

  /// The catalog behind the Source inclusions tab; `null` hides the tab
  /// (only HOST_ADMIN edits what each reservation source includes).
  final ServiceCatalogRepository? inclusions;

  @override
  State<SettingsWorkspace> createState() => _SettingsWorkspaceState();
}

class _SettingsWorkspaceState extends State<SettingsWorkspace>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs =
      TabController(length: widget.inclusions == null ? 4 : 5, vsync: this)
        ..addListener(_onTab);

  void _onTab() {
    if (!_tabs.indexIsChanging) setState(() {});
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = StaffStrings(widget.isEs);
    return Container(
      key: const Key('workspace-admin-settings'),
      color: KachavaTokens.paper,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TabBar(
            controller: _tabs,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: KachavaTokens.ink,
            unselectedLabelColor: KachavaTokens.muted,
            indicatorColor: KachavaTokens.brand,
            dividerColor: KachavaTokens.line,
            tabs: [
              Tab(key: const Key('settings-tab-general'), text: s.general),
              Tab(key: const Key('settings-tab-staff'), text: s.staff),
              Tab(
                  key: const Key('settings-tab-cloudbeds'),
                  text: PmsStrings(widget.isEs).cloudbeds),
              Tab(
                  key: const Key('settings-tab-portal'),
                  text: PortalStrings(widget.isEs).guestPortal),
              if (widget.inclusions != null)
                Tab(
                    key: const Key('settings-tab-inclusions'),
                    text: ReservationSourceStrings(widget.isEs).matrix),
            ],
          ),
          Expanded(
              child: switch (_tabs.index) {
            0 => _general(),
            1 => _staff(s),
            2 => _cloudbeds(),
            3 => _portal(),
            _ => SourceInclusionsMatrix(
                repository: widget.inclusions!, isEs: widget.isEs),
          }),
        ],
      ),
    );
  }

  Widget _staff(StaffStrings s) {
    final roster = widget.staff;
    if (roster == null) {
      return Align(
        alignment: Alignment.topLeft,
        child: AdminStateLine(
            key: const Key('staff-not-connected'),
            message: s.notConnected,
            isError: true),
      );
    }
    return StaffTab(
      repository: roster,
      onChanged: widget.onStaffChanged ?? () {},
      photoUploads: widget.photoUploads,
      queries: widget.queries,
      isEs: widget.isEs,
    );
  }

  Widget _cloudbeds() => SettingsCloudbedsSection(
        settings: widget.settings,
        resortTime: ResortTime(
            timeZone: widget.settings.settings?.timeZone,
            resolver: widget.zoneResolver ?? createZoneOffsetResolver()),
        isEs: widget.isEs,
      );

  Widget _general() => _whenLoaded((settings) => _SettingsForm(
        key: ObjectKey(settings.settings),
        initial: settings.settings!,
        controller: settings,
        zones: widget.timeZones.zones(),
        isEs: widget.isEs,
      ));

  Widget _portal() => _whenLoaded((settings) => SettingsPortalTab(
        key: ObjectKey(settings.settings),
        controller: settings,
        isEs: widget.isEs,
        loadServiceOptions: widget.loadServiceOptions,
      ));

  /// Loading bar, one error line with Retry, or [ready] once settings load.
  Widget _whenLoaded(Widget Function(ResortSettingsController) ready) {
    final settings = widget.settings;
    final isEs = widget.isEs;
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => Container(
        alignment: Alignment.topLeft,
        child: switch (settings.status) {
          ResortSettingsStatus.loading =>
            const LinearProgressIndicator(key: Key('settings-loading')),
          ResortSettingsStatus.error => AdminStateLine(
              key: const Key('settings-error'),
              message: AdminListStrings(isEs).loadError,
              actionLabel: AdminListStrings(isEs).retry,
              onAction: settings.load,
              isError: true,
            ),
          ResortSettingsStatus.ready => ready(settings),
        },
      ),
    );
  }
}

class _SettingsForm extends StatefulWidget {
  const _SettingsForm({
    super.key,
    required this.initial,
    required this.controller,
    required this.zones,
    required this.isEs,
  });

  final AdminSettings initial;
  final ResortSettingsController controller;
  final List<String> zones;
  final bool isEs;

  @override
  State<_SettingsForm> createState() => _SettingsFormState();
}

class _SettingsFormState extends State<_SettingsForm> {
  final _formKey = GlobalKey<FormState>();
  late final _checkIn = TextEditingController(text: widget.initial.checkInTime);
  late final _checkOut =
      TextEditingController(text: widget.initial.checkOutTime);
  late final _officeStart =
      TextEditingController(text: widget.initial.officeHours?.start);
  late final _officeEnd =
      TextEditingController(text: widget.initial.officeHours?.end);
  late final _alertLead = TextEditingController(
      text: widget.initial.transportAlertLeadHours?.toString());
  late final _zone = TextEditingController(text: widget.initial.timeZone);
  late List<AirportSetting> _airports = widget.initial.airports;
  late GuestCheckInOptions _guestCheckIn = widget.initial.checkIn;
  String? _zoneError;
  bool _saving = false;

  ResortStrings get _s => ResortStrings(widget.isEs);

  /// The browser list, plus the saved zone if the browser lacks it.
  late final List<String> _zones = {
    ...widget.zones,
    if (widget.initial.timeZone case final z?) z,
  }.toList()
    ..sort();

  @override
  void dispose() {
    for (final c in [
      _checkIn,
      _checkOut,
      _officeStart,
      _officeEnd,
      _alertLead,
      _zone,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _validateOfficeStart(String? value) =>
      _validateOffice(value!, other: _officeEnd);

  /// Both times; or none, on a server that sent none.
  String? _validateOffice(String value,
      {required TextEditingController other}) {
    final ok = value.isNotEmpty ||
        (other.text.trim().isEmpty && widget.initial.officeHours == null);
    return ok ? null : _s.timeFormat;
  }

  String? _validateOfficeEnd(String? value) {
    final start = _officeStart.text.trim();
    if (value!.isNotEmpty && start.isNotEmpty && value.compareTo(start) <= 0) {
      return _s.afterOpening;
    }
    return _validateOffice(value, other: _officeStart);
  }

  String? _validateLead(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return null;
    final hours = int.tryParse(text);
    return hours == null || hours < 1 || hours > 168
        ? _s.hoursRange(1, 168)
        : null;
  }

  /// `null` when empty (clears it); the typed text must be a listed zone.
  bool _zoneIsValid() {
    final text = _zone.text.trim();
    final ok = text.isEmpty || _zones.contains(text);
    setState(() => _zoneError = ok ? null : _s.pickListedZone);
    return ok;
  }

  AdminSettings _collect() {
    String? orNull(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();
    return AdminSettings(
      checkInTime: orNull(_checkIn),
      checkOutTime: orNull(_checkOut),
      timeZone: orNull(_zone),
      airports: _airports,
      transportAlertLeadHours: int.tryParse(_alertLead.text.trim()),
      checkIn: _guestCheckIn,
      officeHours: _officeHours(),
    );
  }

  OfficeHours? _officeHours() {
    final start = _officeStart.text.trim();
    final end = _officeEnd.text.trim();
    if (start.isEmpty || end.isEmpty) return null;
    return OfficeHours(start: start, end: end);
  }

  Future<void> _save() async {
    final formOk = _formKey.currentState!.validate();
    if (!_zoneIsValid() || !formOk) return;
    setState(() => _saving = true);
    try {
      await widget.controller.save(_collect());
      if (mounted) showAdminToast(context, _s.settingsSaved);
    } catch (_) {
      if (!mounted) return;
      showAdminToast(context, _s.saveFailed,
          isError: true, onRetry: _save, isEs: widget.isEs);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: ListView(
        key: const Key('settings-form'),
        padding: const EdgeInsets.all(KachavaTokens.space6),
        children: [
          _header(),
          const SizedBox(height: KachavaTokens.space4),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _fields(),
                const SizedBox(height: KachavaTokens.space4),
                SettingsAirportsSection(
                  airports: _airports,
                  onChanged: (next) => setState(() => _airports = next),
                  isEs: widget.isEs,
                ),
                const SizedBox(height: KachavaTokens.space6),
                SettingsCheckInSection(
                  initial: _guestCheckIn,
                  onChanged: (next) => _guestCheckIn = next,
                  isEs: widget.isEs,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _header() => Row(children: [
        Expanded(
          child: Text(_s.settings,
              style: Theme.of(context).textTheme.headlineSmall),
        ),
        FilledButton(
          key: const Key('settings-save'),
          onPressed: _saving ? null : _save,
          child: _saving
              ? Row(mainAxisSize: MainAxisSize.min, children: [
                  const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2)),
                  const SizedBox(width: KachavaTokens.space2),
                  Text(_s.save),
                ])
              : Text(_s.save),
        ),
      ]);

  Widget _fields() => LayoutBuilder(builder: (context, constraints) {
        final wide = constraints.maxWidth >= 600;
        Widget sized(double width, Widget child) =>
            SizedBox(width: wide ? width : constraints.maxWidth, child: child);
        return Wrap(spacing: KachavaTokens.space4, children: [
          sized(160, _timeField(_s.checkIn, _checkIn, 'settings-check-in')),
          sized(160, _timeField(_s.checkOut, _checkOut, 'settings-check-out')),
          sized(360, _zoneField(wide ? 360 : constraints.maxWidth)),
          sized(160, _leadField()),
          sized(
              160,
              _timeField(_s.officeOpens, _officeStart, 'settings-office-start',
                  info: _s.officeHoursInfo, validator: _validateOfficeStart)),
          sized(
              160,
              _timeField(_s.officeCloses, _officeEnd, 'settings-office-end',
                  validator: _validateOfficeEnd)),
        ]);
      });

  Widget _timeField(String label, TextEditingController c, String key,
          {String? info, FormFieldValidator<String>? validator}) =>
      SettingsTimeField(
          label: label,
          info: info,
          controller: c,
          keyName: key,
          validator: validator,
          isEs: widget.isEs);

  Widget _leadField() => AdminTextFormField(
        label: _s.alertLead,
        info: _s.alertLeadInfo,
        controller: _alertLead,
        fieldKey: const Key('settings-alert-lead'),
        hintText: _s.notSet,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        validator: _validateLead,
        isEs: widget.isEs,
      );

  /// Searchable IANA dropdown: typing filters the browser's zone list.
  Widget _zoneField(double width) => Padding(
        padding: const EdgeInsets.only(bottom: KachavaTokens.space4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AdminFieldLabel(_s.timeZone),
            const SizedBox(height: KachavaTokens.space1),
            Semantics(
              label: _s.timeZone,
              child: DropdownMenu<String>(
                key: const Key('settings-time-zone'),
                controller: _zone,
                width: width,
                menuHeight: 320,
                enableFilter: true,
                requestFocusOnTap: true,
                hintText: _s.notSet,
                errorText: _zoneError,
                initialSelection: widget.initial.timeZone,
                inputDecorationTheme: const InputDecorationTheme(isDense: true),
                onSelected: (_) => setState(() => _zoneError = null),
                dropdownMenuEntries: [
                  for (final z in _zones)
                    DropdownMenuEntry<String>(value: z, label: z),
                ],
              ),
            ),
          ],
        ),
      );
}
