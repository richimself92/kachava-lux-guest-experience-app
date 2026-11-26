import '../domain/json_read.dart';
import '../domain/list_query.dart';
import '../domain/paged_result.dart';
import '../domain/pms.dart';
import '../domain/reservation.dart';
import 'admin_api_client.dart';
import 'admin_http_resource.dart';

/// `/admin/pms`: Cloudbeds sync, the "To assign" inbox and villa
/// assignment (`docs/cloudbeds-sync/PLAN.md`). No fallback data: every
/// failure surfaces.
class HttpPmsRepository implements PmsRepository {
  HttpPmsRepository(this._client);

  static const String _path = '/pms';

  final AdminApiClient _client;

  /// 503: no API key; 502: Cloudbeds failed (server message).
  @override
  Future<PmsSyncSummary> sync() =>
      _cloudbeds(() async => PmsSyncSummary.fromJson(
          unwrapRecord(await _client.postJson('$_path/sync', const {}))));

  @override
  Future<List<PmsRoom>> rooms() => _cloudbeds(() async {
        final raw = await _client.getJson('$_path/rooms');
        return [
          for (final json in JsonRead.objects(raw, 'data'))
            if (PmsRoom.tryParse(json) case final room?) room
        ];
      });

  /// Calls that reach Cloudbeds: 503 no API key, 502 Cloudbeds failed.
  static Future<T> _cloudbeds<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on AdminApiException catch (error) {
      throw switch (error.statusCode) {
        503 => const PmsNotConfiguredException(),
        502 => PmsSyncFailedException(error.serverMessage),
        _ => error,
      };
    }
  }

  @override
  Future<PagedResult<PmsReservation>> pending(ListQuery query) async {
    final params = {
      'inboxStatus': PmsReservation.pending,
      ...query.toQueryParameters(),
    };
    final qs = Uri(queryParameters: params).query;
    return PagedResult.fromEnvelope(
        await _client.getJson('$_path/reservations?$qs'),
        PmsReservation.fromJson);
  }

  /// Answers like `POST /admin/stays`: `{ stay: {stayId, ...} }`.
  @override
  Future<String> assign(String reservationId, String villaId) async {
    final Map<String, dynamic> record;
    try {
      record = unwrapRecord(await _client.postJson(
          '$_path/reservations/${Uri.encodeComponent(reservationId)}/assign',
          {'villaId': villaId}));
    } on AdminApiException catch (error) {
      throw _refusal(error) ?? error;
    }
    final stay = record['stay'];
    final id = stay is Map ? '${stay['stayId'] ?? ''}' : '';
    if (id.isEmpty) throw const FormatException('Assigned stay without id.');
    return id;
  }

  /// 409 (overlap, already linked) / 422 keep the server text inline.
  static Exception? _refusal(AdminApiException error) {
    final message = error.serverMessage;
    return switch (error.statusCode) {
      409 ||
      422 when message.isNotEmpty =>
        ReservationRejectedException(message),
      409 => const VillaUnavailableException(),
      _ => null,
    };
  }
}
