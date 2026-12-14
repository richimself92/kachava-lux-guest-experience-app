/// Extra questions a service asks guests when booking (backend
/// `domain/catalog/service-questions.ts`). The editor keeps each question as
/// plain JSON; [ServiceQuestionRules.wire] cleans it for the server.
enum QuestionType {
  yesNo('YES_NO'),
  choice('CHOICE'),
  multiChoice('MULTI_CHOICE'),
  number('NUMBER'),
  text('TEXT');

  const QuestionType(this.wire);
  final String wire;

  bool get hasOptions => this == choice || this == multiChoice;

  static QuestionType parse(Object? raw) =>
      values.firstWhere((t) => t.wire == raw, orElse: () => text);
}

abstract final class ServiceQuestionRules {
  /// Lowercase letters, digits and `_`, starting with a letter.
  static final RegExp id = RegExp(r'^[a-z][a-z0-9_]{0,39}$');

  static const int maxQuestions = 20;

  /// A blank question for the editor.
  static Map<String, dynamic> blank() => {
        'id': '',
        'label': {'en': '', 'es': ''},
        'type': QuestionType.yesNo.wire,
        'options': <Map<String, dynamic>>[],
        'perGuest': false,
        'required': true,
        'showIf': {'questionId': '', 'equals': ''},
      };

  static Map<String, String> _text(Object? raw) {
    final map = raw is Map ? raw : const {};
    return {
      'en': '${map['en'] ?? ''}'.trim(),
      'es': '${map['es'] ?? ''}'.trim()
    };
  }

  /// Helper text, or null when both languages are blank.
  static Map<String, String>? _help(Object? raw) {
    final text = _text(raw);
    return text['en']!.isEmpty && text['es']!.isEmpty ? null : text;
  }

  static int? _int(Object? raw) =>
      raw is num ? raw.toInt() : int.tryParse('${raw ?? ''}'.trim());

  /// The server body of one edited question: options only for choice
  /// types, `showIf` null when no question is picked.
  static Map<String, dynamic> wire(Map<String, dynamic> q) {
    final type = QuestionType.parse(q['type']);
    final showIf = q['showIf'] is Map ? q['showIf'] as Map : const {};
    final parent = '${showIf['questionId'] ?? ''}'.trim();
    return {
      'id': '${q['id'] ?? ''}'.trim(),
      'label': _text(q['label']),
      'type': type.wire,
      'options': !type.hasOptions
          ? const []
          : [
              for (final o in (q['options'] as List? ?? const []))
                if (o is Map)
                  {
                    'id': '${o['id'] ?? ''}'.trim(),
                    'label': _text(o['label']),
                    'minVillaBedrooms': _int(o['minVillaBedrooms']),
                    'help': _help(o['help']),
                  }
            ],
      'perGuest': q['perGuest'] == true,
      'help': _help(q['help']),
      'required': q['required'] == true,
      'showIf': parent.isEmpty
          ? null
          : {
              'questionId': parent,
              'equals': '${showIf['equals'] ?? ''}'.trim()
            },
    };
  }
}
