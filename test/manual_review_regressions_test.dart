import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:partove_ghanoun/main.dart';
import 'package:partove_ghanoun/quiz.dart';
import 'package:partove_ghanoun/storage.dart' show activeExamKey;
import 'package:partove_ghanoun/legal_services.dart';
import 'package:partove_ghanoun/models.dart';
import 'package:partove_ghanoun/providers.dart';
import 'package:partove_ghanoun/study_models.dart';
import 'package:partove_ghanoun/study_provider.dart';
import 'package:partove_ghanoun/study_screens.dart';

class FocusWriteFailure extends Fake implements SharedPreferences {
  FocusWriteFailure(this.delegate);
  final SharedPreferences delegate;
  bool fail = true;
  @override
  String? getString(String key) => delegate.getString(key);
  @override
  Future<bool> setString(String key, String value) async {
    if (fail) return false;
    return delegate.setString(key, value);
  }
}

class DelayedExamWrite extends Fake implements SharedPreferences {
  DelayedExamWrite(this.delegate);
  final SharedPreferences delegate;
  final gate = Completer<void>();
  @override
  Object? get(String key) => delegate.get(key);
  @override
  String? getString(String key) => delegate.getString(key);
  @override
  Future<bool> setString(String key, String value) async {
    if (key == activeExamKey) await gate.future;
    return delegate.setString(key, value);
  }
}

class ReviewSpeech extends SpeechService {
  final spoken = <String>[];
  @override
  Future<bool> speak(String text) async {
    spoken.add(text);
    return true;
  }

