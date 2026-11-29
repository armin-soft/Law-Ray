import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:partove_ghanoun/main.dart';
import 'package:partove_ghanoun/content_setup.dart';
import 'package:partove_ghanoun/design_system.dart';
import 'package:partove_ghanoun/providers.dart';
import 'package:partove_ghanoun/study_screens.dart';

void main() {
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
    GlobalKey? capture,
  }) async {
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
        overrides: [preferencesProvider.overrideWithValue(prefs)],
        child: RepaintBoundary(key: capture, child: const PartoveGhanounApp()),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final size in [
    const Size(320, 568),
    const Size(360, 800),
    const Size(390, 844),
    const Size(568, 320),
    const Size(600, 960),
    const Size(800, 1280),
    const Size(1024, 1366),
    const Size(1280, 800),
  ]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('real empty workspace fits $size at text scale $scale', (
        tester,
      ) async {
        await show(tester, size, scale);
        expect(find.byType(ContentSetupPanel), findsOneWidget);
        expect(find.byType(WorkspaceHero), findsOneWidget);
        expect(find.byType(WorkspaceToolCard), findsNWidgets(4));
        expect(tester.takeException(), isNull);
        final scroll = find
            .descendant(
              of: find.byType(ContentSetupPanel),
              matching: find.byType(SingleChildScrollView),
            )
            .first;
        await tester.drag(scroll, const Offset(0, -800));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(
          find.text('بانک محتوای دارای منبع وارد نشده است'),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const ValueKey('workspace-two-pane')),
          size.width >= 1280 && scale == 1 ? findsOneWidget : findsNothing,
        );
      });
    }
  }
  testWidgets('empty-bank navigation opens a distinct personal workspace', (
    tester,
  ) async {
    await show(tester, const Size(390, 844), 1);
    await tester.tap(find.byKey(const ValueKey('nav-5')));
    await tester.pumpAndSettle();
    expect(find.byType(StudyHub), findsOneWidget);
    expect(find.byType(ContentSetupPanel), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const ValueKey('nav-1')));
    await tester.pumpAndSettle();
    expect(find.byType(ExamsPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'source action opens focused content management, not another home',
    (tester) async {
      await show(tester, const Size(390, 844), 1);
      await tester.tap(find.byTooltip('منبع و ورود محتوا'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ContentSetupPanel>(find.byType(ContentSetupPanel))
            .manageOnly,
        isTrue,
      );
      expect(find.byType(WorkspaceToolCard), findsNothing);
      expect(find.text('ورود فایل بانک محتوا'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  for (final entry in [
    (name: 'mobile', size: const Size(390, 844)),
    (name: 'tablet', size: const Size(1280, 900)),
    (name: 'search', size: const Size(1280, 900)),
    (name: 'tools-mobile', size: const Size(390, 844)),
    (name: 'tools-tablet', size: const Size(1280, 900)),
  ]) {
    testWidgets('capture actual ${entry.name} Flutter interface', (
      tester,
    ) async {
      final key = GlobalKey();
      await show(tester, entry.size, 1, capture: key);
      if (entry.name == 'search') {
        await tester.tap(find.byTooltip('جستجو'));
        await tester.pumpAndSettle();
      }
      if (entry.name.startsWith('tools-')) {
        await tester.ensureVisible(find.text('میز مطالعه شما'));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1.5);
        try {
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final output = File('build/ui-previews/${entry.name}.png');
          await output.parent.create(recursive: true);
          await output.writeAsBytes(bytes!.buffer.asUint8List());
        } finally {
          image.dispose();
        }
      });
    });
  }
}
