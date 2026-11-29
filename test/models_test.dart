import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:partove_ghanoun/models.dart';

void main() {
  final source = File('test/fixtures/content.json').readAsStringSync();
  final content = Content.decode(source);
  test('Persian digits', () {
    expect(fa(2026), '۲۰۲۶');
    expect(fa('012٣٤'), '۰۱۲۳۴');
    expect(fa('05:09'), '۰۵:۰۹');
  });
  test('every exam has four option questions', () {
    expect(content.exams.length, 6);
    for (final exam in content.exams) {
      final questions = content.forExam(exam);
      expect(questions, isNotEmpty);
      for (final q in questions) {
        expect(q.options.length, 4);
        expect(q.answer, inInclusiveRange(0, 3));
      }
    }
  });
  test('sample content has no half spaces', () {
    expect(source.contains('\u200c'), isFalse);
  });
  test('invalid questions are rejected', () {
    expect(
      () => Question.fromJson({
        'id': 1,
        'subject': 'حقوق',
        'text': 'پرسش',
        'options': ['یک', 'دو'],
        'answer': 0,
        'explanation': 'توضیح',
      }),
      throwsFormatException,
    );
  });
  test('empty and malformed content are rejected', () {
    expect(() => Content.decode('{'), throwsFormatException);
    expect(
      () => Content.decode('{"questions":[],"exams":[],"laws":[],"books":[]}'),
      throwsFormatException,
    );
  });
  test('score includes unanswered questions in denominator', () {
    final result = ExamResult(
      examId: 'civil',
      title: 'آزمون',
      total: 5,
      date: DateTime(2026),
      questions: content.questions.take(5).toList(),
      answers: const [
        Answer(questionId: 1, selected: 1, correct: true),
        Answer(questionId: 2, selected: 0, correct: false),
      ],
    );
    expect(result.correct, 1);
    expect(result.percent, 20);
  });
  test('empty result is zero and answer key survives persistence', () {
    final result = ExamResult(
      examId: 'civil',
      title: 'آزمون',
      total: 5,
      date: DateTime(2026),
      questions: content.questions.take(5).toList(),
      answers: const [],
    );
    expect(result.percent, 0);
    final restored = ExamResult.fromJson(result.toJson());
    expect(restored.questions.first.text, result.questions.first.text);
    expect(restored.total, 5);
  });
}