  @override
  Future<void> stop() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const law = Law(
    id: 10,
    folder: 'فقط تست',
    title: 'عنوان ساختاری',
    text: 'متن ساختاری قانون',
    note: 'توضیح ساختاری مستقل',
    citation: 'ارجاع سند',
    sourceUrl: 'https://example.test/law',
    noteCitation: 'ارجاع مستقل تفسیر',
    noteSourceUrl: 'https://example.test/commentary',
  );
  const data = Content(questions: [], exams: [], books: [], laws: [law]);
  final speech = ReviewSpeech();
  Future<void> show(
    WidgetTester tester,
    Widget child, {
    Size size = const Size(390, 844),
    double scale = 1,
    Map<String, Object> initial = const {},
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    SharedPreferences.setMockInitialValues(initial);
    final prefs = await SharedPreferences.getInstance();
    speech.spoken.clear();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          preferencesProvider.overrideWithValue(prefs),
          speechProvider.overrideWithValue(speech),
        ],
        child: MaterialApp(
          locale: const Locale('fa'),
          supportedLocales: const [Locale('fa')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: child,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  test(
    'focus completion write failure is handled and retry persists once on the original day',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = FocusWriteFailure(prefs);
      var now = DateTime(2026, 11, 28, 23, 58);
      final c = ProviderContainer(
        overrides: [
          preferencesProvider.overrideWithValue(store),
          studyNowProvider.overrideWithValue(() => now),
        ],
      );
      addTearDown(c.dispose);
      final clock = c.read(focusClockProvider.notifier);
      clock.configure(1);
      clock.start();
      now = now.add(const Duration(minutes: 1));
      clock.synchronize();
      expect(c.read(focusClockProvider).saving, isTrue);
      await c.read(studyProvider.notifier).flush();
      await Future<void>.delayed(Duration.zero);
      expect(c.read(focusClockProvider).saveError, isTrue);
      final id = c.read(focusClockProvider).id;
      clock.reset();
      clock.start();
      clock.configure(25);
      expect(c.read(focusClockProvider).id, id);
      expect(c.read(focusClockProvider).minutes, 1);
      expect(prefs.getString('study_v1'), isNull);
      store.fail = false;
      now = now.add(const Duration(days: 1));
      await clock.persistCompletion();
      await clock.persistCompletion();
      final restored = StudyState.fromJson(
        jsonDecode(prefs.getString('study_v1')!) as Map<String, dynamic>,
      );
      expect(c.read(focusClockProvider).saveError, isFalse);
      expect(restored.focusLogs, hasLength(1));
      expect(restored.focusLogs.single.id, id);
      expect(restored.focusLogs.single.date.day, 28);
      expect(restored.activity.values.single, 1);
    },
  );

  test('legacy restore never attaches numeric IDs to a different bank', () {
    final backup = BackupData(
      study: StudyState(
        notes: [
          StudyNote(
            id: 'law-10',
            title: 'یادداشت',
            body: 'متن شخصی',
            updatedAt: DateTime(2026),
            lawId: 10,
          ),
        ],
        reviews: {10: ReviewProgress(lawId: 10, due: DateTime(2026))},
        lastLawId: 10,
      ),
      saved: {10},
      read: {10},
      history: [],
      large: true,
    );
    final restored = detachedBackup(BackupData.decode(backup.encode()));
    expect(restored.saved, isEmpty);
    expect(restored.read, isEmpty);
    expect(restored.study.reviews, isEmpty);
    expect(restored.study.lastLawId, isNull);
    expect(restored.study.notes.single.body, 'متن شخصی');
    expect(restored.study.notes.single.lawId, isNull);
    expect(restored.large, isTrue);
    expect(backup.study.notes.single.lawId, 10);
  });

  test('collection export retains separate law and commentary provenance', () {
    const book = LawBook(
      id: 'test',
      title: 'مجموعه تست',
      subtitle: '',
      author: 'تست',
      folder: 'فقط تست',
      color: 'green',
    );
    final text = collectionText(book, data);
    expect(text, contains('ارجاع قانون: ${law.citation}'));
    expect(text, contains('منبع تفسیر: ${law.noteCitation}'));
    expect(text, contains(law.sourceUrl));
    expect(text, contains(law.noteSourceUrl));
  });

  testWidgets(
    'flashcard reveal does not reveal or read the collapsed commentary',
    (tester) async {
      await show(tester, const FlashcardsScreen(data: data));
      await tester.tap(find.text('نمایش متن و تفسیر'));
      await tester.pumpAndSettle();
      expect(find.text(law.text), findsOneWidget);
      expect(find.text(law.note), findsNothing);
      expect(find.text('منبع تفسیر: ${law.noteCitation}'), findsNothing);
      final read = find.text('خواندن کارت');
      await tester.ensureVisible(read);
      await tester.pumpAndSettle();
      await tester.tap(read);
      await tester.pumpAndSettle();
      expect(speech.spoken.single, contains(law.text));
      expect(speech.spoken.single, isNot(contains(law.note)));
      final expand = find.text('تفسیر و توضیح ماده');
      await tester.ensureVisible(expand);
      await tester.pumpAndSettle();
      await tester.tap(expand);
      await tester.pumpAndSettle();
      expect(find.text(law.note), findsOneWidget);
      expect(find.text('منبع تفسیر: ${law.noteCitation}'), findsOneWidget);
    },
  );

  testWidgets('questions-only bank can create an exam from the exams page', (
    tester,
  ) async {
    final fixture = Content.decode(
      File('test/fixtures/content.json').readAsStringSync(),
    );
    final questionsOnly = Content(
      questions: fixture.questions,
      exams: [],
      books: [],
      laws: [],
    );
    await show(
      tester,
      Scaffold(
        body: SingleChildScrollView(child: ExamsPage(data: questionsOnly)),
      ),
    );
    await tester.tap(find.text('ساخت آزمون شخصی'));
    await tester.pumpAndSettle();
    expect(find.byType(CustomExamScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'empty legal category and import action scroll on short landscape with doubled text',
    (tester) async {
      var imports = 0;
      const empty = Content(questions: [], exams: [], laws: [], books: []);
      await show(
        tester,
        Scaffold(
          body: SingleChildScrollView(
            child: LegalServices(data: empty, onManage: () => imports++),
          ),
        ),
        size: const Size(568, 320),
        scale: 2,
      );
      final category = find.text('آراء وحدت رویه');
      await tester.ensureVisible(category);
      await tester.pumpAndSettle();
      await tester.tap(category);
      await tester.pumpAndSettle();
      final action = find.widgetWithText(TextButton, 'منبع و ورود محتوا');
      await tester.ensureVisible(action);
      await tester.pumpAndSettle();
      await tester.tap(action);
      await tester.pumpAndSettle();
      expect(imports, 1);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'a new law note cannot overwrite a detached old bank note with the same law number',
    (tester) async {
      final old = StudyNote(
        id: 'law-10',
        title: 'یادداشت بانک قدیمی',
        body: 'متن حفظ شده',
        updatedAt: DateTime(2026),
      );
      await show(
        tester,
        Scaffold(
          body: Consumer(
            builder: (context, ref, _) => TextButton(
              onPressed: () => editStudyNote(context, ref, law: law),
              child: const Text('edit'),
            ),
          ),
        ),
        initial: {
          'study_v1': jsonEncode(StudyState(notes: [old]).toJson()),
        },
      );
      await tester.tap(find.text('edit'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).last, 'متن جدید');
      final save = find.text('ذخیره یادداشت');
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();
      final prefs = await SharedPreferences.getInstance();
      final notes = StudyState.fromJson(
        jsonDecode(prefs.getString('study_v1')!) as Map<String, dynamic>,
      ).notes;
      expect(notes, hasLength(2));
      expect(notes.singleWhere((n) => n.id == old.id).body, old.body);
      expect(notes.singleWhere((n) => n.lawId == law.id).body, 'متن جدید');
      expect(notes.map((n) => n.id).toSet(), hasLength(2));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'back navigation cannot orphan an exam while its initial snapshot is writing',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = DelayedExamWrite(prefs);
      final fixture = Content.decode(
        File('test/fixtures/content.json').readAsStringSync(),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesProvider.overrideWithValue(store),
            speechProvider.overrideWithValue(speech),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          QuizScreen(exam: fixture.exams.first, data: fixture),
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(QuizScreen), findsOneWidget);
      final quizContext = tester.element(find.byType(QuizScreen));
      await Navigator.of(quizContext).maybePop();
      await tester.pump();
      expect(find.byType(QuizScreen), findsOneWidget);
      store.gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('سوال ۱ از ۵'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
