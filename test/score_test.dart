import 'package:flutter_test/flutter_test.dart';
import 'package:partove_ghanoun/models.dart';
import 'package:partove_ghanoun/study_models.dart';

Question question(int id) => Question(
  id: id,
  subject: 'درس',
  text: 'پرسش',
  options: const ['الف', 'ب', 'ج', 'د'],
  answer: 0,
  explanation: '',
  citation: 'ارجاع آزمایشی فقط برای تست',
);
ExamResult result(int count, List<Answer> answers) => ExamResult(
  examId: 'test',
  title: 'آزمون',
  total: count,
  answers: answers,
  date: DateTime(2026),
  questions: List.generate(count, (i) => question(i + 1)),
);
void main() {
  test('integer ratios round only once to hundredths', () {
    expect(ratioPercentText(1, 3), '33٫33');
    expect(ratioPercentText(2, 3), '66٫67');
    expect(ratioPercentText(1, 32), '3٫13');
    expect(ratioPercentText(0, 10), '0٫00');
    expect(ratioPercentText(10, 10), '100٫00');
    expect(ratioPercentText(0, 0), '—');
    expect(() => ratioPercentText(2, 1), throwsArgumentError);
    expect(() => ratioPercentText(-1, 1), throwsArgumentError);
  });
  test('score trusts snapshotted key, not stale correctness flags', () {
    final r = result(3, const [
      Answer(questionId: 1, selected: 0, correct: false),
      Answer(questionId: 2, selected: 2, correct: true),
    ]);
    expect(r.score.correct, 1);
    expect(r.score.wrong, 1);
    expect(r.score.unanswered, 1);
    expect(r.percentText, '33٫33');
    expect(subjectPerformance([r]).single.percentText, '33٫33');
    expect(mistakeQuestions([r]).map((q) => q.id), [2, 3]);
  });
  test('aggregate percentage is weighted by questions, not rounded exams', () {
    final a = result(1, const [
      Answer(questionId: 1, selected: 0, correct: true),
    ]);
    final b = result(9, const []);
    expect((a.score + b.score).percentText, '10٫00');
  });
  test('duplicate and foreign answers cannot produce a score', () {
    expect(
      () => result(2, const [
        Answer(questionId: 1, selected: 0, correct: true),
        Answer(questionId: 1, selected: 0, correct: true),
      ]).score,
      throwsFormatException,
    );
    expect(
      () => result(2, const [
        Answer(questionId: 3, selected: 0, correct: true),
      ]).score,
      throwsFormatException,
    );
    expect(
      () => result(2, const [
        Answer(questionId: 1, selected: 4, correct: false),
      ]).score,
      throwsFormatException,
    );
  });
  test('zero questions is unavailable rather than an invented percentage', () {
    expect(result(0, []).percentText, '—');
  });
  test('all correct or unanswered at every supported exam size', () {
    for (var n = 1; n <= 500; n++) {
      expect(Score(correct: n, wrong: 0, unanswered: 0).percentText, '100٫00');
      expect(Score(correct: 0, wrong: 0, unanswered: n).percentText, '0٫00');
      expect(
        Score(correct: n ~/ 2, wrong: 0, unanswered: n - n ~/ 2).roundedPercent,
        inInclusiveRange(0, 100),
      );
    }
  });
  test('old question IDs from another bank cannot enter mistake exams', () {
    final r = result(1, []);
    final other = Question(
      id: 1,
      subject: 'درس',
      text: 'پرسش متفاوت',
      options: const ['الف', 'ب', 'ج', 'د'],
      answer: 0,
      explanation: '',
    );
    expect(mistakeQuestions([r], currentQuestions: [other]), isEmpty);
    expect(mistakeQuestions([r], currentQuestions: r.questions), hasLength(1));
  });
  test('question provenance survives answer key persistence', () {
    final r = result(1, []);
    expect(
      ExamResult.fromJson(r.toJson()).questions.single.citation,
      r.questions.single.citation,
    );
  });
}
