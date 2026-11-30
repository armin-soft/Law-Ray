import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:partove_ghanoun/main.dart';
import 'package:partove_ghanoun/adaptive.dart';
import 'package:partove_ghanoun/models.dart';
import 'package:partove_ghanoun/providers.dart';
import 'package:partove_ghanoun/quiz.dart';
import 'package:partove_ghanoun/reader.dart';
import 'package:partove_ghanoun/study_screens.dart';

class QuietAdaptiveSpeech extends SpeechService {
  @override
  Future<bool> speak(String text) async => true;
  @override
  Future<void> stop() async {}
}

void main() {
  final data = Content.decode(
    File('test/fixtures/content.json').readAsStringSync(),
  );
  Future<void> show(
    WidgetTester tester,
    Size size,
    double scale, {
    Widget? screen,
  }) async {
    final originalErrorHandler = FlutterError.onError;
    FlutterError.onError = (details) {
      debugPrint('ADAPTIVE ERROR: ${details.toString()}');
      originalErrorHandler?.call(details);
    };
    addTearDown(() => FlutterError.onError = originalErrorHandler);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          preferencesProvider.overrideWithValue(prefs),
          contentProvider.overrideWith((ref) async => data),
          speechProvider.overrideWithValue(QuietAdaptiveSpeech()),
        ],
        child: screen == null
            ? const PartoveGhanounApp()
            : MaterialApp(
                locale: const Locale('fa'),
                supportedLocales: const [Locale('fa')],
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                home: screen,
              ),
      ),
    );
    await tester.pumpAndSettle();
  }

  final sizes = <Size>[
    const Size(320, 568),
    const Size(360, 800),
    const Size(412, 915),
    const Size(600, 960),
    const Size(800, 1280),
    const Size(1280, 800),
    const Size(568, 320),
    const Size(1000, 600),
  ];
  for (final size in sizes) {
    for (final scale in [1.0, 2.0]) {
      testWidgets(
        'shell pages fit ${size.width} x ${size.height} at font $scale',
        (tester) async {
          await show(tester, size, scale);
          expect(
            tester.takeException(),
            isNull,
            reason: 'Dashboard at $size / $scale',
          );
          for (final page in [1, 2, 3, 5, 0]) {
            final destination = find.byKey(ValueKey('nav-$page'));
            await tester.ensureVisible(destination);
            await tester.pumpAndSettle();
            await tester.tap(destination);
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: 'Page $page at $size / $scale',
            );
            final scroll = find
                .descendant(
                  of: find.byType(LearningShell),
                  matching: find.byWidgetPredicate(
                    (w) => w is SingleChildScrollView || w is ListView,
                  ),
                )
                .last;
            await tester.drag(scroll, const Offset(0, -1100));
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: 'Scrolled page $page at $size / $scale',
            );
          }
        },
      );
    }
  }
  final screens = <({String label, Widget screen})>[
    (label: 'reader', screen: LegalReader(laws: data.laws)),
    (label: 'custom quiz', screen: CustomExamScreen(data: data)),
    (label: 'planner', screen: const PlannerScreen()),
    (label: 'focus', screen: const FocusScreen()),
    (label: 'insights', screen: const InsightsScreen()),
    (label: 'notebook', screen: const NotebookScreen()),
    (label: 'backup', screen: const BackupScreen()),
    (label: 'flashcards', screen: FlashcardsScreen(data: data)),
    (
      label: 'quiz',
      screen: QuizScreen(
        exam: data.exams.first,
        data: data,
        questionOverride: data.questions.take(3).toList(),
      ),
    ),
    (
      label: 'result',
      screen: ResultScreen(
        result: ExamResult(
          examId: data.exams.first.id,
          title: data.exams.first.title,
          total: 3,
          answers: const [],
          date: DateTime(2026, 11, 28),
          questions: data.questions.take(3).toList(),
        ),
        data: data,
      ),
    ),
  ];
  for (final size in [
    const Size(320, 568),
    const Size(568, 320),
    const Size(800, 1280),
  ]) {
    for (final entry in screens) {
      testWidgets('${entry.label} fits $size with large text', (tester) async {
        await show(tester, size, 2, screen: entry.screen);
        expect(tester.takeException(), isNull, reason: entry.label);
        final scroll = find.byWidgetPredicate(
          (w) => w is SingleChildScrollView || w is ListView,
        );
        if (scroll.evaluate().isNotEmpty) {
          await tester.drag(scroll.first, const Offset(0, -900));
          await tester.pumpAndSettle();
        }
        expect(
          tester.takeException(),
          isNull,
          reason: '${entry.label} scrolled',
        );
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
      });
    }
  }
  testWidgets('resizing a phone to tablet retains the selected page', (
    tester,
  ) async {
    await show(tester, const Size(360, 800), 1);
    await tester.tap(find.byKey(const ValueKey('nav-2')));
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(1280, 800);
    await tester.pumpAndSettle();
    expect(find.byType(LibraryPage), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    tester.view.physicalSize = const Size(600, 960);
    await tester.pumpAndSettle();
    expect(find.byType(LibraryPage), findsOneWidget);
    expect(find.byKey(const ValueKey('nav-4')), findsOneWidget);
    tester.view.physicalSize = const Size(360, 800);
    await tester.pumpAndSettle();
    expect(find.byType(LibraryPage), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'planner editor stays scrollable above the keyboard on a small phone',
    (tester) async {
      await show(
        tester,
        const Size(320, 568),
        2,
        screen: const PlannerScreen(),
      );
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      tester.view.viewInsets = const FakeViewPadding(bottom: 240);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      expect(find.byType(TextFormField), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('adaptive columns honor font scaling and local width', (
    tester,
  ) async {
    late int columns;
    await show(
      tester,
      const Size(800, 1280),
      2,
      screen: Builder(
        builder: (context) {
          columns = adaptiveColumns(context, 500, minimumWidth: 200);
          return const SizedBox();
        },
      ),
    );
    expect(columns, 1);
  });
}
