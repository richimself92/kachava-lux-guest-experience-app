import 'package:flutter/material.dart';

import '../../core/pms_strings.dart';
import '../../core/theme/kachava_tokens.dart';
import '../../domain/pms.dart';
import '../components/components.dart';

/// "Cloudbeds room" of a villa: "None" plus the rooms of
/// `GET /admin/pms/rooms` ("KAN(1) · Villa Ka'an — Heaven"). If the rooms
/// can't load, the current value stays read-only with a one-line note and
/// the rest of the form still saves.
class VillaPmsRoomField extends StatefulWidget {
  const VillaPmsRoomField({
    super.key,
    required this.loadRooms,
    required this.initial,
    required this.onChanged,
    required this.isEs,
  });

  final Future<List<PmsRoom>> Function() loadRooms;
  final PmsRoom? initial;
  final ValueChanged<PmsRoom?> onChanged;
  final bool isEs;

  @override
  State<VillaPmsRoomField> createState() => _VillaPmsRoomFieldState();
}

class _VillaPmsRoomFieldState extends State<VillaPmsRoomField> {
  static const String _none = '';
  static const Key _key = Key('villa-pms-room');

  List<PmsRoom>? _rooms;
  bool _failed = false;
  late String _selected = widget.initial?.roomId ?? _none;

  PmsStrings get _s => PmsStrings(widget.isEs);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rooms = await widget.loadRooms();
      if (mounted) setState(() => _rooms = rooms);
    } catch (error) {
      debugPrint('Cloudbeds rooms unavailable: $error');
      if (mounted) setState(() => _failed = true);
    }
  }

  /// Loaded rooms, keeping the current link even if Cloudbeds dropped it.
  List<PmsRoom> get _options {
    final rooms = _rooms ?? const <PmsRoom>[];
    final current = widget.initial;
    if (current == null || rooms.any((r) => r.roomId == current.roomId)) {
      return rooms;
    }
    return [current, ...rooms];
  }

  void _select(String? id) {
    _selected = id ?? _none;
    final matches = _options.where((r) => r.roomId == _selected);
    widget.onChanged(matches.isEmpty ? null : matches.first);
  }

  @override
  Widget build(BuildContext context) =>
      _failed ? _readOnly(context) : _dropdown();

  Widget _dropdown() {
    final options =
        _rooms == null ? [if (widget.initial case final room?) room] : _options;
    return KeyedSubtree(
      key: ValueKey('pms-room-${_rooms?.length}'),
      child: AdminDropdownFormField<String>(
        label: _s.cloudbedsRoom,
        info: _s.cloudbedsRoomInfo,
        fieldKey: _key,
        initialValue: _selected,
        choices: [
          AdminChoice(_none, _s.noRoom),
          for (final r in options) AdminChoice(r.roomId, r.label),
        ],
        onChanged: _rooms == null ? null : _select,
        isEs: widget.isEs,
      ),
    );
  }

  Widget _readOnly(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: KachavaTokens.space4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AdminFieldLabel(_s.cloudbedsRoom, info: _s.cloudbedsRoomInfo),
          const SizedBox(height: KachavaTokens.space1),
          Text(widget.initial?.label ?? _s.noRoom,
              key: _key, style: text.bodyMedium),
          Text(_s.roomsUnavailable,
              key: const Key('villa-pms-room-note'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.bodySmall?.copyWith(color: KachavaTokens.muted)),
        ],
      ),
    );
  }
}
