import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/reservation_source_strings.dart';
import '../../core/theme/kachava_tokens.dart';
import '../../domain/admin_catalog_repositories.dart';
import '../../domain/admin_service.dart';
import '../../domain/list_query.dart';
import '../components/components.dart';

/// Settings › Source inclusions (ADR-015, HOST_ADMIN): one row per service,
/// one column per reservation source, the units that source includes
/// (0 = an extra charge). The same `packageInclusions` the service editor
/// writes; Save patches only the services that changed.
class SourceInclusionsMatrix extends StatefulWidget {
  const SourceInclusionsMatrix({
    super.key,
    required this.repository,
    required this.isEs,
  });

  final ServiceCatalogRepository repository;
  final bool isEs;

  static const double cellWidth = 88;

  @override
  State<SourceInclusionsMatrix> createState() => _SourceInclusionsMatrixState();
}

class _SourceInclusionsMatrixState extends State<SourceInclusionsMatrix> {
  List<AdminService>? _services;
  final Map<String, List<PackageInclusion>> _edited = {};
  final Map<String, TextEditingController> _cells = {};
  bool _failed = false;
  bool _saving = false;

  ReservationSourceStrings get _s => ReservationSourceStrings(widget.isEs);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _cells.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final page = await widget.repository.list(const ListQuery(pageSize: 100));
      if (!mounted) return;
      setState(() {
        _services = page.items;
        _edited.clear();
        for (final c in _cells.values) {
          c.dispose();
        }
        _cells.clear();
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  List<PackageInclusion> _current(AdminService s) =>
      _edited[s.id] ?? s.packageInclusions;

  void _changed(AdminService s, ReservationSource source, String text) {
    final quantity = int.tryParse(text.trim()) ?? 0;
    _edited[s.id] =
        PackageInclusion.withSourceQuantity(_current(s), source, quantity);
  }

  static String _json(List<PackageInclusion> list) =>
      [for (final i in list) i.toJson()].toString();

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    setState(() => _saving = true);
    try {
      for (final s in _services ?? const <AdminService>[]) {
        final edited = _edited[s.id];
        if (edited == null || _json(edited) == _json(s.packageInclusions)) {
          continue;
        }
        await widget.repository.update(AdminService.fromJson({
          ...s.toDraftJson(),
          'packageInclusions': [for (final i in edited) i.toJson()],
        }));
      }
      showAdminToastOn(messenger, _s.saved);
      await _load();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final services = _services;
    return ListView(
      key: const Key('source-inclusions-matrix'),
      padding: const EdgeInsets.all(KachavaTokens.space6),
      children: [
        Row(children: [
          Expanded(
              child: Text(_s.matrix,
                  style: Theme.of(context).textTheme.titleMedium)),
          InfoTooltip(_s.matrixInfo),
        ]),
        const SizedBox(height: KachavaTokens.space4),
        if (_failed)
          AdminStateLine(message: _s.noServices, isError: true)
        else if (services == null)
          const LinearProgressIndicator()
        else if (services.isEmpty)
          AdminStateLine(message: _s.noServices)
        else ...[
          _header(),
          for (final s in services) _row(s),
          const SizedBox(height: KachavaTokens.space4),
          _saveButton(),
        ],
      ],
    );
  }

  Widget _header() => Row(children: [
        Expanded(child: Text(_s.service)),
        for (final source in ReservationSource.values)
          SizedBox(
              width: SourceInclusionsMatrix.cellWidth,
              child: Text(_s.column(source), textAlign: TextAlign.center)),
      ]);

  Widget _row(AdminService s) => Padding(
        padding: const EdgeInsets.symmetric(vertical: KachavaTokens.space2),
        child: Row(children: [
          Expanded(child: _name(s)),
          for (final source in ReservationSource.values) _cell(s, source),
        ]),
      );

  Widget _name(AdminService s) {
    final list = s.packageInclusions;
    final hints = [
      if (list.any((i) => i.perNight)) _s.perNightShort,
      if (list.any((i) => (i.choiceGroup ?? '').isNotEmpty)) _s.choice,
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(s.name.of(isEs: widget.isEs)),
      for (final hint in hints)
        Text(hint,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: KachavaTokens.muted)),
    ]);
  }

  TextEditingController _controller(AdminService s, ReservationSource source) =>
      _cells.putIfAbsent(
          '${s.id}|${source.wire}',
          () => TextEditingController(
              text:
                  '${PackageInclusion.quantityFor(s.packageInclusions, source)}'));

  Widget _cell(AdminService s, ReservationSource source) => SizedBox(
        width: SourceInclusionsMatrix.cellWidth,
        child: Padding(
          padding:
              const EdgeInsets.symmetric(horizontal: KachavaTokens.space2),
          child: TextFormField(
            key: Key('matrix-${s.id}-${source.wire}'),
            controller: _controller(s, source),
            textAlign: TextAlign.center,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(isDense: true),
            onChanged: (v) => _changed(s, source, v),
          ),
        ),
      );

  Widget _saveButton() => Align(
        alignment: Alignment.centerRight,
        child: OutlinedButton(
          key: const Key('matrix-save'),
          onPressed: _saving ? null : _save,
          child: Text(MaterialLocalizations.of(context).saveButtonLabel),
        ),
      );
}
