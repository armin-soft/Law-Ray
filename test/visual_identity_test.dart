import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:partove_ghanoun/main.dart';
import 'package:partove_ghanoun/content_setup.dart';
import 'package:partove_ghanoun/design_system.dart';
import 'package:partove_ghanoun/providers.dart';
import 'package:partove_ghanoun/study_provider.dart';
import 'package:partove_ghanoun/study_screens.dart';

void main() {
  double contrast(Color a, Color b) {
    final x = a.computeLuminance(), y = b.computeLuminance();
    return ((x > y ? x : y) + .05) / ((x < y ? x : y) + .05);
  }

  test('primary text and navigation color pairs exceed 4.5 to 1', () {
    for (final pair in [
      (StudioColors.ink, StudioColors.canvas),
      (StudioColors.muted, Colors.white),
      (StudioColors.muted, StudioColors.canvas),
      (StudioColors.onDark, StudioColors.navy),
      (StudioColors.gold, StudioColors.navy),
      (StudioColors.jade, StudioColors.mint),
    ]) {
      expect(contrast(pair.$1, pair.$2), greaterThanOrEqualTo(4.5));
    }
  });
  Future<void> show(
    WidgetTester tester, {
    double scale = 1,
    bool reduceMotion = false,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        FakeAccessibilityFeatures(disableAnimations: reduceMotion);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [preferencesProvider.overrideWithValue(prefs)],
        child: const PartoveGhanounApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('phone toolbox has two compact columns, large text uses one', (
    tester,
  ) async {
    await show(tester);
    final cards = find.byType(WorkspaceToolCard);
    final one = tester.getTopLeft(cards.at(0)),
        two = tester.getTopLeft(cards.at(1));
    expect((one.dy - two.dy).abs(), lessThan(1));
    expect((one.dx - two.dx).abs(), greaterThan(100));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(cards.at(1)).dy,
      greaterThan(tester.getTopLeft(cards.at(0)).dy),
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets('profile action opens an actual editable profile', (
    tester,
  ) async {
    await show(tester);
    await tester.tap(find.byTooltip('ویرایش نام و هدف مطالعه'));
    await tester.pumpAndSettle();
    expect(find.byType(TextFormField), findsOneWidget);
    expect(find.byType(Slider), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'focus surface reflects real session state and opens its controller',
    (tester) async {
      await show(tester);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ContentSetupPanel)),
      );
      final clock = container.read(focusClockProvider.notifier);
      clock.start();
      await tester.pump();
      expect(find.text('جلسه تمرکز فعال'), findsOneWidget);
      clock.pause();
      await tester.pumpAndSettle();
      expect(find.text('جلسه متوقف شده'), findsOneWidget);
      final action = find.text('ادامه جلسه تمرکز');
      await tester.ensureVisible(action);
      await tester.tap(action);
      await tester.pumpAndSettle();
      expect(find.byType(FocusScreen), findsOneWidget);
      expect(container.read(focusClockProvider).id, isNotEmpty);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('tool focus feedback respects reduced motion', (tester) async {
    await show(tester, reduceMotion: true);
    final animations = find.descendant(
      of: find.byType(WorkspaceToolCard).first,
      matching: find.byType(AnimatedContainer),
    );
    expect(
      tester.widget<AnimatedContainer>(animations).duration,
      Duration.zero,
    );
    expect(tester.takeException(), isNull);
  });
}
