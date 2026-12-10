import 'dart:async';

import 'package:http/http.dart' as http;

import '../core/platform/photo_picker.dart';
import '../domain/json_read.dart';
import 'guest_api.dart';

/// Signed direct-to-Storage upload returned by `upload-url`.
class UploadTicket {
  const UploadTicket({
    required this.uploadUrl,
    required this.method,
    required this.headers,
    required this.storagePath,
    required this.maxBytes,
  });

  /// Null when the server ticket is incomplete (nothing is guessed).
  static UploadTicket? fromJson(Json json) {
    final method = asString(json['method']).toUpperCase();
    final uploadUrl = asString(json['uploadUrl']);
    final storagePath = asString(json['storagePath']);
    final maxBytes = asInt(json['maxBytes']);
    if (uploadUrl.isEmpty || storagePath.isEmpty || maxBytes == null) {
      return null;
    }
    if (method != 'PUT' && method != 'POST') return null;
    return UploadTicket(
      uploadUrl: uploadUrl,
      method: method,
      headers: {
        for (final e in asJson(json['headers']).entries) e.key: '${e.value}'
      },
      storagePath: storagePath,
      maxBytes: maxBytes,
    );
  }

  final String uploadUrl;
  final String method;
  final Map<String, String> headers;
  final String storagePath;
  final int maxBytes;
}

/// Sends a photo straight to Cloud Storage exactly as signed: the ticket's
/// method and headers. Returns the stored path only after a 2xx.
class SignedUploader {
  const SignedUploader(this._client, this.timeout);

  final http.Client _client;
  final Duration timeout;

  Future<ApiResult<String>> put(UploadTicket ticket, PickedPhoto photo) async {
    try {
      final request = http.Request(ticket.method, Uri.parse(ticket.uploadUrl))
        ..headers.addAll(ticket.headers)
        ..bodyBytes = photo.bytes;
      final response = await _client.send(request).timeout(timeout);
      await response.stream.drain<void>();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        return const ApiFailed(FailureKind.unreachable);
      }
      return ApiOk(ticket.storagePath);
    } on TimeoutException {
      return const ApiFailed(FailureKind.unreachable);
    } on http.ClientException {
      return const ApiFailed(FailureKind.unreachable);
    }
  }
}
