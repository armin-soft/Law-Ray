import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:partove_ghanoun/providers.dart';
import 'package:partove_ghanoun/study_models.dart';
import 'package:partove_ghanoun/study_provider.dart';

class RestoreCommitFailure extends Fake implements SharedPreferences {
  RestoreCommitFailure(this.delegate);
  final SharedPreferences delegate;
  bool failCommit = true;
  @override
  Future<bool> setString(String key, String value) =>
      delegate.setString(key, value);
  @override
  Future<bool> setStringList(String key, List<String> value) =>
      delegate.setStringList(key, value);
  @override
  Future<bool> setBool(String key, bool value) => delegate.setBool(key, value);
  @override
  Future<bool> remove(String key) async {
    if (key == 'restore_pending_v1' && failCommit) return false;
    return delegate.remove(key);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  late ProviderContainer container;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    container = ProviderContainer(
      overrides: [preferencesProvider.overrideWithValue(prefs)],
    );
  });
  tearDown(() => container.dispose());
  test(
    'parallel edits are serialized and the latest complete state persists',
    () async {
      final controller = container.read(studyProvider.notifier);
      await Future.wait([
        controller.profile('دانشجو 1', 30),
        controller.addTask(
          StudyTask(id: 'a', title: 'مرور', day: '2026-11-28'),
        ),
        controller.preferences(readerTone: 'night', readerSize: 22),
      ]);
      final restored = StudyState.fromJson(
        jsonDecode(prefs.getString('study_v1')!) as Map<String, dynamic>,
      );
      expect(restored.name, 'دانشجو ۱');
      expect(restored.tasks.single.id, 'a');
      expect(restored.readerTone, 'night');
    },
  );
  test(
    'a completed focus session is recorded once even after repeated synchronization',
    () async {
      final controller = container.read(studyProvider.notifier);
      final now = DateTime(2026, 11, 28);
      await controller.completeFocus('same', 25, now: now);
      await controller.completeFocus('same', 25, now: now);
      expect(container.read(studyProvider).focusLogs.length, 1);
      expect(container.read(studyProvider).focusedMinutes(now), 25);
    },
  );
  test('focus clock honors an absolute deadline, pause and resume', () async {
    var now = DateTime(2026, 11, 28);
    final clockContainer = ProviderContainer(
      overrides: [
        preferencesProvider.overrideWithValue(prefs),
        studyNowProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(clockContainer.dispose);
    final clock = clockContainer.read(focusClockProvider.notifier);
    clock.configure(1);
    clock.start();
    now = now.add(const Duration(seconds: 20));
    clock.pause();
    expect(clockContainer.read(focusClockProvider).seconds, 40);
    now = now.add(const Duration(minutes: 2));
    clock.synchronize();
    expect(clockContainer.read(focusClockProvider).seconds, 40);
    clock.start();
    now = now.add(const Duration(seconds: 41));
    clock.synchronize();
    clock.synchronize();
    await clockContainer.read(studyProvider.notifier).flush();
    expect(clockContainer.read(focusClockProvider).completed, isTrue);
    expect(clockContainer.read(studyProvider).focusLogs.length, 1);
  });
  test('task toggling, note deletion and search history persist', () async {
    final c = container.read(studyProvider.notifier);
    await c.addTask(
      const StudyTask(id: 'task', title: 'مطالعه', day: '2026-11-28'),
    );
    await c.toggleTask('task');
    expect(container.read(studyProvider).tasks.single.done, isTrue);
    await c.toggleTask('task');
    expect(container.read(studyProvider).tasks.single.done, isFalse);
    await c.saveNote(
      StudyNote(
        id: 'note',
        title: 'نکته',
        body: 'یادداشت',
        updatedAt: DateTime(2026),
      ),
    );
    await c.deleteNote('note');
    expect(container.read(studyProvider).notes, isEmpty);
    await c.rememberSearch('ماده 10');
    await c.rememberSearch('ماده ۱۰');
    expect(container.read(studyProvider).searches.length, 1);
    await c.clearSearches();
    expect(container.read(studyProvider).searches, isEmpty);
  });
  test(
    'restore validates before writing and replays an interrupted transaction',
    () async {
      final data = BackupData(
        study: const StudyState(name: 'دانشجو', readerTone: 'sepia'),
        saved: {10},
        read: {10},
        history: [],
        large: true,
      );
      await prefs.setString('restore_pending_v1', data.encode());
      await recoverPendingBackup(prefs);
      container.invalidate(studyProvider);
      container.invalidate(preferencesControllerProvider);
      expect(container.read(studyProvider).name, 'دانشجو');
      expect(container.read(preferencesControllerProvider).saved, {10});
      expect(container.read(preferencesControllerProvider).large, isTrue);
      expect(prefs.containsKey('restore_pending_v1'), isFalse);
    },
  );
  test(
    'restore reports a failed final commit and remains replayable',
    () async {
      final store = RestoreCommitFailure(prefs);
      const backup = BackupData(
        study: StudyState(name: 'بازیابی'),
        saved: {10},
        read: {},
        history: [],
      );
      await expectLater(applyBackup(store, backup), throwsStateError);
      expect(prefs.containsKey('restore_pending_v1'), isTrue);
      expect(prefs.getStringList('saved'), ['10']);
      store.failCommit = false;
      await applyBackup(
        store,
        BackupData.decode(prefs.getString('restore_pending_v1')!),
      );
      expect(prefs.containsKey('restore_pending_v1'), isFalse);
      expect(
        StudyState.fromJson(
          jsonDecode(prefs.getString('study_v1')!) as Map<String, dynamic>,
        ).name,
        'بازیابی',
      );
    },
  );
  test('invalid optional local study records do not block startup', () async {
    await prefs.setString('study_v1', 'broken');
    expect(container.read(studyProvider).notes, isEmpty);
  });
  test(
    'task undo preserves completion without awarding completion points again',
    () async {
      final controller = container.read(studyProvider.notifier);
      const task = StudyTask(id: 'undo-task', title: 'مرور', day: '2026-11-28');
      await controller.addTask(task);
      await controller.toggleTask(task.id);
      final completed = container.read(studyProvider).tasks.single;
      final activity = Map<String, int>.from(
        container.read(studyProvider).activity,
      );
      await controller.deleteTask(task.id);
      await controller.restoreTask(completed);
      await controller.restoreTask(completed);
      expect(container.read(studyProvider).tasks.length, 1);
      expect(container.read(studyProvider).tasks.single.done, isTrue);
      expect(container.read(studyProvider).activity, activity);
    },
  );
}
