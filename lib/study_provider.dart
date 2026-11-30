import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'storage.dart';
import 'models.dart' show persianText;
import 'study_models.dart';

final studyProvider = NotifierProvider<StudyController, StudyState>(
  StudyController.new,
);

class StudyController extends Notifier<StudyState> {
  Future<void> _pending = Future.value();
  @override
  StudyState build() {
    try {
      final text = ref.read(preferencesProvider).getString('study_v1');
      if (text != null)
        return StudyState.fromJson(jsonDecode(text) as Map<String, dynamic>);
    } on Object {
      /* A damaged optional study record does not block the legal content. */
    }
    return const StudyState();
  }

  Future<void> flush() => _pending;
  Future<void> save(StudyState next) {
    // Validate before updating UI or storage; serialize writes to avoid stale snapshots.
    state = StudyState.fromJson(next.toJson());
    final snapshot = jsonEncode(state.toJson());
    final prefs = ref.read(preferencesProvider);
    final operation = _pending.then((_) async {
      if (!await prefs.setString('study_v1', snapshot))
        throw StateError('ذخیره اطلاعات انجام نشد.');
    });
    _pending = operation.then((_) {}, onError: (Object _, StackTrace __) {});
    return operation;
  }

  StudyState _activity(StudyState value, int points, {DateTime? now}) {
    final key = dayKey(now ?? DateTime.now());
    final map = {...value.activity};
    map[key] = max(0, (map[key] ?? 0) + points);
    if (map[key] == 0) map.remove(key);
    final keys = map.keys.toList()..sort();
    for (final key in keys.take(max(0, keys.length - 3660)).toList()) {
      map.remove(key);
    }
    return value.copyWith(activity: map);
  }

  Future<void> profile(String name, int minutes) =>
      save(state.copyWith(name: persianText(name.trim()), dailyGoal: minutes));
  Future<void> preferences({
    bool? haptics,
    double? speechRate,
    double? readerSize,
    String? readerTone,
  }) => save(
    state.copyWith(
      haptics: haptics,
      speechRate: speechRate,
      readerSize: readerSize,
      readerTone: readerTone,
    ),
  );
  Future<void> openLaw(int id) => save(
    state.lastLawId == id ? state : _activity(state.copyWith(lastLawId: id), 1),
  );
  Future<void> saveNote(StudyNote note) => save(
    state.copyWith(notes: [note, ...state.notes.where((e) => e.id != note.id)]),
  );
  Future<void> deleteNote(String id) => save(
    state.copyWith(notes: state.notes.where((e) => e.id != id).toList()),
  );
  Future<void> addTask(StudyTask task) =>
      save(state.copyWith(tasks: [task, ...state.tasks]));
  Future<void> restoreTask(StudyTask task) => save(
    state.copyWith(tasks: [task, ...state.tasks.where((t) => t.id != task.id)]),
  );
  Future<void> toggleTask(String id) {
    final task = state.tasks.where((t) => t.id == id).firstOrNull;
    if (task == null) return Future.value();
    return save(
      _activity(
        state.copyWith(
          tasks: state.tasks.map((t) => t.id == id ? t.toggle() : t).toList(),
        ),
        task.done ? -5 : 5,
      ),
    );
  }

  Future<void> deleteTask(String id) => save(
    state.copyWith(tasks: state.tasks.where((t) => t.id != id).toList()),
  );
  Future<void> gradeCard(int id, bool remembered, {DateTime? now}) {
    final date = now ?? DateTime.now();
    final old =
        state.reviews[id] ?? ReviewProgress(lawId: id, due: dayOnly(date));
    return save(
      _activity(
        state.copyWith(
          reviews: {...state.reviews, id: old.grade(remembered, date)},
        ),
        remembered ? 3 : 1,
        now: date,
      ),
    );
  }

  Future<void> completeFocus(String id, int minutes, {DateTime? now}) {
    if (state.focusLogs.any((l) => l.id == id)) return save(state);
    final date = now ?? DateTime.now();
    return save(
      _activity(
        state.copyWith(
          focusLogs: [
            FocusLog(id: id, date: date, minutes: minutes),
            ...state.focusLogs,
          ].take(1000).toList(),
        ),
        minutes,
        now: date,
      ),
    );
  }

  Future<void> recordExam({String? sessionId}) {
    if (sessionId != null && state.rewardedExamSessions.contains(sessionId))
      return save(state);
    return save(
      _activity(
        sessionId == null
            ? state
            : state.copyWith(
                rewardedExamSessions: [
                  sessionId,
                  ...state.rewardedExamSessions,
                ].take(64).toList(),
              ),
        10,
      ),
    );
  }

  Future<void> rememberSearch(String query) {
    final text = persianText(query.trim());
    if (text.isEmpty) return Future.value();
    return save(
      state.copyWith(
        searches: [
          text,
          ...state.searches.where(
            (q) => normalizePersian(q) != normalizePersian(text),
          ),
        ].take(10).toList(),
      ),
    );
  }

  Future<void> clearSearches() => save(state.copyWith(searches: []));
}

class FocusClockState {
  const FocusClockState({
    this.id = '',
    this.minutes = 25,
    this.seconds = 1500,
    this.deadline,
    this.completed = false,
    this.saving = false,
    this.saveError = false,
    this.completedAt,
  });
  final String id;
  final int minutes, seconds;
  final DateTime? deadline;
  final bool completed, saving, saveError;
  final DateTime? completedAt;
  bool get pendingSave => saving || saveError;
  bool get running => deadline != null;
}

