import 'catalog.dart';
import 'json_read.dart';

/// Extra questions a service asks when booked (golf club rental, the bedroom
/// for a pillow...). Configured in the Command Center; answers are sent in
/// the booking's `metadata.answers` / `metadata.guestAnswers`.
enum QuestionType {
  yesNo,
  choice,
  multiChoice,
  number,
  text;

  static QuestionType parse(String raw) => switch (raw) {
        'YES_NO' => yesNo,
        'CHOICE' => choice,
        'MULTI_CHOICE' => multiChoice,
        'NUMBER' => number,
        _ => text,
      };
}

class QuestionOption {
  const QuestionOption(this.id, this.label,
      {this.minVillaBedrooms, this.help = LocalizedText.empty});

  final String id;
  final LocalizedText label;

  /// One explanatory line under the option.
  final LocalizedText help;

  /// Offered only in villas with at least this many bedrooms.
  final int? minVillaBedrooms;
}

class ServiceQuestion {
  const ServiceQuestion({
    required this.id,
    required this.label,
    required this.type,
    this.options = const [],
    this.perGuest = false,
    this.required = false,
    this.showIfId,
    this.showIfEquals,
    this.help = LocalizedText.empty,
  });

  factory ServiceQuestion.fromJson(Json json) {
    final showIf = asJson(json['showIf']);
    return ServiceQuestion(
      id: asString(json['id']),
      label: LocalizedText.fromJson(json['label']),
      type: QuestionType.parse(asString(json['type'])),
      options: [
        for (final o in asJsonList(json['options']))
          QuestionOption(asString(o['id']), LocalizedText.fromJson(o['label']),
              minVillaBedrooms: asInt(o['minVillaBedrooms']),
              help: LocalizedText.fromJson(o['help'])),
      ],
      perGuest: json['perGuest'] == true,
      required: json['required'] == true,
      showIfId: asStringOrNull(showIf['questionId']),
      showIfEquals: asStringOrNull(showIf['equals']),
      help: LocalizedText.fromJson(json['help']),
    );
  }

  final String id;
  final LocalizedText label;
  final QuestionType type;
  final List<QuestionOption> options;
  final bool perGuest;
  final bool required;
  final String? showIfId;
  final String? showIfEquals;

  /// Helper text under the question.
  final LocalizedText help;
}

typedef Answers = Map<String, Object?>;

List<ServiceQuestion> bookingQuestions(List<ServiceQuestion> all) =>
    all.where((q) => !q.perGuest).toList();

List<ServiceQuestion> guestQuestions(List<ServiceQuestion> all) =>
    all.where((q) => q.perGuest).toList();

/// The questions to show given the answers in scope (booking + this guest).
List<ServiceQuestion> visibleQuestions(
        List<ServiceQuestion> questions, Answers scope) =>
    questions
        .where((q) =>
            q.showIfId == null || '${scope[q.showIfId]}' == q.showIfEquals)
        .toList();

bool _blank(Object? v) => v == null || v == '' || (v is List && v.isEmpty);

/// Ids of visible required questions without an answer.
Set<String> missingAnswers(List<ServiceQuestion> questions, Answers answers,
        {Answers context = const {}}) =>
    {
      for (final q in visibleQuestions(questions, {...context, ...answers}))
        if (q.required && _blank(answers[q.id])) q.id
    };

/// Only the visible, non-blank answers (the server rejects hidden ones).
Answers cleanAnswers(List<ServiceQuestion> questions, Answers answers,
        {Answers context = const {}}) =>
    {
      for (final q in visibleQuestions(questions, {...context, ...answers}))
        if (!_blank(answers[q.id])) q.id: answers[q.id]
    };

/// Options for a villa of [bedrooms] (all when the size is unknown).
List<QuestionOption> optionsFor(ServiceQuestion q, int? bedrooms) => [
      for (final o in q.options)
        if (bedrooms == null ||
            o.minVillaBedrooms == null ||
            o.minVillaBedrooms! <= bedrooms)
          o
    ];
