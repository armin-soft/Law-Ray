import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:partove_ghanoun/content_setup.dart';
import 'package:partove_ghanoun/main.dart';
import 'package:partove_ghanoun/models.dart';
import 'package:partove_ghanoun/providers.dart';
import 'package:partove_ghanoun/study_screens.dart';

void main() {
  Future<void> show(
    WidgetTester tester,
    Widget screen, {
    bool shell = false,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [preferencesProvider.overrideWithValue(prefs)],
        child: shell
            ? screen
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

  testWidgets('production starts without a fake bank and exposes local tools', (
    tester,
  ) async {
    await show(tester, const PartoveGhanounApp(), shell: true);
    expect(find.byType(ContentSetupPanel), findsOneWidget);
    expect(find.text('بانک محتوای دارای منبع وارد نشده است'), findsOneWidget);
    expect(tester.takeException(), isNull);
    final notebook = find.text('یادداشت های من');
    await tester.ensureVisible(notebook);
    await tester.tap(notebook);
    await tester.pumpAndSettle();
    expect(find.byType(NotebookScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  const noQuestions = Content(questions: [], exams: [], laws: [], books: []);
  testWidgets('custom exam disables start when there are no questions', (
    tester,
  ) async {
    await show(tester, const CustomExamScreen(data: noQuestions));
    expect(tester.takeException(), isNull);
    final buttons = tester.widgetList<FilledButton>(find.byType(FilledButton));
    expect(buttons.every((button) => button.onPressed == null), isTrue);
  });
  testWidgets('flashcards with no laws show an honest empty state', (
    tester,
  ) async {
    await show(tester, const FlashcardsScreen(data: noQuestions));
    expect(find.text('ماده ای برای مرور وجود ندارد.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