final studyNowProvider = Provider<DateTime Function()>((ref) => DateTime.now);
final focusClockProvider = NotifierProvider<FocusClock, FocusClockState>(
  FocusClock.new,
);

class FocusClock extends Notifier<FocusClockState> {
  Timer? _timer;
  @override
  FocusClockState build() {
    ref.onDispose(() => _timer?.cancel());
    // This session stays alive when changing pages, but is not resumed after process death.
    return const FocusClockState();
  }

  void configure(int minutes) {
    if (state.running || state.pendingSave) return;
    if (minutes < 1 || minutes > 180)
      throw ArgumentError.value(minutes, 'minutes');
    state = FocusClockState(minutes: minutes, seconds: minutes * 60);
  }

  void start() {
    if (state.running || state.pendingSave) return;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => synchronize());
    final now = ref.read(studyNowProvider)();
    state = FocusClockState(
      id: state.id.isEmpty || state.completed
          ? 'focus-${now.microsecondsSinceEpoch}'
          : state.id,
      minutes: state.minutes,
      seconds: state.completed ? state.minutes * 60 : state.seconds,
      deadline: now.add(
        Duration(seconds: state.completed ? state.minutes * 60 : state.seconds),
      ),
    );
  }

  void pause() {
    if (!state.running) return;
    synchronize();
    if (!state.running) return;
    _timer?.cancel();
    state = FocusClockState(
      id: state.id,
      minutes: state.minutes,
      seconds: state.seconds,
    );
  }

  void reset({bool discardPending = false}) {
    if (state.pendingSave && !discardPending) return;
    _timer?.cancel();
    state = FocusClockState(
      minutes: state.minutes,
      seconds: state.minutes * 60,
    );
  }

  void synchronize() {
    final end = state.deadline;
    if (end == null) return;
    final left = max(
      0,
      (end.difference(ref.read(studyNowProvider)()).inMilliseconds / 1000)
          .ceil(),
    );
    if (left <= 0) {
      _timer?.cancel();
      final old = state;
      state = FocusClockState(
        id: old.id,
        minutes: old.minutes,
        seconds: 0,
        completed: true,
        completedAt: end,
      );
      persistCompletion();
    } else {
      state = FocusClockState(
        id: state.id,
        minutes: state.minutes,
        seconds: left,
        deadline: end,
      );
    }
  }

  Future<void> persistCompletion() async {
    if (!state.completed || state.saving) return;
    final finished = state;
    FocusClockState snapshot({bool saving = false, bool error = false}) =>
        FocusClockState(
          id: finished.id,
          minutes: finished.minutes,
          seconds: 0,
          completed: true,
          completedAt: finished.completedAt,
          saving: saving,
          saveError: error,
        );
    state = snapshot(saving: true);
    var failed = false;
    try {
      await ref
          .read(studyProvider.notifier)
          .completeFocus(
            finished.id,
            finished.minutes,
            now: finished.completedAt,
          );
    } on Object {
      failed = true;
    }
    if (ref.mounted && state.id == finished.id && state.completed) {
      state = snapshot(error: failed);
    }
  }
}

/// Legacy backups do not carry a bank identity. Never bind their numeric IDs
/// to an unrelated bank currently open on the destination device.
BackupData detachedBackup(BackupData backup) {
  final json = backup.study.toJson();
  json['lastLawId'] = null;
  json['reviews'] = [];
  json['notes'] = backup.study.notes
      .map((note) => {...note.toJson(), 'lawId': null})
      .toList();
  return BackupData(
    study: StudyState.fromJson(json),
    saved: {},
    read: {},
    history: backup.history,
    audio: backup.audio,
    large: backup.large,
    contrast: backup.contrast,
  );
}

/// Replayable local restore: a validated pending snapshot can be reapplied after
/// an interrupted write. No cloud upload and no plaintext secrets are involved.
Future<void> applyBackup(SharedPreferences prefs, BackupData backup) async {
  final encoded = backup.encode();
  BackupData.decode(encoded);
  if (!await prefs.setString('restore_pending_v1', encoded))
    throw StateError('ثبت پشتیبان انجام نشد.');
  Future<void> write(String key, String value) async {
    if (!await prefs.setString(key, value))
      throw StateError('بازیابی کامل نشد.');
  }

  await write('study_v1', jsonEncode(backup.study.toJson()));
  if (!await prefs.setStringList(
    'saved',
    backup.saved.map((e) => '$e').toList(),
  ))
    throw StateError('بازیابی کامل نشد.');
  if (!await prefs.setStringList('read', backup.read.map((e) => '$e').toList()))
    throw StateError('بازیابی کامل نشد.');
  await write(
    'history',
    jsonEncode(backup.history.map((e) => e.toJson()).toList()),
  );
  for (final item in {
    'audio': backup.audio,
    'large': backup.large,
    'contrast': backup.contrast,
  }.entries) {
    if (!await prefs.setBool(item.key, item.value))
      throw StateError('بازیابی کامل نشد.');
  }
  if (!await prefs.remove(activeExamKey))
    throw StateError('پاک کردن آزمون ناتمام انجام نشد.');
  if (!await prefs.remove('restore_pending_v1'))
    throw StateError('ثبت نهایی بازیابی کامل نشد. دوباره تلاش کنید.');
}

Future<void> recoverPendingBackup(SharedPreferences prefs) async {
  final pending = prefs.getString('restore_pending_v1');
  if (pending == null) return;
  BackupData backup;
  try {
    backup = BackupData.decode(pending);
  } on Object {
    await prefs.remove('restore_pending_v1');
    return;
  }
  await applyBackup(prefs, backup);
}
