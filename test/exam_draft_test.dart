import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:partove_ghanoun/exam_draft.dart';
import 'package:partove_ghanoun/models.dart';

void main() {
  final data = Content.decode(
    File('test/fixtures/content.json').readAsStringSync(),
  );
  final start = DateTime.utc(2026, 11, 28, 10);
  ExamDraft draft() => ExamDraft(
    sessionId: '0123456789abcdef0123456789abcdef',
    exam: data.exams.first,
    questions: data.questions.take(3).toList(),
    startedAt: start,
    deadline: start.add(Duration(minutes: data.exams.first.minutes)),
  );
  test('snapshot round trips and resumes at the next unanswered question', () {
    final saved = draft().withAnswer(
      data.questions.first.answer,
      start.add(const Duration(seconds: 1)),
    );
    final restored = ExamDraft.decode(saved.encode());
    expect(restored.cursor, 1);
    expect(restored.answers.single.correct, isTrue);
    expect(restored.questions[1].text, data.questions[1].text);
    expect(restored.exam.title, data.exams.first.title);
    expect(restored.deadline, saved.deadline);
  });
  test(
    'deadline is absolute, rounds up subsecond time, and never goes negative',
    () {
      final d = draft();
      expect(
        d.remaining(d.deadline.subtract(const Duration(milliseconds: 1))),
        1,
      );
      expect(d.remaining(d.deadline), 0);
      expect(d.remaining(d.deadline.add(const Duration(days: 1))), 0);
      expect(() => d.withAnswer(0, d.deadline), throwsStateError);
      expect(d.remaining(start), d.exam.minutes * 60);
    },
  );
  test('finished and fully answered drafts refuse more answers', () {
    var d = draft();
    for (final q in d.questions) {
      d = d.withAnswer(q.answer, start);
    }
    expect(d.allAnswered, isTrue);
    expect(() => d.withAnswer(0, start), throwsStateError);
    expect(
      () => draft().finishing(start).withAnswer(0, start),
      throwsStateError,
    );
    expect(() => draft().withAnswer(4, start), throwsStateError);
  });
  test(
    'finalization date stays stable and unanswered questions count in score',
    () {
      final end = start.add(const Duration(seconds: 20));
      final saved = draft()
          .withAnswer(data.questions.first.answer, start)
          .finishing(end);
      final restored = ExamDraft.decode(
        saved.encode(),
      ).finishing(end.add(const Duration(days: 1)));
      final result = restored.result(end.add(const Duration(days: 2)));
      expect(result.date.toUtc(), end);
      expect(result.correct, 1);
      expect(result.percent, 33);
      expect(result.sessionId, saved.sessionId);
    },
  );
  test(
    'rejects tampered versions, deadlines, duplicates and answer ordering',
    () {
      final valid = draft()
          .withAnswer(data.questions.first.answer, start)
          .toJson();
      void rejects(void Function(Map<String, dynamic>) mutate) {
        final copy = jsonDecode(jsonEncode(valid)) as Map<String, dynamic>;
        mutate(copy);
        expect(() => ExamDraft.decode(jsonEncode(copy)), throwsFormatException);
      }

      rejects((j) => j['version'] = 2);
      rejects((j) => j['sessionId'] = 'bad');
      rejects((j) => j['deadline'] = start.toIso8601String());
      rejects((j) => (j['questions'] as List)[1] = (j['questions'] as List)[0]);
      rejects(
        (j) => (j['answers'] as List)[0]['questionId'] = data.questions[1].id,
      );
      rejects((j) => (j['answers'] as List)[0]['correct'] = false);
      expect(
        () => ExamDraft.decode(' ' * (2 * 1024 * 1024 + 1)),
        throwsFormatException,
      );
    },
  );
}
