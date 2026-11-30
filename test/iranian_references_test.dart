import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:partove_ghanoun/iranian_references.dart';
import 'package:partove_ghanoun/main.dart';
import 'package:partove_ghanoun/models.dart';

void main() {
  test(
    'curated bibliography is distinct from study content and has HTTPS sources',
    () {
      expect(iranianReferences.length, 4);
      expect(iranianReferences.map((b) => b.id).toSet().length, 4);
      for (final book in iranianReferences) {
        final url = Uri.parse(book.url);
        expect(url.scheme, 'https');
        expect(url.host, isNotEmpty);
        expect(url.userInfo, isEmpty);
        expect(book.author, isNotEmpty);
        expect(book.publisher, isNotEmpty);
        expect(
          book.bibliography,
          contains('متن کتاب و سوالات ناشر در اپ موجود نیست'),
        );
        expect(
          '${book.title} ${book.author} ${book.publisher}',
          isNot(contains('\u200c')),
        );
      }
    },
  );
  test(
    'search covers authors, publishers and subjects without inventing results',
    () {
      expect(findIranianReferences('شمس').length, 2);
      expect(findIranianReferences('میزان').single.id, 'safaei-emami-family');
      expect(findIranianReferences('خالقي').single.author, 'علی خالقی');
      expect(findIranianReferences('شمس', subject: 'حقوق خانواده'), isEmpty);
      expect(findIranianReferences('', subject: 'حقوق خانواده').length, 1);
    },
  );

  Future<void> show(
    WidgetTester tester,
    Widget screen, {
    Size size = const Size(390, 844),
    double scale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fa'),
        supportedLocales: const [Locale('fa')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: screen,
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('library exposes Iranian references without a content bank', (
    tester,
  ) async {
    const empty = Content(questions: [], exams: [], laws: [], books: []);
    await show(
      tester,
      const Scaffold(
        body: SingleChildScrollView(child: LibraryPage(data: empty)),
      ),
    );
    await tester.tap(find.text('کتاب های اساتید ایرانی'));
    await tester.pumpAndSettle();
    expect(find.byType(IranianReferencesScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('search and subject filter combine with honest no-result state', (
    tester,
  ) async {
    await show(tester, const IranianReferencesScreen());
    await tester.enterText(
      find.byKey(const ValueKey('reference-query')),
      'شمس',
    );
    await tester.pumpAndSettle();
    expect(find.text('۲ منبع'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'حقوق خانواده'));
    await tester.pumpAndSettle();
    expect(find.text('۰ منبع'), findsOneWidget);
    expect(find.text('منبعی با این عبارت و موضوع پیدا نشد.'), findsOneWidget);
  });
  testWidgets(
    'copy action copies fetched source URL rather than a book download',
    (tester) async {
      final copied = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData')
            copied.add((call.arguments as Map)['text'] as String);
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await show(tester, const IranianReferencesScreen());
      await tester.enterText(
        find.byKey(const ValueKey('reference-query')),
        'خالقی',
      );
      await tester.pumpAndSettle();
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      final button = find.text('کپی پیوند معرفی و تهیه');
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(copied, ['https://pub.sdil.ac.ir/book_402823.html']);
      expect(find.text('پیوند صفحه معرفی کپی شد.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  for (final size in [
    const Size(320, 568),
    const Size(568, 320),
    const Size(1280, 800),
  ]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets(
        'reference catalog fits $size at scale $scale with keyboard',
        (tester) async {
          await show(
            tester,
            const IranianReferencesScreen(),
            size: size,
            scale: scale,
          );
          tester.view.viewInsets = const FakeViewPadding(bottom: 180);
          addTearDown(tester.view.resetViewInsets);
          await tester.enterText(
            find.byKey(const ValueKey('reference-query')),
            'صفایی',
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final scroll = find.byType(Scrollable).first;
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('reference-safaei-emami-family')),
            200,
            scrollable: scroll,
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
