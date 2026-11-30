import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:partove_ghanoun/models.dart';
import 'package:partove_ghanoun/providers.dart';
import 'package:partove_ghanoun/reader.dart';

class QuietRebuildSpeech extends SpeechService {
  @override
  Future<bool> speak(String text) async => true;
  @override
  Future<void> stop() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const first = Law(
    id: 1,
    folder: 'تست',
    title: 'مدرک نخست',
    text: 'متن نخست',
    note: '',
  );
  const second = Law(
    id: 2,
    folder: 'تست',
    title: 'مدرک دوم',
    text: 'متن دوم',
    note: '',
  );

  testWidgets(
    'parent rebuild preserves reader position while explicit jumps still work',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final revision = ValueNotifier<int>(0);
      addTearDown(revision.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesProvider.overrideWithValue(prefs),
            speechProvider.overrideWithValue(QuietRebuildSpeech()),
          ],
          child: MaterialApp(
            home: ValueListenableBuilder<int>(
              valueListenable: revision,
              builder: (_, value, child) => LegalReader(
                laws: [first, second],
                initialId: value == 2 ? second.id : first.id,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('ماده بعدی'));
      await tester.pumpAndSettle();
      expect(find.text(second.title), findsOneWidget);
      revision.value = 1;
      await tester.pumpAndSettle();
      expect(find.text(second.title), findsOneWidget);
      expect(find.text(first.title), findsNothing);
      revision.value = 2;
      await tester.pumpAndSettle();
      revision.value = 3;
      await tester.pumpAndSettle();
      expect(find.text(first.title), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'removal of the current document safely selects an available document',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final laws = ValueNotifier<List<Law>>([first, second]);
      addTearDown(laws.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesProvider.overrideWithValue(prefs),
            speechProvider.overrideWithValue(QuietRebuildSpeech()),
          ],
          child: MaterialApp(
            home: ValueListenableBuilder<List<Law>>(
              valueListenable: laws,
              builder: (_, value, child) =>
                  LegalReader(laws: value, initialId: first.id),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('ماده بعدی'));
      await tester.pumpAndSettle();
      laws.value = [first];
      await tester.pumpAndSettle();
      expect(find.text(first.title), findsOneWidget);
      laws.value = [];
      await tester.pumpAndSettle();
      expect(find.text('متنی برای مطالعه موجود نیست.'), findsOneWidget);
      laws.value = [second];
      await tester.pumpAndSettle();
      expect(find.text(second.title), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
