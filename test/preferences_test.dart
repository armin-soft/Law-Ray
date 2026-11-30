import 'dart:convert';
import 'dart:io';
import 'package:partove_ghanoun/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:partove_ghanoun/providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'one corrupt result cannot hide other validated historical answer keys',
    () async {
      final bank = Content.decode(
        File('test/fixtures/content.json').readAsStringSync(),
      );
      Map<String, dynamic> result(String title) => ExamResult(
        examId: 'test-only',
        title: title,
        total: 1,
        answers: const [],
        date: DateTime.utc(2026, 11, 28),
        questions: [bank.questions.first],
      ).toJson();
      final encoded = jsonEncode([
        result('کارنامه اول'),
        {'broken': true},
        null,
        result('کارنامه دوم'),
      ]);
      SharedPreferences.setMockInitialValues({'history': encoded});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [preferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);
      final restored = container.read(preferencesControllerProvider).history;
      expect(restored.map((r) => r.title), ['کارنامه اول', 'کارنامه دوم']);
      expect(
        restored.every(
          (r) => r.questions.single.text == bank.questions.first.text,
        ),
        isTrue,
      );
      // Reading does not overwrite the original record, including damaged entries.
      expect(prefs.getString('history'), encoded);
    },
  );
  test('wrong optional preference types cannot prevent startup', () async {
    SharedPreferences.setMockInitialValues({
      'audio': 'true',
      'large': 1,
      'contrast': true,
      'saved': 'broken',
      'read': ['10', 'not-an-id', '20'],
      'history': 123,
    });
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [preferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    final state = container.read(preferencesControllerProvider);
    expect(state.audio, isFalse);
    expect(state.large, isFalse);
    expect(state.contrast, isTrue);
    expect(state.saved, isEmpty);
    expect(state.read, {10, 20});
    expect(state.history, isEmpty);
    expect(prefs.get('saved'), 'broken');
  });
  test('bookmarks, reading and accessibility preferences persist', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [preferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    final controller = container.read(preferencesControllerProvider.notifier);
    await controller.toggleSaved(10);
    await controller.markRead(10);
    await controller.update(audio: true, large: true, contrast: true);
    expect(container.read(preferencesControllerProvider).saved, contains(10));
    expect(prefs.getStringList('read'), ['10']);
    expect(prefs.getBool('audio'), isTrue);
    final restored = ProviderContainer(
      overrides: [preferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(restored.dispose);
    expect(restored.read(preferencesControllerProvider).saved, contains(10));
    expect(restored.read(preferencesControllerProvider).large, isTrue);
    await controller.toggleSaved(10);
    expect(container.read(preferencesControllerProvider).saved, isEmpty);
  });
}
