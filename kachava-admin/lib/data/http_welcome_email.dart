import '../domain/welcome_email.dart';
import 'admin_api_client.dart';
import 'admin_http_resource.dart';

/// `/admin/stays/:id/welcome-email/{preview,send,mark}` and
/// `/admin/welcome-emails` (ADR-016).
class HttpWelcomeEmail implements WelcomeEmailPort {
  const HttpWelcomeEmail(this._client);

  /// The server gives the mail service up to ~30 s.
  static const Duration sendTimeout = Duration(seconds: 60);

  final AdminApiClient _client;

  static String _path(String stayId, String action) =>
      '/stays/${Uri.encodeComponent(stayId)}/welcome-email/$action';

  @override
  Future<WelcomePreview> previewWelcomeEmail(
          String stayId, WelcomeDraft draft) async =>
      WelcomePreview.fromJson(unwrapRecord(
          await _client.postJson(_path(stayId, 'preview'), draft.toJson())));

  @override
  Future<WelcomeEmailRecord> sendWelcomeEmail(String stayId, WelcomeDraft draft,
      {required String to, bool resend = false}) async {
    final body = {...draft.toJson(), 'to': to, if (resend) 'resend': true}
      ..remove('otaLetter');
    try {
      final record = WelcomeEmailRecord.tryParse(unwrapRecord(
          await _client.postJsonOnce(_path(stayId, 'send'), body,
              timeout: sendTimeout))['welcomeEmail']);
      if (record?.status == WelcomeEmailStatus.sent) return record!;
    } on AdminRequestNotSentException {
      throw const WelcomeSendException(WelcomeSendFailure.notSent);
    } on AdminApiException catch (error) {
      throw WelcomeSendException(_failureOf(error));
    } catch (_) {
      // No answer, or one we cannot read: it may have been sent.
    }
    throw const WelcomeSendException(WelcomeSendFailure.unconfirmed);
  }

  @override
  Future<WelcomeMark?> markWelcome(String stayId, WelcomeMarkKind? kind) async {
    final answer = unwrapRecord(await _client
        .postJson(_path(stayId, 'mark'), {'mark': kind?.wire ?? 'REOPEN'}));
    return WelcomeMark.tryParse(answer['welcomeMark']);
  }

  @override
  Future<WelcomeQueue> welcomeQueue() async => WelcomeQueue.fromJson(
      unwrapRecord(await _client.getJson('/welcome-emails')));

  /// 502 and 503 mean "nothing sent" only when our API wrote them: the
  /// hosting layer, or a busy database after the send, uses them too.
  static WelcomeSendFailure _failureOf(AdminApiException error) {
    final reason = error.serverMessage;
    return switch (error.statusCode) {
      409 => WelcomeSendFailure.conflict,
      422 => WelcomeSendFailure.blocked,
      502 when reason.isNotEmpty => WelcomeSendFailure.rejected,
      503 when reason.isNotEmpty && !reason.contains('busy') =>
        WelcomeSendFailure.notConfigured,
      >= 500 => WelcomeSendFailure.unconfirmed,
      _ => WelcomeSendFailure.notSent,
    };
  }
}
