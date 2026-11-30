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

class QuietUxSpeech extends SpeechService {
  @override
  Future<bool> speak(String text) async => true;
  @override
  Future<void> stop() async {}
}

void main() {
  final data = Content.decode(
    File('test/fixtures/content.json').readAsStringSync(),
  );
  final personal = StudyState(
    notes: [
      StudyNote(
        id: 'local-note',
        title: 'یادداشت تعهد ۱۲۳',
        body: 'نکته شخصی برای مرور',
        updatedAt: DateTime(2026),
      ),
    ],
  );
  Future<void> show(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double scale = 1,
    Widget? screen,
    bool notes = false,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    SharedPreferences.setMockInitialValues(
      notes ? {'study_v1': jsonEncode(personal.toJson())} : {},
    );
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          preferencesProvider.overrideWithValue(prefs),
          speechProvider.overrideWithValue(QuietUxSpeech()),
        ],
        child: screen == null
            ? const PartoveGhanounApp()
            : MaterialApp(
                locale: const Locale('fa'),
                supportedLocales: const [Locale('fa')],
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                home: Scaffold(body: screen),
              ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('search works with a personal note and no legal bank', (
    tester,
  ) async {
    await show(tester, notes: true);
    await tester.tap(find.byTooltip('جستجو'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('fullscreen-search')), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('search-query')), '123');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('note:local-note')), findsOneWidget);
    expect(find.text('۱ نتیجه در همه'), findsOneWidget);
    final result = find.byKey(const ValueKey('note:local-note'));
    await tester.ensureVisible(result);
    await tester.tap(result);
    await tester.pumpAndSettle();
    expect(find.byType(TextFormField), findsNWidgets(2));
    expect(
      tester
          .widget<TextFormField>(find.byType(TextFormField).last)
          .initialValue,
      'نکته شخصی برای مرور',
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets('wide search opens a bounded dialog and filters actual counts', (
    tester,
  ) async {
    await show(tester, size: const Size(1280, 900), notes: true);
    await tester.tap(find.byTooltip('جستجو'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('docked-search')), findsOneWidget);
    expect(tester.getSize(find.byType(SearchWorkspace)).width, lessThan(1000));
    await tester.enterText(find.byKey(const ValueKey('search-query')), '123');
    await tester.pumpAndSettle();
    await tester.tap(find.text('قوانین (۰)'));
    await tester.pumpAndSettle();
    expect(find.text('۰ نتیجه در قوانین'), findsOneWidget);
    expect(find.text('نتیجه ای پیدا نشد.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Ctrl K and Escape operate the real search route', (
    tester,
  ) async {
    await show(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(find.byType(SearchWorkspace), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(SearchWorkspace), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'tablet list-detail marks nothing read until explicit selection',
    (tester) async {
      await show(
        tester,
        size: const Size(1280, 900),
        screen: LawDirectoryView(data: data),
      );
      expect(find.byKey(const ValueKey('law-list-detail')), findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(LawDirectoryView)),
      );
      expect(container.read(preferencesControllerProvider).read, isEmpty);
      final first = find.byKey(ValueKey('directory-law-${data.laws.first.id}'));
      await tester.ensureVisible(first);
      await tester.tap(first);
      await tester.pumpAndSettle();
      expect(
        tester.widget<LegalReader>(find.byType(LegalReader)).embedded,
        isTrue,
      );
      expect(container.read(preferencesControllerProvider).read, {
        data.laws.first.id,
      });
      expect(find.text(data.laws.first.note), findsNothing);
      final next = find.byTooltip('ماده بعدی');
      await tester.tap(next);
      await tester.pumpAndSettle();
      expect(
        tester.widget<LegalReader>(find.byType(LegalReader)).initialId,
        data.laws[1].id,
      );
      expect(find.text(data.laws[1].note), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'phone selection opens a standalone reader with explanation hidden',
    (tester) async {
      await show(tester, screen: LawDirectoryView(data: data));
      expect(find.byKey(const ValueKey('law-list-detail')), findsNothing);
      final first = find.byKey(ValueKey('directory-law-${data.laws.first.id}'));
      await tester.ensureVisible(first);
      await tester.tap(first);
      await tester.pumpAndSettle();
      expect(
        tester.widget<LegalReader>(find.byType(LegalReader)).embedded,
        isFalse,
      );
      expect(find.text(data.laws.first.note), findsNothing);
      final explanation = find.text('تفسیر و توضیح ماده');
      await tester.ensureVisible(explanation);
      await tester.tap(explanation);
      await tester.pumpAndSettle();
      expect(find.text(data.laws.first.note), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  for (final size in [
    const Size(320, 568),
    const Size(568, 320),
    const Size(800, 1280),
  ]) {
    testWidgets('search with keyboard and doubled text fits $size', (
      tester,
    ) async {
      await show(tester, size: size, scale: 2, notes: true);
      await tester.tap(find.byTooltip('جستجو'));
      await tester.pumpAndSettle();
      tester.view.viewInsets = const FakeViewPadding(bottom: 180);
      addTearDown(tester.view.resetViewInsets);
      await tester.enterText(find.byKey(const ValueKey('search-query')), '123');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
