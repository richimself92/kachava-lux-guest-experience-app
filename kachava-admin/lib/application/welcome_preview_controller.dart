import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/welcome_email.dart';

/// Live preview of a [WelcomeDraft]: edits are debounced and only the answer
/// to the latest draft is ever shown.
class WelcomePreviewController extends ChangeNotifier {
  WelcomePreviewController({
    required this.port,
    required this.stayId,
    required WelcomeDraft draft,
  }) : _draft = draft;

  static const Duration debounce = Duration(milliseconds: 300);

  final WelcomeEmailPort port;
  final String stayId;

  WelcomeDraft _draft;
  WelcomePreview? _last;
  WelcomePreview? _rendered;
  bool _disposed = false;
  bool _loading = true;
  bool _failed = false;
  Timer? _timer;
  int _request = 0;

  WelcomeDraft get draft => _draft;
  bool get failed => _failed;

  /// The last answer, possibly of an earlier draft (address, channel).
  WelcomePreview? get last => _last;

  /// Whether the email on screen finished loading: staff only send what
  /// they saw (an OTA message is plain text, always on screen).
  bool get seen {
    final shown = current;
    return shown != null && (shown.isOta || identical(shown, _rendered));
  }

  /// The browser finished showing [preview].
  void markRendered(WelcomePreview preview) {
    if (_disposed || identical(preview, _rendered)) return;
    _rendered = preview;
    notifyListeners();
  }

  /// What the current [draft] looks like; `null` while loading or failed.
  WelcomePreview? get current => _loading || _failed ? null : _last;

  void edit(WelcomeDraft next) {
    _draft = next;
    _startLoading();
    _timer = Timer(debounce, _fetch);
  }

  Future<void> load() {
    _startLoading();
    return _fetch();
  }

  /// Any answer still on its way is for an older draft from now on.
  void _startLoading() {
    _timer?.cancel();
    _request++;
    _loading = true;
    _failed = false;
    notifyListeners();
  }

  Future<void> _fetch() async {
    final request = _request;
    WelcomePreview? preview;
    try {
      preview = await port.previewWelcomeEmail(stayId, _draft);
    } catch (error) {
      debugPrint('Welcome email preview failed: ${error.runtimeType}');
    }
    if (request != _request) return;
    _last = preview ?? _last;
    _adoptLanguage(preview);
    _failed = preview == null;
    _loading = false;
    notifyListeners();
  }

  /// The server chose the language: it is now the one staff confirm.
  void _adoptLanguage(WelcomePreview? preview) {
    if (preview == null || _draft.language != null) return;
    _draft = _draft.withLanguage(preview.language == 'es' ? 'es' : 'en');
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _request++;
    super.dispose();
  }
}
