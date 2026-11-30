import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:partove_ghanoun/models.dart';
import 'package:partove_ghanoun/providers.dart';
import 'package:partove_ghanoun/exam_home.dart';
import 'package:partove_ghanoun/exam_session_provider.dart';
import 'package:partove_ghanoun/law_commentary.dart';
import 'package:partove_ghanoun/quiz.dart';
import 'package:partove_ghanoun/reader.dart';

class RecordingCommentarySpeech extends SpeechService {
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
  final fixture = Content.decode(
    File('test/fixtures/content.json').readAsStringSync(),
  );
  const law = Law(
    id: 1,
    folder: 'پوشه تست',
    title: 'عنوان تست',
    text: 'متن مستقل قانون',
    note: 'توضیح ساختاری برای تست',
    citation: 'ارجاع قانون',
    noteCitation: 'ارجاع مستقل کتاب، صفحه ۱۲',
    noteSourceUrl: 'https://example.org/book',
  );
  final speech = RecordingCommentarySpeech();
  Future<void> show(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    speech.spoken.clear();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          preferencesProvider.overrideWithValue(prefs),
          speechProvider.overrideWithValue(speech),
        ],
        child: MaterialApp(
          home: Directionality(textDirection: TextDirection.rtl, child: child),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  test(
    'commentary provenance is independent, optional for legacy banks and normalized',
    () {
      final json = {
        'id': 1,
        'folder': 'تست',
        'title': 'تست',
        'text': 'متن',
        'note': 'شرح',
        'citation': 'ارجاع قانون',
        'noteCitation': 'کتاب صفحه 12',
        'noteSourceUrl': 'https://example.org/book',
      };
      final parsed = Law.fromJson(json);
      expect(parsed.citation, 'ارجاع قانون');
      expect(parsed.noteCitation, 'کتاب صفحه ۱۲');
      expect(parsed.noteSourceUrl, 'https://example.org/book');
      json.remove('noteCitation');
      json.remove('noteSourceUrl');
      expect(Law.fromJson(json).noteCitation, isEmpty);
    },
  );
  for (final invalid in [
    'http://example.org',
    'https://user:password@example.org',
  ]) {
    test('insecure commentary source rejected: $invalid', () {
      final json =
          jsonDecode(File('test/fixtures/content.json').readAsStringSync())
              as Map<String, dynamic>;
      json['metadata'] = {
        'schemaVersion': 2,
        'kind': 'provided',
        'id': 'test',
        'title': 'تست',
        'publisher': 'تست',
        'asOf': '2026-11-28',
        'sourceDescription': 'تست',
        'rights': 'فقط تست',
      };
      for (final item in [
        ...json['laws'] as List,
        ...json['questions'] as List,
      ]) {
        item['citation'] = 'ارجاع ساختاری تست';
      }
      (json['laws'] as List).first['noteSourceUrl'] = invalid;
      expect(
        () => Content.decode(jsonEncode(json), requireProvenance: true),
        throwsFormatException,
      );
    });
  }
  testWidgets(
    'commentary and independent source stay hidden until explicitly opened',
    (tester) async {
      await show(
        tester,
        const Scaffold(
          body: SingleChildScrollView(child: LawCommentary(law: law)),
        ),
      );
      expect(find.text(law.note), findsNothing);
      expect(find.text('منبع تفسیر: ${law.noteCitation}'), findsNothing);
      await tester.tap(find.text('تفسیر و توضیح ماده'));
      await tester.pumpAndSettle();
      expect(find.text(law.note), findsOneWidget);
      expect(find.text('منبع تفسیر: ${law.noteCitation}'), findsOneWidget);
      await tester.tap(find.text('خواندن تفسیر و منبع'));
      await tester.pumpAndSettle();
      expect(speech.spoken.single, contains(law.note));
      expect(speech.spoken.single, contains(law.noteCitation));
    },
  );
  testWidgets(
    'missing commentary remains an honest empty state without fabricated source',
    (tester) async {
      await show(
        tester,
        const Scaffold(
          body: LawCommentary(
            law: Law(id: 2, folder: 'تست', title: 'تست', text: 'متن', note: ''),
          ),
        ),
      );
      expect(find.byType(ExpansionTile), findsNothing);
      expect(find.textContaining('هنوز تفسیر مستند وارد نشده'), findsOneWidget);
    },
  );
  testWidgets('reading legislation never includes a collapsed interpretation', (
    tester,
  ) async {
    await show(tester, const LegalReader(laws: [law]));
    await tester.tap(find.byTooltip('خواندن متن ماده'));
    await tester.pumpAndSettle();
    expect(speech.spoken.single, contains(law.text));
    expect(speech.spoken.single, isNot(contains(law.note)));
  });
  testWidgets(
    'quiz home starts an actual bank exam, not a personal focus session',
    (tester) async {
      await show(
        tester,
        Scaffold(
          body: SingleChildScrollView(
            child: ExamHome(data: fixture, onManage: () {}),
          ),
        ),
      );
      await tester.tap(find.text('شروع آزمون'));
      await tester.pumpAndSettle();
      expect(find.byType(QuizScreen), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets('empty quiz home opens real bank management action', (
    tester,
  ) async {
    var managed = false;
    const data = Content(questions: [], exams: [], laws: [], books: []);
    await show(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          child: ExamHome(data: data, onManage: () => managed = true),
        ),
      ),
    );
    await tester.tap(find.text('افزودن بانک سوال'));
    await tester.pumpAndSettle();
    expect(managed, isTrue);
    expect(find.byType(QuizScreen), findsNothing);
  });
  final keys = [
    LogicalKeyboardKey.digit1,
    LogicalKeyboardKey.digit2,
    LogicalKeyboardKey.digit3,
    LogicalKeyboardKey.digit4,
  ];
  for (var i = 0; i < 4; i++) {
    testWidgets(
      'keyboard option ${i + 1} locks immediately and advances after answer feedback',
      (tester) async {
        final questions = fixture.questions.take(2).toList();
        await show(
          tester,
          QuizScreen(
            exam: fixture.exams.first,
            data: fixture,
            questionOverride: questions,
          ),
        );
        await tester.sendKeyEvent(keys[i]);
        await tester.pump();
        final container = ProviderScope.containerOf(
          tester.element(find.byType(QuizScreen)),
        );
        expect(container.read(activeExamProvider)!.answers.single.selected, i);
        await tester.sendKeyEvent(keys[(i + 1) % 4]);
        await tester.pump();
        expect(container.read(activeExamProvider)!.answers.length, 1);
        expect(find.text('سوال ۱ از ۲'), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 1600));
        await tester.pumpAndSettle();
        expect(find.text('سوال ۲ از ۲'), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
