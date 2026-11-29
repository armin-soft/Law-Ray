import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:partove_ghanoun/main.dart';
import 'package:partove_ghanoun/exam_draft.dart';
import 'package:partove_ghanoun/exam_session_provider.dart';
import 'package:partove_ghanoun/storage.dart' show activeExamKey;
import 'package:partove_ghanoun/study_models.dart';
import 'package:partove_ghanoun/models.dart';
import 'package:partove_ghanoun/providers.dart';
import 'package:partove_ghanoun/quiz.dart';
import 'package:partove_ghanoun/reader.dart';
import 'package:partove_ghanoun/study_screens.dart';

class SilentSpeech extends SpeechService {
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
    Widget child, {
    bool root = false,
    Map<String, Object> initial = const {},
    DateTime? now,
  }) async {
    SharedPreferences.setMockInitialValues(initial);
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          preferencesProvider.overrideWithValue(prefs),
          if (now != null) examNowProvider.overrideWithValue(() => now),
          contentProvider.overrideWith((ref) async => data),
          speechProvider.overrideWithValue(SilentSpeech()),
        ],
        child: root
            ? child
            : MaterialApp(
                locale: const Locale('fa'),
                supportedLocales: const [Locale('fa')],
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                home: child,
              ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Android shell opens the personal learning hub', (tester) async {
    await show(tester, const PartoveGhanounApp(), root: true);
    await tester.tap(find.byKey(const ValueKey('nav-5')));
    await tester.pumpAndSettle();
    expect(find.text('جعبه ابزار یادگیری'), findsOneWidget);
    expect(find.text('ذخیره محلی'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('custom exam starts with a real question snapshot', (
    tester,
  ) async {
    await show(tester, CustomExamScreen(data: data));
    final start = find.text('شروع آزمون ۵ سوالی');
    await tester.ensureVisible(start);
    await tester.tap(start);
    await tester.pumpAndSettle();
    final quiz = tester.widget<QuizScreen>(find.byType(QuizScreen));
    expect(quiz.questionOverride!.length, 5);
    expect(find.text('سوال ۱ از ۵'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
  testWidgets('flashcard answer stays hidden until explicitly revealed', (
    tester,
  ) async {
    await show(tester, FlashcardsScreen(data: data));
    expect(find.text(data.laws.first.text), findsNothing);
    await tester.tap(find.text('نمایش متن و تفسیر'));
    await tester.pumpAndSettle();
    expect(find.text(data.laws.first.text), findsOneWidget);
    final grade = find.text('به خاطر داشتم');
    await tester.ensureVisible(grade);
    await tester.tap(grade);
    await tester.pumpAndSettle();
    expect(find.text('کارت ۲ از ۱۲'), findsOneWidget);
  });
  testWidgets('notebook creates and persists a personal note', (tester) async {
    await show(tester, const NotebookScreen());
    await tester.tap(find.text('یادداشت تازه'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'یادداشت 1');
    await tester.enterText(find.byType(TextFormField).last, 'مرور ماده 10');
    final save = find.text('ذخیره یادداشت');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('یادداشت ۱'), findsOneWidget);
    expect(find.text('مرور ماده ۱۰'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('legal reader switches to night paper and navigates materials', (
    tester,
  ) async {
    await show(tester, LegalReader(laws: data.laws));
    expect(find.text(data.laws.first.title), findsOneWidget);
    await tester.tap(find.text('شب'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('ماده بعدی'));
    await tester.pumpAndSettle();
    expect(find.text(data.laws[1].title), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'interrupted quiz resumes at the first unanswered snapshot question',
    (tester) async {
      final now = DateTime.utc(2026, 11, 28, 10);
      final draft = ExamDraft(
        sessionId: '0123456789abcdef0123456789abcdef',
        exam: data.exams.first,
        questions: data.questions.take(3).toList(),
        startedAt: now,
        deadline: now.add(Duration(minutes: data.exams.first.minutes)),
      ).withAnswer(data.questions.first.answer, now);
      await show(
        tester,
        QuizScreen(exam: draft.exam, data: data, resumeDraft: draft),
        initial: {activeExamKey: draft.encode()},
        now: now,
      );
      expect(find.text('سوال ۲ از ۳'), findsOneWidget);
      expect(find.text(data.questions[1].text), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    },
  );
  testWidgets(
    'expired interrupted quiz opens a result instead of extending its deadline',
    (tester) async {
      final start = DateTime.utc(2026, 11, 28, 10);
      final draft = ExamDraft(
        sessionId: '0123456789abcdef0123456789abcdef',
        exam: data.exams.first,
        questions: data.questions.take(3).toList(),
        startedAt: start,
        deadline: start.add(Duration(minutes: data.exams.first.minutes)),
      );
      await show(
        tester,
        QuizScreen(exam: draft.exam, data: data, resumeDraft: draft),
        initial: {activeExamKey: draft.encode()},
        now: start.add(const Duration(days: 1)),
      );
      expect(find.byType(ResultScreen), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey(activeExamKey), isFalse);
      final history = jsonDecode(prefs.getString('history')!) as List;
      expect(history.length, 1);
      expect(history.single['answers'], isEmpty);
    },
  );
  testWidgets('deleted notebook entry can be restored with Undo', (
    tester,
  ) async {
    final note = StudyNote(
      id: 'undo-note',
      title: 'یادداشت آزمایشی',
      body: 'بدنه یادداشت',
      updatedAt: DateTime(2026, 11, 28),
    );
    await show(
      tester,
      const NotebookScreen(),
      initial: {
        'study_v1': jsonEncode(StudyState(notes: [note]).toJson()),
      },
    );
    final remove = find.byTooltip('حذف یادداشت');
    await tester.ensureVisible(remove);
    await tester.tap(remove);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'حذف'));
    await tester.pumpAndSettle();
    expect(find.text(note.title), findsNothing);
    await tester.tap(find.text('واگرد'));
    await tester.pumpAndSettle();
    expect(find.text(note.title), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    final restored = StudyState.fromJson(
      jsonDecode(prefs.getString('study_v1')!) as Map<String, dynamic>,
    );
    expect(restored.notes.single.id, note.id);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'retaining a quiz exits its guarded route and offers continuation on the next start',
    (tester) async {
      await show(tester, CustomExamScreen(data: data));
      final start = find.text('شروع آزمون ۵ سوالی');
      await tester.ensureVisible(start);
      await tester.tap(start);
      await tester.pumpAndSettle();
      expect(find.byType(QuizScreen), findsOneWidget);
      await tester.tap(find.byTooltip('خروج از آزمون'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('نگهداری و خروج'));
      await tester.pumpAndSettle();
      expect(find.byType(QuizScreen), findsNothing);
      final prefs = await SharedPreferences.getInstance();
      final draft = ExamDraft.decode(prefs.getString(activeExamKey)!);
      expect(draft.answers, isEmpty);
      await tester.ensureVisible(start);
      await tester.tap(start);
      await tester.pumpAndSettle();
      expect(find.text('یک آزمون ناتمام دارید'), findsOneWidget);
      await tester.tap(find.text('ادامه آزمون قبلی'));
      await tester.pumpAndSettle();
      expect(find.text('سوال ۱ از ۵'), findsOneWidget);
      expect(
        ExamDraft.decode(prefs.getString(activeExamKey)!).sessionId,
        draft.sessionId,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    },
  );
}
