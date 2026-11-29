import 'dart:convert';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:partove_ghanoun/exam_draft.dart';
import 'package:partove_ghanoun/exam_session_provider.dart';
import 'package:partove_ghanoun/models.dart';
import 'package:partove_ghanoun/providers.dart';
import 'package:partove_ghanoun/storage.dart' show activeExamKey;
import 'package:partove_ghanoun/study_models.dart';
import 'package:partove_ghanoun/study_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final data = Content.decode(
    File('test/fixtures/content.json').readAsStringSync(),
  );
  final now = DateTime.utc(2026, 11, 28, 10);
  late SharedPreferences prefs;
  ProviderContainer create() => ProviderContainer(
    overrides: [
      preferencesProvider.overrideWithValue(prefs),
      examNowProvider.overrideWithValue(() => now),
    ],
  );
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });
  test(
    'unfinished question snapshot survives recreation and refuses a second active exam',
    () async {
      final first = create();
      final controller = first.read(activeExamProvider.notifier);
      final draft = await controller.begin(
        data.exams.first,
        data.questions.take(3).toList(),
      );
      await controller.save(draft.withAnswer(data.questions.first.answer, now));
      first.dispose();
      final second = create();
      addTearDown(second.dispose);
      final restored = second.read(activeExamProvider)!;
      expect(restored.cursor, 1);
      expect(restored.deadline, draft.deadline);
      expect(restored.questions.first.text, draft.questions.first.text);
      await expectLater(
        second
            .read(activeExamProvider.notifier)
            .begin(data.exams.last, data.questions),
        throwsStateError,
      );
    },
  );
  test(
    'completion, retries and concurrent callbacks store one result and reward once',
    () async {
      final c = create();
      addTearDown(c.dispose);
      final controller = c.read(activeExamProvider.notifier);
      final draft = await controller.begin(
        data.exams.first,
        data.questions.take(3).toList(),
      );
      await controller.save(draft.withAnswer(data.questions.first.answer, now));
      final results = await Future.wait([
        controller.complete(draft),
        controller.complete(draft),
      ]);
      expect(results[0].sessionId, results[1].sessionId);
      await controller.complete(draft);
      expect(c.read(preferencesControllerProvider).history.length, 1);
      expect(
        c.read(studyProvider).activity.values.fold<int>(0, (s, p) => s + p),
        10,
      );
      expect(c.read(activeExamProvider), isNull);
      expect(prefs.containsKey(activeExamKey), isFalse);
    },
  );
  test(
    'replays a crash after history persistence but before reward and cleanup',
    () async {
      final first = create();
      final controller = first.read(activeExamProvider.notifier);
      final draft = (await controller.begin(
        data.exams.first,
        data.questions.take(3).toList(),
      )).finishing(now);
      await controller.save(draft);
      await first
          .read(preferencesControllerProvider.notifier)
          .addResult(draft.result(now));
      first.dispose();
      final recovered = create();
      addTearDown(recovered.dispose);
      await recovered
          .read(activeExamProvider.notifier)
          .complete(recovered.read(activeExamProvider)!);
      expect(recovered.read(preferencesControllerProvider).history.length, 1);
      expect(recovered.read(studyProvider).activity.values.single, 10);
      expect(recovered.read(activeExamProvider), isNull);
    },
  );
  test(
    'replays a crash after reward persistence without awarding it again',
    () async {
      final first = create();
      final controller = first.read(activeExamProvider.notifier);
      final draft = (await controller.begin(
        data.exams.first,
        data.questions.take(3).toList(),
      )).finishing(now);
      await controller.save(draft);
      await first
          .read(preferencesControllerProvider.notifier)
          .addResult(draft.result(now));
      await first
          .read(studyProvider.notifier)
          .recordExam(sessionId: draft.sessionId);
      first.dispose();
      final recovered = create();
      addTearDown(recovered.dispose);
      await recovered
          .read(activeExamProvider.notifier)
          .complete(recovered.read(activeExamProvider)!);
      expect(recovered.read(preferencesControllerProvider).history.length, 1);
      expect(recovered.read(studyProvider).activity.values.single, 10);
      final persisted = StudyState.fromJson(
        jsonDecode(prefs.getString('study_v1')!) as Map<String, dynamic>,
      );
      expect(persisted.rewardedExamSessions, [draft.sessionId]);
    },
  );
  test('rejects stale answers and altered question snapshots', () async {
    final c = create();
    addTearDown(c.dispose);
    final controller = c.read(activeExamProvider.notifier);
    final draft = await controller.begin(
      data.exams.first,
      data.questions.take(3).toList(),
    );
    await controller.save(draft.withAnswer(0, now));
    expect(() => controller.save(draft), throwsStateError);
    expect(() => controller.save(draft.withAnswer(1, now)), throwsStateError);
    final changed = ExamDraft(
      sessionId: draft.sessionId,
      exam: draft.exam,
      questions: data.questions.skip(3).take(3).toList(),
      answers: c.read(activeExamProvider)!.answers,
      startedAt: draft.startedAt,
      deadline: draft.deadline,
    );
    expect(() => controller.save(changed), throwsStateError);
  });
  test(
    'backup replacement clears the device-only interrupted session',
    () async {
      final c = create();
      addTearDown(c.dispose);
      await c
          .read(activeExamProvider.notifier)
          .begin(data.exams.first, data.questions.take(3).toList());
      final backup = BackupData(
        study: const StudyState(),
        saved: const {},
        read: const {},
        history: const [],
        audio: false,
        large: false,
        contrast: false,
      );
      await applyBackup(prefs, backup);
      expect(prefs.containsKey(activeExamKey), isFalse);
      c.invalidate(activeExamProvider);
      expect(c.read(activeExamProvider), isNull);
    },
  );
  test('corrupt optional session cannot prevent startup', () async {
    await prefs.setString(activeExamKey, '{"version":999}');
    final c = create();
    addTearDown(c.dispose);
    expect(c.read(activeExamProvider), isNull);
  });
}
