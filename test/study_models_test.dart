import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:partove_ghanoun/models.dart';
import 'package:partove_ghanoun/study_models.dart';
import 'package:partove_ghanoun/study_ui.dart' show persianDate;

void main() {
  final content = Content.decode(
    File('test/fixtures/content.json').readAsStringSync(),
  );
  final now = DateTime(2026, 11, 28, 15);
  ExamResult result(DateTime date, bool correct) => ExamResult(
    examId: 'test',
    title: 'آزمون',
    total: 1,
    date: date,
    questions: [content.questions.first],
    answers: [
      Answer(questionId: 1, selected: correct ? 1 : 0, correct: correct),
    ],
  );
  BackupData backup() => BackupData(
    study: StudyState(
      name: 'کاربر',
      notes: [
        StudyNote(id: 'note', title: 'نکته', body: 'قرارداد', updatedAt: now),
      ],
      tasks: [StudyTask(id: 'task', title: 'مرور', day: dayKey(now))],
      reviews: {10: ReviewProgress(lawId: 10, due: now)},
      focusLogs: [FocusLog(id: 'focus', date: now, minutes: 25)],
      activity: {dayKey(now): 25},
    ),
    saved: {10},
    read: {10},
    history: [result(now, true)],
  );

  test(
    'search normalizes Arabic letters, diacritics and both numeric alphabets',
    () {
      expect(normalizePersian('كِتاب ۱۲٣'), 'کتاب 123');
      expect(matchesSearch('ماده ۱۲۵۷ قانون مدنی', '1257 مدني'), isTrue);
      expect(matchesSearch('حقوق\u200cمدنی', 'حقوق مدني'), isTrue);
      expect(matchesSearch('حقوق تجارت', 'مدنی'), isFalse);
    },
  );
  test('long speech is chunked without losing words or splitting emoji', () {
    final source = List.filled(30, 'ماده قانونی و تفسیر آن 😀').join(' ');
    final chunks = speechChunks(source, maxLength: 40);
    expect(chunks.every((c) => c.length <= 40), isTrue);
    expect(chunks.join(' '), source);
    expect(() => speechChunks(source, maxLength: 0), throwsArgumentError);
  });
  test('reading presentation uses Persian digits and regular spaces', () {
    expect(persianText('ماده\u200c10'), 'ماده ۱۰');
  });
  test(
    'spaced repetition schedules 1, 3, 6 days and resets after forgetting',
    () {
      var progress = ReviewProgress(lawId: 10, due: now);
      progress = progress.grade(true, now);
      expect(progress.interval, 1);
      expect(progress.due, DateTime(2026, 11, 29));
      progress = progress.grade(true, now);
      expect(progress.interval, 3);
      progress = progress.grade(true, now);
      expect(progress.interval, 6);
      progress = progress.grade(false, now);
      expect(progress.interval, 1);
      expect(progress.repetitions, 0);
      for (var i = 0; i < 15; i++) {
        progress = progress.grade(true, now);
      }
      expect(progress.interval, 60);
    },
  );
  test(
    'streak includes yesterday until today has activity and stops at gaps',
    () {
      final state = StudyState(
        activity: {
          dayKey(now.subtract(const Duration(days: 1))): 2,
          dayKey(now.subtract(const Duration(days: 2))): 5,
        },
      );
      expect(state.streak(now), 2);
      expect(
        state
            .copyWith(
              activity: {
                dayKey(now): 1,
                dayKey(now.subtract(const Duration(days: 2))): 5,
              },
            )
            .streak(now),
        1,
      );
      expect(const StudyState().streak(now), 0);
    },
  );
  test('mistakes use newest attempt and remove a corrected question', () {
    final old = result(now.subtract(const Duration(days: 1)), false);
    final latest = result(now, true);
    expect(mistakeQuestions([old, latest]), isEmpty);
    expect(
      mistakeQuestions([
        result(now, false),
        result(now.subtract(const Duration(days: 1)), true),
      ]).single.id,
      1,
    );
    final unanswered = ExamResult(
      examId: 'test',
      title: 'آزمون',
      total: 1,
      answers: [],
      date: now,
      questions: [content.questions.first],
    );
    expect(mistakeQuestions([unanswered]).single.id, 1);
  });
  test('analytics includes unanswered questions and groups subjects', () {
    final metrics = subjectPerformance([result(now, true), result(now, false)]);
    expect(metrics.single.percent, 50);
    expect(metrics.single.attempts, 2);
  });
  test('backup round trips notes, plans, focus, reviews and answer key', () {
    final restored = BackupData.decode(backup().encode());
    expect(restored.study.notes.single.title, 'نکته');
    expect(restored.study.tasks.single.day, dayKey(now));
    expect(restored.study.focusedMinutes(now), 25);
    expect(restored.study.focusedMinutes(now.add(const Duration(days: 1))), 0);
    expect(restored.study.reviews[10]!.lawId, 10);
    expect(restored.saved, {10});
    expect(restored.history.single.percent, 100);
  });
  test(
    'unknown backup schemas, invalid preferences and inconsistent answer keys are rejected',
    () {
      final value = jsonDecode(backup().encode()) as Map<String, dynamic>;
      value['version'] = 99;
      expect(() => BackupData.decode(jsonEncode(value)), throwsFormatException);
      value['version'] = 1;
      (value['study'] as Map)['readerSize'] = 999;
      expect(() => BackupData.decode(jsonEncode(value)), throwsFormatException);
      final key = result(now, true).toJson();
      (key['answers'] as List).first['correct'] = false;
      expect(() => ExamResult.fromJson(key), throwsFormatException);
    },
  );
  test(
    'duplicate note ids, invalid dates and invalid review intervals are rejected',
    () {
      final j = backup().study.toJson();
      j['notes'] = [...(j['notes'] as List), ...(j['notes'] as List)];
      expect(() => StudyState.fromJson(j), throwsFormatException);
      expect(
        () => StudyTask.fromJson({
          'id': 't',
          'title': 'مطالعه',
          'day': '2026-02-31',
          'minutes': 25,
          'done': false,
        }),
        throwsFormatException,
      );
      expect(
        () => ReviewProgress.fromJson({
          'lawId': 1,
          'due': now.toIso8601String(),
          'interval': 999,
          'repetitions': 0,
        }),
        throwsFormatException,
      );
    },
  );
  test(
    'duplicate review IDs cannot silently overwrite progress on restore',
    () {
      final value = jsonDecode(backup().encode()) as Map<String, dynamic>;
      final study = value['study'] as Map<String, dynamic>;
      final reviews = study['reviews'] as List;
      reviews.add({...reviews.first as Map<String, dynamic>, 'interval': 30});
      expect(() => BackupData.decode(jsonEncode(value)), throwsFormatException);
    },
  );
  test('Jalali calendar formats a known date with Persian digits', () {
    expect(persianDate(DateTime(2026, 11, 28)), '۷ آذر ۱۴۰۵');
  });
}
