import 'dart:math';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'exam_draft.dart';
import 'models.dart';
import 'providers.dart';
import 'study_provider.dart';
import 'storage.dart' show activeExamKey;

final examNowProvider = Provider<DateTime Function()>((ref) => DateTime.now);
final activeExamProvider = NotifierProvider<ActiveExamController, ExamDraft?>(
  ActiveExamController.new,
);

class ActiveExamController extends Notifier<ExamDraft?> {
  Future<void> _pending = Future.value();
  Future<ExamResult>? _completion;
  String? _completionId;
  @override
  ExamDraft? build() {
    try {
      final text = ref.read(preferencesProvider).getString(activeExamKey);
      return text == null ? null : ExamDraft.decode(text);
    } on Object {
      return null;
    }
  }

  Future<void> flush() async {
    final completion = _completion;
    await _pending;
    if (completion != null) await completion;
  }

  Future<void> save(ExamDraft draft) {
    if (state != null && state!.sessionId != draft.sessionId)
      throw StateError('آزمون ناتمام دیگری وجود دارد.');
    if (state != null &&
        (draft.answers.length < state!.answers.length ||
            state!.finishingAt != null && draft.finishingAt == null))
      throw StateError('بازنویسی پاسخ های ثبت شده مجاز نیست.');
    final previous = state;
    if (previous != null) {
      if (previous.startedAt != draft.startedAt ||
          previous.deadline != draft.deadline ||
          jsonEncode(previous.exam.toJson()) !=
              jsonEncode(draft.exam.toJson()) ||
          jsonEncode(previous.questions.map((q) => q.toJson()).toList()) !=
              jsonEncode(draft.questions.map((q) => q.toJson()).toList()) ||
          previous.finishingAt != null &&
              previous.finishingAt != draft.finishingAt) {
        throw StateError('تغییر مشخصات آزمون فعال مجاز نیست.');
      }
      for (var i = 0; i < previous.answers.length; i++) {
        if (jsonEncode(previous.answers[i].toJson()) !=
            jsonEncode(draft.answers[i].toJson()))
          throw StateError('تغییر پاسخ ثبت شده مجاز نیست.');
      }
    }
    final normalized = ExamDraft.decode(draft.encode());
    final text = normalized.encode();
    state = normalized;
    final prefs = ref.read(preferencesProvider);
    final operation = _pending.then((_) async {
      if (!await prefs.setString(activeExamKey, text))
        throw StateError('ذخیره آزمون انجام نشد.');
    });
    _pending = operation.then((_) {}, onError: (Object _, StackTrace __) {});
    return operation;
  }

  Future<ExamDraft> begin(Exam exam, List<Question> questions) async {
    if (state != null)
      throw StateError('ابتدا آزمون ناتمام را ادامه دهید یا به پایان برسانید.');
    final random = Random.secure();
    final id = List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final now = ref.read(examNowProvider)().toUtc();
    final draft = ExamDraft(
      sessionId: id,
      exam: exam,
      questions: List.unmodifiable(questions),
      startedAt: now,
      deadline: now.add(Duration(minutes: exam.minutes)),
    );
    await save(draft);
    return state!;
  }

  Future<ExamResult> complete(ExamDraft draft) async {
    if (_completionId == draft.sessionId && _completion != null)
      return _completion!;
    final existing = ref
        .read(preferencesControllerProvider)
        .history
        .where((r) => r.sessionId == draft.sessionId)
        .firstOrNull;
    if (state?.sessionId != draft.sessionId) {
      if (existing != null) return existing;
      throw StateError('این آزمون فعال نیست.');
    }
    final operation = _complete();
    _completionId = draft.sessionId;
    _completion = operation;
    try {
      return await operation;
    } finally {
      if (identical(_completion, operation)) {
        _completion = null;
        _completionId = null;
      }
    }
  }

  Future<ExamResult> _complete() async {
    final current = state!;
    final finalDraft = ExamDraft(
      sessionId: current.sessionId,
      exam: current.exam,
      questions: current.questions,
      answers: current.answers,
      startedAt: current.startedAt,
      deadline: current.deadline,
      finishingAt: current.finishingAt ?? ref.read(examNowProvider)().toUtc(),
    );
    // Keep a replayable finalizing record until both the result and reward persist.
    await save(finalDraft);
    final result = finalDraft.result(finalDraft.finishingAt!);
    await ref.read(preferencesControllerProvider.notifier).addResult(result);
    await ref
        .read(studyProvider.notifier)
        .recordExam(sessionId: result.sessionId);
    final prefs = ref.read(preferencesProvider);
    final remove = _pending.then((_) async {
      if (!await prefs.remove(activeExamKey))
        throw StateError('پاک کردن آزمون ناتمام انجام نشد.');
    });
    _pending = remove.then((_) {}, onError: (Object _, StackTrace __) {});
    await remove;
    state = null;
    return result;
  }
}
