import 'package:flutter/material.dart';

import '../../../core/reservation_source_strings.dart';
import '../../../domain/stay_package.dart';
import '../../components/components.dart';

/// Reservation source picker (ADR-015): the source, then the OTA channel or
/// the agency name when that source needs one. Keys: `<keyPrefix>`,
/// `<keyPrefix>-ota-channel`, `<keyPrefix>-agency`.
class StaySourceFields extends StatefulWidget {
  const StaySourceFields({
    super.key,
    required this.initial,
    required this.keyPrefix,
    required this.onChanged,
    required this.isEs,
  });

  final StaySource initial;
  final String keyPrefix;
  final ValueChanged<StaySource> onChanged;
  final bool isEs;

  @override
  State<StaySourceFields> createState() => _StaySourceFieldsState();
}

class _StaySourceFieldsState extends State<StaySourceFields> {
  late StaySource _value = widget.initial;

  ReservationSourceStrings get _s => ReservationSourceStrings(widget.isEs);

  void _set({ReservationSource? source, OtaChannel? channel, String? agency}) {
    setState(() => _value = StaySource(
          source: source ?? _value.source,
          otaChannel: channel ?? _value.otaChannel,
          agencyName: agency ?? _value.agencyName,
          needsReview: _value.needsReview,
          setByStaff: true,
        ));
    widget.onChanged(_value);
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminDropdownFormField<ReservationSource>(
            label: _s.source,
            info: _s.info,
            fieldKey: Key(widget.keyPrefix),
            initialValue: _value.source,
            choices: [
              for (final s in ReservationSource.values)
                AdminChoice(s, _s.label(s))
            ],
            onChanged: (v) => _set(source: v),
            isEs: widget.isEs,
          ),
          if (_value.source == ReservationSource.ota) _channel(),
          if (_value.source == ReservationSource.marketingAgency) _agency(),
        ],
      );

  Widget _channel() => AdminDropdownFormField<OtaChannel>(
        label: _s.otaChannel,
        fieldKey: Key('${widget.keyPrefix}-ota-channel'),
        initialValue: _value.otaChannel ?? OtaChannel.otherOta,
        choices: [
          for (final c in OtaChannel.values) AdminChoice(c, _s.channel(c))
        ],
        onChanged: (v) => _set(channel: v),
        isEs: widget.isEs,
      );

  Widget _agency() => AdminTextFormField(
        label: _s.agencyName,
        initialValue: _value.agencyName ?? '',
        fieldKey: Key('${widget.keyPrefix}-agency'),
        onChanged: (v) => _set(agency: v),
        isEs: widget.isEs,
      );
}
