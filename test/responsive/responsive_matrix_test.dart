import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:partove_ghanoun/main.dart';
import 'package:partove_ghanoun/models.dart';
import 'package:partove_ghanoun/providers.dart';
import 'package:partove_ghanoun/reader.dart';
import 'package:partove_ghanoun/search.dart';
import 'package:partove_ghanoun/study_models.dart';
import 'package:partove_ghanoun/study_screens.dart';

class ResponsiveSpeech extends SpeechService {
  @override
  Future<bool> speak(String text) async => true;
  @override
  Future<void> stop() async {}
}

// Logical Android window sizes, including resizable/large Android windows.
// No web or native desktop target is added by this test suite.
const windows = [
  Size(320, 568),
  Size(360, 800),
  Size(375, 812),
  Size(390, 844),
  Size(430, 932),
  Size(768, 1024),
  Size(1024, 768),
  Size(1280, 800),
  Size(1440, 900),
  Size(1920, 1080),
  Size(568, 320),
  Size(844, 390),
];

void main() {
  final data = Content.decode(
    File('test/fixtures/content.json').readAsStringSync(),
  );
  final now = DateTime.now();
  final personal = StudyState(
    name: 'نام طولانی برای بررسی چیدمان ابزارهای مطالعه',
    focusLogs: [
      for (var day = 0; day < 7; day++)
        for (var session = 0; session < 8; session++)
          FocusLog(
            id: 'only-test-$day-$session',
            date: DateTime(now.year, now.month, now.day - day),
            minutes: 180,
          ),
    ],
    notes: [
      StudyNote(
        id: 'personal',
        title: 'عنوان طولانی یادداشت شخصی برای بررسی بازچینی',
        body: 'متن شخصی فقط برای تست نرم افزار ' * 20,
        updatedAt: now,
      ),
    ],
  );
  setUpAll(() async {
    final loader = FontLoader('Vazirmatn')
      ..addFont(rootBundle.load('assets/fonts/Vazirmatn-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Vazirmatn-Bold.ttf'));
    await loader.load();
  });

  Future<void> show(
    WidgetTester tester,
    Size size,
    double scale, {
    Widget? screen,
    bool bank = true,
    bool populated = false,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    SharedPreferences.setMockInitialValues(
      populated ? {'study_v1': jsonEncode(personal.toJson())} : {},
    );
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          preferencesProvider.overrideWithValue(prefs),
          speechProvider.overrideWithValue(ResponsiveSpeech()),
          contentProvider.overrideWith((ref) async {
            if (!bank) throw const FormatException('No bank in this test.');
            return data;
          }),
        ],
        child: screen == null
            ? const PartoveGhanounApp()
            : MaterialApp(
                locale: const Locale('fa'),
                supportedLocales: const [Locale('fa')],
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                theme: ThemeData(useMaterial3: true, fontFamily: 'Vazirmatn'),
                home: screen,
              ),
      ),
    );
    await tester.pumpAndSettle();
  }

  void noLayoutError(WidgetTester tester, String context) {
    // Includes RenderFlex overflow, invalid constraints and layout exceptions.
    expect(tester.takeException(), isNull, reason: context);
  }

  for (final window in windows) {
    for (final scale in [1.0, 2.0]) {
      for (final bank in [false, true]) {
        testWidgets('shell $window text=$scale bank=$bank all destinations', (
          tester,
        ) async {
          await show(tester, window, scale, bank: bank, populated: true);
          noLayoutError(tester, 'home $window/$scale/$bank');
          for (final page in [1, 2, 3, 5, 0]) {
            final nav = find.byKey(ValueKey('nav-$page'));
            if (nav.evaluate().isEmpty) {
              // Rail items are lazily built; scroll the rail before locating one.
              await tester.scrollUntilVisible(
                nav,
                page == 0 ? -80 : 80,
                scrollable: find
                    .descendant(
                      of: find.byType(LearningShell),
                      matching: find.byType(Scrollable),
                    )
                    .first,
              );
            }
            await tester.ensureVisible(nav);
            await tester.pumpAndSettle();
            expect(
              nav.hitTestable(),
              findsOneWidget,
              reason: 'reachable navigation $page',
            );
            final rect = tester.getRect(nav);
            expect(rect.width, greaterThanOrEqualTo(44));
            expect(rect.height, greaterThanOrEqualTo(44));
            await tester.tap(nav);
            await tester.pumpAndSettle();
            noLayoutError(tester, 'page $page $window/$scale/$bank');
            // The root stays within its logical window; this is not an
            // exhaustive pixel-overlap detector.
            final body = tester.getRect(find.byType(LearningShell));
            expect(body.left, greaterThanOrEqualTo(-1));
            expect(body.right, lessThanOrEqualTo(window.width + 1));
            final scrolls = find.descendant(
              of: find.byType(LearningShell),
              matching: find.byWidgetPredicate(
                (w) =>
                    w is SingleChildScrollView &&
                        w.scrollDirection == Axis.vertical ||
                    w is ListView && w.scrollDirection == Axis.vertical,
              ),
            );
            // Exercise the page scroller, not EditableText's internal horizontal scroll.
            if (scrolls.evaluate().isNotEmpty) {
              await tester.drag(scrolls.last, const Offset(0, -750));
              await tester.pumpAndSettle();
              noLayoutError(tester, 'scrolled page $page $window/$scale/$bank');
            }
          }
          await tester.pumpWidget(const SizedBox.shrink());
        });
      }
      testWidgets('populated insights $window text=$scale', (tester) async {
        await show(
          tester,
          window,
          scale,
          screen: const InsightsScreen(),
          populated: true,
        );
        noLayoutError(tester, 'four-digit daily minutes $window/$scale');
        final scroll = find.byType(Scrollable).first;
        await tester.drag(scroll, const Offset(0, -700));
        await tester.pumpAndSettle();
        noLayoutError(tester, 'scrolled insights $window/$scale');
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }

  for (final window in [
    const Size(320, 568),
    const Size(844, 390),
    const Size(1024, 768),
    const Size(1920, 1080),
  ]) {
    testWidgets('search and keyboard remain operable $window at 200 percent', (
      tester,
    ) async {
      await show(tester, window, 2, populated: true);
      await tester.tap(find.byTooltip('جستجو'));
      await tester.pumpAndSettle();
      tester.view.viewInsets = const FakeViewPadding(bottom: 180);
      addTearDown(tester.view.resetViewInsets);
      await tester.enterText(
        find.byKey(const ValueKey('search-query')),
        'عنوان',
      );
      await tester.pumpAndSettle();
      noLayoutError(tester, 'search keyboard $window');
      final close = find.byTooltip('بستن جستجو');
      expect(close.hitTestable(), findsOneWidget);
      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(find.byType(SearchWorkspace), findsNothing);
    });
    testWidgets('planner form saves while keyboard is present $window', (
      tester,
    ) async {
      await show(tester, window, 2, screen: const PlannerScreen());
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      tester.view.viewInsets = const FakeViewPadding(bottom: 180);
      addTearDown(tester.view.resetViewInsets);
      await tester.enterText(
        find.byType(TextFormField),
        'برنامه واقعی مسیر تست',
      );
      final save = find.widgetWithText(FilledButton, 'افزودن');
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      expect(save.hitTestable(), findsOneWidget);
      await tester.tap(save);
      await tester.pumpAndSettle();
      noLayoutError(tester, 'planner keyboard $window');
      expect(find.text('برنامه واقعی مسیر تست'), findsOneWidget);
    });
  }

  testWidgets(
    'rotation and resize retain reader selection and navigation structure',
    (tester) async {
      await show(
        tester,
        const Size(390, 844),
        2,
        screen: LegalReader(laws: data.laws),
      );
      await tester.tap(find.byTooltip('ماده بعدی'));
      await tester.pumpAndSettle();
      final title = data.laws[1].title;
      for (final window in [
        const Size(844, 390),
        const Size(768, 1024),
        const Size(1920, 1080),
        const Size(390, 844),
      ]) {
        tester.view.physicalSize = window;
        await tester.pumpAndSettle();
        expect(find.text(title), findsOneWidget);
        noLayoutError(tester, 'reader rotation $window');
      }
    },
  );

  testWidgets('empty home exposes labeled Android-size tap targets', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      await show(tester, const Size(390, 844), 1, bank: false);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    } finally {
      semantics.dispose();
    }
  });
}
