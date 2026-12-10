import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/resort_strings.dart';
import '../../domain/admin_villa.dart';
import '../../domain/catalog_values.dart';
import '../../domain/villa_policy.dart';
import '../components/components.dart';

String _text(num? value) => value == null
    ? ''
    : (value == value.roundToDouble() ? value.toInt().toString() : '$value');

/// Draft of the villa's residence facts, occupancy policy, highlights and
/// hero photo (text as typed; parsed on save).
class VillaResidenceDraft {
  VillaResidenceDraft(AdminVilla? villa)
      : bedrooms = _text(villa?.bedrooms),
        bathrooms = _text(villa?.bathrooms),
        area = _text(villa?.areaSqFt),
        maxAdults = _text(villa?.maxAdults),
        maxInfants = _text(villa?.maxChildrenUnder3),
        highlightsEn = villa?.highlights.en ?? '',
        highlightsEs = villa?.highlights.es ?? '',
        hero = villa?.heroImagePath ?? '';

  String bedrooms;
  String bathrooms;
  String area;
  String maxAdults;
  String maxInfants;
  String highlightsEn;
  String highlightsEs;
  String hero;

  void applyPreset(VillaCategoryPreset preset) {
    bedrooms = '${preset.bedrooms}';
    bathrooms = _text(preset.bathrooms);
    area = '${preset.areaSqFt}';
    maxAdults = '${preset.maxAdults}';
    maxInfants = '${preset.maxChildrenUnder3}';
    highlightsEn = preset.highlights.en;
    highlightsEs = preset.highlights.es;
  }

  /// [base] with these fields parsed (blank = not set).
  AdminVilla applyTo(AdminVilla base) => AdminVilla(
        id: base.id,
        name: base.name,
        category: base.category,
        capacity: base.capacity,
        wifiSsid: base.wifiSsid,
        wifiPassword: base.wifiPassword,
        operationalStatus: base.operationalStatus,
        housekeepingStatus: base.housekeepingStatus,
        maintenanceStatus: base.maintenanceStatus,
        maintenanceNote: base.maintenanceNote,
        isActive: base.isActive,
        pmsRoom: base.pmsRoom,
        bedrooms: int.tryParse(bedrooms.trim()),
        bathrooms: double.tryParse(bathrooms.trim()),
        areaSqFt: int.tryParse(area.trim()),
        maxAdults: int.tryParse(maxAdults.trim()),
        maxChildrenUnder3: int.tryParse(maxInfants.trim()),
        heroImagePath: hero.trim().isEmpty ? null : hero.trim(),
        highlights:
            LocalizedText(en: highlightsEn.trim(), es: highlightsEs.trim()),
      );
}

/// Fields of the residence block: the preset picker, the occupancy policy
/// (main) and the facts, highlights and photo (under "More").
class VillaResidenceFields {
  const VillaResidenceFields({
    required this.draft,
    required this.category,
    required this.onPreset,
    required this.isEs,
  });

  final VillaResidenceDraft draft;
  final String category;
  final ValueChanged<VillaCategoryPreset> onPreset;
  final bool isEs;

  ResortStrings get _s => ResortStrings(isEs);

  Widget preset() => AdminDropdownFormField<String>(
        label: _s.preset,
        info: _s.presetInfo,
        fieldKey: const Key('villa-preset'),
        initialValue: VillaCategoryPreset.of(category)?.code,
        choices: [
          for (final p in VillaCategoryPreset.all) AdminChoice(p.code, p.name)
        ],
        onChanged: (code) {
          if (VillaCategoryPreset.of(code ?? '') case final p?) onPreset(p);
        },
        isEs: isEs,
      );

  List<Widget> occupancy() => [
        _number(_s.maxAdults, 'villa-max-adults', draft.maxAdults,
            (v) => draft.maxAdults = v,
            info: _s.occupancyInfo),
        _number(_s.maxInfants, 'villa-max-infants', draft.maxInfants,
            (v) => draft.maxInfants = v),
      ];

  List<Widget> more() => [
        _number(_s.bedrooms, 'villa-bedrooms', draft.bedrooms,
            (v) => draft.bedrooms = v),
        _number(_s.bathrooms, 'villa-bathrooms', draft.bathrooms,
            (v) => draft.bathrooms = v,
            decimal: true),
        _number(_s.areaSqFt, 'villa-area', draft.area, (v) => draft.area = v),
        _text(_s.highlightsEn, 'villa-highlights-en', draft.highlightsEn,
            (v) => draft.highlightsEn = v),
        _text(_s.highlightsEs, 'villa-highlights-es', draft.highlightsEs,
            (v) => draft.highlightsEs = v),
        AdminTextFormField(
          label: _s.heroPhoto,
          info: _s.heroInfo,
          initialValue: draft.hero,
          fieldKey: const Key('villa-hero'),
          validator: _heroPath,
          onChanged: (v) => draft.hero = v,
          isEs: isEs,
        ),
      ];

  String? _heroPath(String? value) {
    final path = (value ?? '').trim();
    return path.isEmpty || path.startsWith('catalog/') ? null : _s.heroInfo;
  }

  Widget _number(String label, String key, String initial,
          ValueChanged<String> onChanged,
          {String? info, bool decimal = false}) =>
      AdminTextFormField(
        label: label,
        info: info,
        initialValue: initial,
        fieldKey: Key(key),
        keyboardType: TextInputType.numberWithOptions(decimal: decimal),
        inputFormatters: [
          FilteringTextInputFormatter.allow(
              RegExp(decimal ? r'[0-9.]' : r'[0-9]')),
        ],
        validator: (v) =>
            (v ?? '').trim().isEmpty || num.tryParse(v!.trim()) != null
                ? null
                : _s.number,
        onChanged: onChanged,
        isEs: isEs,
      );

  Widget _text(String label, String key, String initial,
          ValueChanged<String> onChanged) =>
      AdminTextFormField(
        label: label,
        initialValue: initial,
        maxLines: 3,
        fieldKey: Key(key),
        validator: AdminValidators.maxLength(2000, isEs),
        onChanged: onChanged,
        isEs: isEs,
      );
}
