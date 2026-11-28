import 'dart:convert';
import 'models.dart';

/// A bounded question snapshot, never just an index into a changing server bank.
class ExamDraft {
  const ExamDraft({
    required this.sessionId,
    required this.exam,
    required this.questions,
    required this.startedAt,
    required this.deadline,
    this.answers = const [],
    this.finishingAt,
  });
  final String sessionId;
  final Exam exam;
  final List<Question> questions;
  final List<Answer> answers;
  final DateTime startedAt, deadline;
  final DateTime? finishingAt;
  int remaining(DateTime now) => deadline.difference(now).inMilliseconds <= 0
      ? 0
      : (deadline.difference(now).inMilliseconds / 1000).ceil();
  bool get allAnswered => answers.length == questions.length;
  int get cursor => answers.length;
  ExamDraft withAnswer(int selected, DateTime now) {
    if (selected < 0 ||
        selected > 3 ||
        allAnswered ||
        finishingAt != null ||
        remaining(now) == 0) {
      throw StateError('این آزمون پاسخ تازه نمیپذیرد.');
    }
    final q = questions[cursor];
    return ExamDraft(
      sessionId: sessionId,
      exam: exam,
      questions: questions,
      startedAt: startedAt,
      deadline: deadline,
      answers: [
        ...answers,
        Answer(
          questionId: q.id,
          selected: selected,
          correct: selected == q.answer,
        ),
      ],
    );
  }

  ExamDraft finishing(DateTime now) => ExamDraft(
    sessionId: sessionId,
    exam: exam,
    questions: questions,
    startedAt: startedAt,
    deadline: deadline,
    answers: answers,
    finishingAt: finishingAt ?? now,
  );
  ExamResult result(DateTime now) => ExamResult(
    examId: exam.id,
    title: exam.title,
    total: questions.length,
    questions: questions,
    answers: answers,
    date: (finishingAt ?? now).toLocal(),
    sessionId: sessionId,
  );
  Map<String, dynamic> toJson() => {
    'version': 1,
    'sessionId': sessionId,
    'exam': exam.toJson(),
    'questions': questions.map((q) => q.toJson()).toList(),
    'answers': answers.map((a) => a.toJson()).toList(),
    'startedAt': startedAt.toUtc().toIso8601String(),
    'deadline': deadline.toUtc().toIso8601String(),
    'finishingAt': finishingAt?.toUtc().toIso8601String(),
  };
  String encode() {
    final text = jsonEncode(toJson());
    if (utf8.encode(text).length > 2 * 1024 * 1024)
      throw const FormatException('حجم آزمون برای بازیابی بیش از حد مجاز است.');
    return text;
  }

  factory ExamDraft.decode(String text) {
    if (utf8.encode(text).length > 2 * 1024 * 1024)
      throw const FormatException('فایل آزمون بیش از حد بزرگ است.');
    final j = jsonDecode(text) as Map<String, dynamic>;
    if (j['version'] != 1)
      throw const FormatException('نسخه آزمون معتبر نیست.');
    final draft = ExamDraft(
      sessionId: j['sessionId'] as String,
      exam: Exam.fromJson(j['exam'] as Map<String, dynamic>),
      questions: (j['questions'] as List)
          .map((q) => Question.fromJson(q as Map<String, dynamic>))
          .toList(),
      answers: (j['answers'] as List)
          .map((a) => Answer.fromJson(a as Map<String, dynamic>))
          .toList(),
      startedAt: DateTime.parse(j['startedAt'] as String),
      deadline: DateTime.parse(j['deadline'] as String),
      finishingAt: j['finishingAt'] == null
          ? null
          : DateTime.parse(j['finishingAt'] as String),
    );
    if (!RegExp(r'^[a-f0-9]{32}$').hasMatch(draft.sessionId) ||
        draft.questions.isEmpty ||
        draft.questions.length > 500 ||
        draft.startedAt.year < 1900 ||
        draft.startedAt.year > 2200 ||
        draft.deadline.difference(draft.startedAt) !=
            Duration(minutes: draft.exam.minutes) ||
        draft.finishingAt != null &&
            draft.finishingAt!.isBefore(draft.startedAt)) {
      throw const FormatException('ساختار آزمون ناتمام معتبر نیست.');
    }
    ExamResult.fromJson(draft.result(draft.startedAt).toJson());
    for (var i = 0; i < draft.answers.length; i++) {
      if (draft.answers[i].questionId != draft.questions[i].id)
        throw const FormatException('ترتیب پاسخ های آزمون معتبر نیست.');
    }
    return draft;
  }
}
