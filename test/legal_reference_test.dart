import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:partove_ghanoun/main.dart';
import 'package:partove_ghanoun/models.dart';
import 'package:partove_ghanoun/providers.dart';
import 'package:partove_ghanoun/legal_links.dart';
import 'package:partove_ghanoun/legal_services.dart';
import 'package:partove_ghanoun/reader.dart';
import 'package:partove_ghanoun/quiz.dart';
import 'package:partove_ghanoun/search_catalog.dart';

// Synthetic strings for structural tests only, never application assets.
Map<String, dynamic> bank() => {
  'questions': [
    {
      'id': 1,
      'subject': 'تست',
      'text': 'پرسش ساختاری',
      'options': ['الف', 'ب', 'ج', 'د'],
      'answer': 0,
      'explanation': '',
      'lawIds': [1],
    },
    {
      'id': 2,
      'subject': 'تست',
      'text': 'پرسش بدون پیوند',
      'options': ['الف', 'ب', 'ج', 'د'],
      'answer': 0,
      'explanation': '',
    },
  ],
  'exams': [],
  'books': [],
  'laws': [
    {
      'id': 1,
      'folder': 'پوشه تست',
      'title': 'مدرک نخست',
      'text': 'متن ساختاری نخست',
      'note': '',
      'number': '10',
    },
    {
      'id': 2,
      'folder': 'پوشه تست',
      'title': 'رای پیوند دار',
      'text': 'متن ساختاری دوم',
      'note': '',
      'kind': 'judgment',
      'year': 1403,
      'number': '812',
      'relatedLawIds': [1],
    },
    {
      'id': 3,
      'folder': 'پوشه تست',
      'title': 'نظر بدون پیوند',
      'text': 'متن ساختاری سوم',
      'note': '',
      'kind': 'advisory',
      'year': 1402,
    },
  ],
};
Content decode(Map<String, dynamic> value) => Content.decode(jsonEncode(value));

void main() {
  test(
    'old banks retain statute default and new document fields normalize digits',
    () {
      final data = decode(bank());
      expect(data.laws.first.kind, LegalDocumentKind.statute);
      expect(data.laws[1].kind, LegalDocumentKind.judgment);
      expect(data.laws[1].number, '۸۱۲');
      expect(data.laws[1].year, 1403);
      expect(data.questions[1].lawIds, isEmpty);
      expect(Question.fromJson(data.questions.first.toJson()).lawIds, [1]);
    },
  );
  test(
    'explicit links are bidirectional for documents, never guessed for questions',
    () {
      final data = decode(bank());
      expect(linkedDocuments(data, data.laws.first).map((l) => l.id), [2]);
      expect(linkedDocuments(data, data.laws[1]).map((l) => l.id), [1]);
      expect(linkedDocuments(data, data.laws[2]), isEmpty);
      expect(linkedQuestions(data, 1).map((q) => q.id), [1]);
      expect(linkedQuestions(data, 3), isEmpty);
    },
  );
  test(
    'reference numbers, kinds and years are indexed with Persian digit normalization',
    () {
      final catalog = SearchCatalog(decode(bank()), []);
      expect(catalog.find('812').single.id, '2');
      expect(catalog.find('۱۴۰۳').single.id, '2');
      expect(catalog.find('نظریات مشورتی').single.id, '3');
    },
  );
  test('long document titles cannot break linked quiz persistence', () {
    final long = Law(
      id: 9,
      folder: 'تست',
      title: 'عنوان بسیار طولانی ' * 30,
      text: 'متن تست',
      note: '',
    );
    final exam = linkedPracticeExam(long);
    expect(exam.title.length, lessThanOrEqualTo(160));
    expect(exam.subtitle, long.title);
    expect(Exam.fromJson(exam.toJson()).id, 'linked-9');
  });
  for (final value in [
    'unknownKind',
    'missingLink',
    'duplicateLink',
    'selfLink',
    'badYear',
    'badNumber',
    'missingQuestionLink',
    'tooManyLinks',
  ]) {
    test('invalid reference metadata rejected: $value', () {
      final json = bank();
      final law = (json['laws'] as List)[1] as Map<String, dynamic>;
      switch (value) {
        case 'unknownKind':
          law['kind'] = 'guess';
        case 'missingLink':
          law['relatedLawIds'] = [999];
        case 'duplicateLink':
          law['relatedLawIds'] = [1, 1];
        case 'selfLink':
          law['relatedLawIds'] = [2];
        case 'badYear':
          law['year'] = 1000;
        case 'badNumber':
          law['number'] = 'x' * 81;
        case 'missingQuestionLink':
          (json['questions'] as List).first['lawIds'] = [999];
        case 'tooManyLinks':
          law['relatedLawIds'] = List.filled(101, 1);
      }
      expect(() => decode(json), throwsFormatException);
    });
  }

  Future<void> show(
    WidgetTester tester,
    Widget child, {
    Content? content,
    Size size = const Size(390, 844),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          preferencesProvider.overrideWithValue(preferences),
          if (content != null)
            contentProvider.overrideWith((ref) async => content),
        ],
        child: MaterialApp(
          home: Directionality(textDirection: TextDirection.rtl, child: child),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('document type and year filters compose with number search', (
    tester,
  ) async {
    final data = decode(bank());
    await show(tester, Scaffold(body: LawDirectoryView(data: data)));
    await tester.tap(find.widgetWithText(ChoiceChip, 'آراء وحدت رویه'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('directory-law-1')), findsNothing);
    expect(find.byKey(const ValueKey('directory-law-2')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('directory-year')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('۱۴۰۳').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('directory-query')),
      '812',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('directory-law-2')), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('directory-query')),
      '999',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('directory-law-2')), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'contents sheet filters normalized digits and selects exact index',
    (tester) async {
      final data = decode(bank());
      await show(tester, Scaffold(body: DocumentJumpSheet(laws: data.laws)));
      await tester.enterText(find.byType(TextField), '812');
      await tester.pumpAndSettle();
      expect(find.text('رای پیوند دار'), findsOneWidget);
      expect(find.text('مدرک نخست'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets('reader contents fits keyboard and doubled text at $size', (
      tester,
    ) async {
      final data = decode(bank());
      await show(
        tester,
        LegalReader(laws: data.laws),
        content: data,
        size: size,
      );
      await tester.tap(find.byTooltip('رفتن به ماده یا مدرک'));
      await tester.pumpAndSettle();
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.view.viewInsets = const FakeViewPadding(bottom: 180);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      expect(find.byType(DocumentJumpSheet), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets(
    'reader contents selection navigates to the exact linked number',
    (tester) async {
      final data = decode(bank());
      await show(tester, LegalReader(laws: data.laws), content: data);
      await tester.tap(find.byTooltip('رفتن به ماده یا مدرک'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '812');
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(DocumentJumpSheet),
          matching: find.text('رای پیوند دار'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(DocumentJumpSheet), findsNothing);
      expect(find.text('رای پیوند دار'), findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(LegalReader)),
      );
      expect(container.read(preferencesControllerProvider).read, contains(2));
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'linked practice opens real quiz with only explicitly linked questions',
    (tester) async {
      final data = decode(bank());
      await show(
        tester,
        Scaffold(body: LegalLinks(law: data.laws.first)),
        content: data,
      );
      expect(find.text('رای پیوند دار'), findsOneWidget);
      expect(find.text('نظر بدون پیوند'), findsNothing);
      await tester.tap(find.text('تمرین ۱ سوال مرتبط'));
      await tester.pumpAndSettle();
      final quiz = tester.widget<QuizScreen>(find.byType(QuizScreen));
      expect(quiz.questionOverride!.map((q) => q.id), [1]);
      expect(tester.takeException(), isNull);
      // Dispose the active countdown timer.
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'stale bank objects cannot acquire links from replacement bank IDs',
    (tester) async {
      final old = decode(bank());
      final replacement = decode(bank());
      await show(
        tester,
        Scaffold(body: LegalLinks(law: old.laws.first)),
        content: replacement,
      );
      expect(find.text('مدارک و سوالات مرتبط'), findsNothing);
    },
  );
  testWidgets('legal home has usable empty category and a real import action', (
    tester,
  ) async {
    var imports = 0;
    const data = Content(questions: [], exams: [], laws: [], books: []);
    await show(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          child: LegalServices(data: data, onManage: () => imports++),
        ),
      ),
    );
    await tester.tap(find.text('آراء وحدت رویه'));
    await tester.pumpAndSettle();
    expect(find.byType(LawDirectoryView), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'منبع و ورود محتوا'));
    await tester.pumpAndSettle();
    expect(imports, 1);
    expect(tester.takeException(), isNull);
  });
}
