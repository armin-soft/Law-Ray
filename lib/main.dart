import 'dart:io';
import 'adaptive.dart';
import 'design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'models.dart';
import 'content_import.dart';
import 'content_setup.dart';
import 'providers.dart';
import 'quiz.dart';
import 'study_provider.dart';
import 'study_screens.dart';
import 'reader.dart';
import 'search.dart';
import 'exam_resume_card.dart';
import 'study_ui.dart';
import 'study_models.dart' show matchesSearch;

const ink = StudioColors.ink;
const green = StudioColors.jade;
const muted = StudioColors.muted;
const border = StudioColors.line;
const background = StudioColors.canvas;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = await SharedPreferences.getInstance();
  try {
    await recoverPendingContentImport(preferences);
    await recoverPendingBackup(preferences);
  } on Object {
    runApp(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'ذخیره یا بازیابی اطلاعات کامل نشد. برای جلوگیری از بازنویسی اطلاعات، ابتدا دوباره تلاش کنید.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: main,
                        child: const Text('تلاش دوباره'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return;
  }
  runApp(
    ProviderScope(
      overrides: [preferencesProvider.overrideWithValue(preferences)],
      child: const PartoveGhanounApp(),
    ),
  );
}

class PartoveGhanounApp extends ConsumerWidget {
  const PartoveGhanounApp({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(preferencesControllerProvider);
    return MaterialApp(
      title: 'پرتوی قانون',
      debugShowCheckedModeBanner: false,
      locale: const Locale('fa'),
      supportedLocales: const [Locale('fa')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Vazirmatn',
        scaffoldBackgroundColor: background,
        colorScheme: ColorScheme.fromSeed(
          seedColor: green,
          surface: Colors.white,
          contrastLevel: settings.contrast ? 1 : 0,
        ),
        textTheme: ThemeData.light().textTheme
            .copyWith(
              bodyLarge: const TextStyle(fontSize: 16, height: 1.9),
              bodyMedium: const TextStyle(fontSize: 15, height: 1.9),
              bodySmall: const TextStyle(fontSize: 13, height: 1.8),
              titleLarge: const TextStyle(
                fontSize: 21,
                height: 1.6,
                fontWeight: FontWeight.w700,
              ),
              titleMedium: const TextStyle(
                fontSize: 17,
                height: 1.7,
                fontWeight: FontWeight.w600,
              ),
              labelLarge: const TextStyle(
                fontSize: 14,
                height: 1.6,
                fontWeight: FontWeight.w600,
              ),
            )
            .apply(
              fontFamily: 'Vazirmatn',
              bodyColor: settings.contrast ? Colors.black : ink,
              displayColor: ink,
            ),
        appBarTheme: const AppBarTheme(
          backgroundColor: background,
          foregroundColor: ink,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: false,
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(color: settings.contrast ? muted : border),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: green,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: green,
            side: const BorderSide(color: border),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 16,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: border),
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: StudioColors.navy,
          indicatorColor: StudioColors.gold,
          labelTextStyle: WidgetStateProperty.resolveWith(
            (states) => TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 11,
              fontWeight: states.contains(WidgetState.selected)
                  ? FontWeight.w700
                  : FontWeight.w500,
              color: states.contains(WidgetState.selected)
                  ? Colors.white
                  : StudioColors.onDark,
            ),
          ),
        ),
        snackBarTheme: const SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
        ),
        dividerColor: border,
      ),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(
            (MediaQuery.textScalerOf(context).scale(1) *
                    (settings.large ? 1.2 : 1))
                .clamp(1, 2)
                .toDouble(),
          ),
        ),
        child: child!,
      ),
      home: const LearningShell(),
    );
  }
}

class LearningShell extends ConsumerStatefulWidget {
  const LearningShell({super.key});
  @override
  ConsumerState<LearningShell> createState() => _LearningShellState();
}

class _LearningShellState extends ConsumerState<LearningShell> {
  int page = 0;
  static const titles = [
    'پیشخوان',
    'آزمون ها',
    'کتابخانه',
    'قوانین و مقررات',
    'نشان شده ها',
    'مسیر من',
  ];
  static const navIcons = [
    Icons.dashboard_outlined,
    Icons.assignment_outlined,
    Icons.menu_book_outlined,
    Icons.balance_outlined,
    Icons.bookmark_border_rounded,
    Icons.auto_awesome_outlined,
  ];
  void go(int value) {
    ref.read(speechProvider).stop();
    setState(() => page = value);
  }

  void openSearch() {
    ref.read(speechProvider).stop();
    showAdaptiveSearch(
      context,
      ref.read(contentProvider).asData?.value ?? emptySearchContent,
    );
  }

  void manageContent() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        appBar: AppBar(title: const Text('منبع و ورود محتوا')),
        body: ContentSetupPanel(
          manageOnly: true,
          current: ref.read(contentProvider).asData?.value,
        ),
      ),
    ),
  );

  Widget _withoutContent() {
    const empty = Content(questions: [], exams: [], laws: [], books: []);
    if (page == 3 || page == 4)
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextButton.icon(
              onPressed: manageContent,
              icon: const Icon(Icons.source_outlined),
              label: const Text('برای مطالعه، بانک محتوا وارد کنید'),
            ),
          ),
          Expanded(
            child: LawDirectoryView(data: empty, onlySaved: page == 4),
          ),
        ],
      );
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              WorkspaceHeading(
                titles[page],
                subtitle: page == 5
                    ? 'ابزارهای شخصی شما، مستقل از بانک محتوا'
                    : 'بانک محتوای دارای منبع هنوز وارد نشده است.',
              ),
              if (page != 5) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'محتوای مطالعه خود را اضافه کنید',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'برای نمایش قوانین، مجموعه ها و آزمون ها، بانک دارای منبع وارد کنید. محتوای نمونه جایگزین اطلاعات واقعی نمیشود.',
                          style: TextStyle(height: 2),
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: manageContent,
                          icon: const Icon(Icons.file_open_outlined),
                          label: const Text('منبع و ورود محتوا'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
              ],
              if (page == 1) const ExamsPage(data: empty),
              if (page == 2) const LibraryPage(data: empty),
              if (page == 5) const StudyHub(data: empty),
            ],
          ),
        ),
      ),
    );
  }

  Widget navigation({bool drawer = false}) => SingleChildScrollView(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(10, 30, 10, 32),
            child: Brand(onDark: true),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(14, 0, 14, 14),
            child: Text(
              'فضای کار',
              style: TextStyle(
                color: StudioColors.onDark,
                fontSize: 12,
                height: 1.8,
              ),
            ),
          ),
          for (var i = 0; i < titles.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: ListTile(
                key: ValueKey('nav-$i'),
                selected: page == i,
                selectedTileColor: const Color(0xFF294A4D),
                selectedColor: StudioColors.gold,
                textColor: StudioColors.onDark,
                iconColor: StudioColors.onDark,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 3,
                ),
                leading: Icon(navIcons[i], size: 22),
                title: Text(
                  titles[i],
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: page == i ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
                onTap: () {
                  go(i);
                  if (drawer) Navigator.pop(context);
                },
              ),
            ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 18, horizontal: 12),
            child: Divider(color: Color(0xFF365058)),
          ),
          ListTile(
            textColor: StudioColors.onDark,
            iconColor: StudioColors.onDark,
            leading: const Icon(Icons.source_outlined, size: 21),
            title: const Text(
              'منبع و ورود محتوا',
              style: TextStyle(fontSize: 13),
            ),
            onTap: () {
              if (drawer) Navigator.pop(context);
              manageContent();
            },
          ),
          ListTile(
            textColor: StudioColors.onDark,
            iconColor: StudioColors.onDark,
            leading: const Icon(Icons.tune_rounded, size: 21),
            title: const Text(
              'تنظیمات و دسترس پذیری',
              style: TextStyle(fontSize: 13),
            ),
            onTap: () {
              if (drawer) Navigator.pop(context);
              showSettings(context);
            },
          ),
          Container(
            margin: const EdgeInsets.fromLTRB(8, 24, 8, 10),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF203E44),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.lock_outline_rounded,
                  color: StudioColors.gold,
                  size: 20,
                ),
                SizedBox(height: 12),
                Text(
                  'فضای شخصی شما',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'یادداشت ها و سوابق در همین دستگاه نگهداری میشوند.',
                  style: TextStyle(
                    color: StudioColors.onDark,
                    fontSize: 12,
                    height: 2,
                  ),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.all(18),
            child: Text(
              'پرتوی قانون • نسخه ۲.۶.۰',
              style: TextStyle(color: StudioColors.onDark, fontSize: 11),
            ),
          ),
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final content = ref.watch(contentProvider);
    final viewport = MediaQuery.sizeOf(context);
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final wide =
        viewport.width >= 1000 && viewport.height >= 500 && scale <= 1.6;
    final rail = viewport.width >= 600 && !wide;
    final sideNavigation = wide || rail;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyK, control: true):
            openSearch,
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          drawer: sideNavigation
              ? null
              : Drawer(
                  backgroundColor: StudioColors.navy,
                  child: SafeArea(child: navigation(drawer: true)),
                ),
          appBar: sideNavigation
              ? null
              : AppBar(
                  title: const Brand(compact: true),
                  actions: [
                    IconButton(
                      tooltip: 'منبع و ورود محتوا',
                      onPressed: manageContent,
                      icon: const Icon(
                        Icons.source_outlined,
                        color: StudioColors.onDark,
                      ),
                    ),
                    IconButton(
                      tooltip: 'جستجو',
                      icon: const Icon(Icons.search_rounded),
                      onPressed: openSearch,
                    ),
                    IconButton(
                      tooltip: 'تنظیمات و دسترس پذیری',
                      icon: const Icon(Icons.accessibility_new_rounded),
                      onPressed: () => showSettings(context),
                    ),
                  ],
                ),
          bottomNavigationBar: sideNavigation
              ? null
              : SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(22),
                      child: NavigationBar(
                        labelBehavior: viewport.width < 350 || scale > 1.3
                            ? NavigationDestinationLabelBehavior.alwaysHide
                            : NavigationDestinationLabelBehavior.alwaysShow,
                        selectedIndex: const [0, 1, 2, 3, 5].contains(page)
                            ? const [0, 1, 2, 3, 5].indexOf(page)
                            : 3,
                        onDestinationSelected: (i) =>
                            go(const [0, 1, 2, 3, 5][i]),
                        backgroundColor: StudioColors.navy,
                        indicatorColor: StudioColors.gold,
                        destinations: List.generate(
                          5,
                          (i) => NavigationDestination(
                            key: ValueKey('nav-${const [0, 1, 2, 3, 5][i]}'),
                            tooltip: titles[const [0, 1, 2, 3, 5][i]],
                            icon: Icon(
                              navIcons[const [0, 1, 2, 3, 5][i]],
                              color: StudioColors.onDark,
                            ),
                            selectedIcon: Icon(
                              navIcons[const [0, 1, 2, 3, 5][i]],
                              color: StudioColors.navy,
                            ),
                            label: titles[const [0, 1, 2, 3, 5][i]],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
          body: SafeArea(
            child: Row(
              children: [
                if (rail)
                  SizedBox(
                    width: 88,
                    child: ColoredBox(
                      color: StudioColors.navy,
                      child: Column(
                        children: [
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 16),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.all(
                                  Radius.circular(12),
                                ),
                              ),
                              child: Padding(
                                padding: EdgeInsets.all(6),
                                child: Image(
                                  image: AssetImage(
                                    'assets/branding/brand-mark.png',
                                  ),
                                  width: 40,
                                  height: 40,
                                  excludeFromSemantics: true,
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: ListView(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              children: [
                                for (var i = 0; i < titles.length; i++)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: Semantics(
                                      selected: page == i,
                                      child: IconButton.filledTonal(
                                        key: ValueKey('nav-$i'),
                                        tooltip: titles[i],
                                        onPressed: () => go(i),
                                        style: IconButton.styleFrom(
                                          backgroundColor: page == i
                                              ? const Color(0xFF294A4D)
                                              : Colors.transparent,
                                          minimumSize: const Size(56, 56),
                                        ),
                                        icon: Icon(
                                          navIcons[i],
                                          color: page == i
                                              ? StudioColors.gold
                                              : StudioColors.onDark,
                                        ),
                                      ),
                                    ),
                                  ),
                                IconButton(
                                  tooltip: 'منبع و ورود محتوا',
                                  onPressed: manageContent,
                                  icon: const Icon(
                                    Icons.source_outlined,
                                    color: StudioColors.onDark,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'تنظیمات',
                                  onPressed: () => showSettings(context),
                                  icon: const Icon(
                                    Icons.tune_rounded,
                                    color: StudioColors.onDark,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (wide)
                  Container(
                    width: 260,
                    decoration: const BoxDecoration(
                      color: StudioColors.navy,
                      border: Border(left: BorderSide(color: border)),
                    ),
                    child: Material(
                      color: StudioColors.navy,
                      child: navigation(),
                    ),
                  ),
                Expanded(
                  child: Column(
                    children: [
                      if (sideNavigation)
                        Container(
                          constraints: const BoxConstraints(minHeight: 76),
                          padding: const EdgeInsets.symmetric(horizontal: 35),
                          color: Colors.white,
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'فضای یادگیری  /  ${titles[page]}',
                                  style: const TextStyle(
                                    color: muted,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'جستجو',
                                icon: const Icon(Icons.search),
                                onPressed: openSearch,
                              ),
                              IconButton(
                                tooltip: 'دسترس پذیری',
                                icon: const Icon(Icons.accessibility_new),
                                onPressed: () => showSettings(context),
                              ),
                            ],
                          ),
                        ),
                      Expanded(
                        child: content.when(
                          loading: () =>
                              const Center(child: CircularProgressIndicator()),
                          error: (error, stack) => page == 0
                              ? const ContentSetupPanel()
                              : _withoutContent(),
                          data: (data) => page == 3 || page == 4
                              ? LawDirectoryView(
                                  data: data,
                                  onlySaved: page == 4,
                                )
                              : SingleChildScrollView(
                                  key: ValueKey(page),
                                  padding: EdgeInsets.all(wide ? 32 : 18),
                                  child: Center(
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 1250,
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          WorkspaceHeading(
                                            page == 0
                                                ? 'میز کار حقوقی'
                                                : titles[page],
                                            subtitle: persianDate(
                                              DateTime.now(),
                                            ),
                                          ),
                                          if (page == 0)
                                            SearchEntryBar(data: data),
                                          if (page == 0)
                                            Dashboard(
                                              data: data,
                                              onNavigate: go,
                                            ),
                                          if (page == 1) ExamsPage(data: data),
                                          if (page == 2)
                                            LibraryPage(data: data),
                                          if (page == 5) StudyHub(data: data),
                                          const SizedBox(height: 25),
                                          const Divider(),
                                          Padding(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 13,
                                            ),
                                            child: Text(
                                              data.metadata == null
                                                  ? 'منبع این داده ثبت نشده است'
                                                  : '${data.isImported
                                                        ? 'بانک وارد شده'
                                                        : data.isCached
                                                        ? 'نسخه آفلاین سرور'
                                                        : 'بانک دریافتی'} • ${data.metadata!.publisher} • تاریخ اعلام شده ${fa(data.metadata!.asOf)} • اعتبار حقوقی باید بررسی شود',
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                fontSize: 10,
                                                color: muted,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class Brand extends StatelessWidget {
  const Brand({super.key, this.compact = false, this.onDark = false});
  final bool compact, onDark;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        padding: EdgeInsets.all(onDark ? 7 : 0),
        decoration: onDark
            ? BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
              )
            : null,
        child: Image.asset(
          'assets/branding/brand-mark.png',
          width: compact ? 30 : 38,
          height: compact ? 34 : 42,
          excludeFromSemantics: true,
        ),
      ),
      SizedBox(width: compact ? 8 : 12),
      Flexible(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'پرتوی قانون',
              maxLines: compact ? 1 : null,
              overflow: compact ? TextOverflow.ellipsis : null,
              style: TextStyle(
                color: onDark ? Colors.white : ink,
                fontSize: compact ? 18 : 22,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (!compact)
              Text(
                'فضای یادگیری حقوق',
                style: TextStyle(
                  color: onDark ? StudioColors.onDark : muted,
                  fontSize: 12,
                  height: 1.9,
                ),
              ),
          ],
        ),
      ),
    ],
  );
}

class Dashboard extends ConsumerWidget {
  const Dashboard({super.key, required this.data, required this.onNavigate});
  final Content data;
  final ValueChanged<int> onNavigate;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(preferencesControllerProvider);
    final readCount = data.laws.where((l) => prefs.read.contains(l.id)).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExamResumeCard(data: data),
        WorkspaceHero(
          eyebrow: 'از مطالعه تا تمرین',
          title: 'دانسته ها را به کار بگیرید.',
          description: 'مطالعه و تمرین، با محتوای بانک شما.',
          actions: [
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFF0D9A7),
                foregroundColor: const Color(0xFF183C30),
              ),
              onPressed: data.exams.isEmpty
                  ? null
                  : () => openExam(context, data.exams.first, data),
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('شروع یادگیری و آزمون'),
            ),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              onPressed: () => onNavigate(2),
              child: const Text('ورود به کتابخانه  ‹'),
            ),
          ],
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, c) => Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              StatTile(
                width: adaptiveItemWidth(
                  context,
                  c.maxWidth,
                  minimumWidth: 160,
                  maximum: 4,
                ),
                title: 'آزمون های آموزشی',
                value: fa(data.exams.length),
                unit: 'آزمون',
                icon: Icons.assignment_outlined,
                color: green,
              ),
              StatTile(
                width: adaptiveItemWidth(
                  context,
                  c.maxWidth,
                  minimumWidth: 160,
                  maximum: 4,
                ),
                title: 'کتابخانه حقوقی',
                value: fa(data.books.length),
                unit: 'مجموعه',
                icon: Icons.menu_book_outlined,
                color: const Color(0xFFB79B63),
              ),
              StatTile(
                width: adaptiveItemWidth(
                  context,
                  c.maxWidth,
                  minimumWidth: 160,
                  maximum: 4,
                ),
                title: 'مواد قانونی',
                value: fa(data.laws.length),
                unit: 'ماده',
                icon: Icons.balance_outlined,
                color: const Color(0xFF7698A4),
              ),
              StatTile(
                width: adaptiveItemWidth(
                  context,
                  c.maxWidth,
                  minimumWidth: 160,
                  maximum: 4,
                ),
                title: 'درصد کل پاسخ های صحیح',
                value: fa(
                  prefs.history
                      .fold<Score>(
                        const Score(correct: 0, wrong: 0, unanswered: 0),
                        (sum, r) => sum + r.score,
                      )
                      .percentText,
                ),
                unit: 'درصد',
                icon: Icons.trending_up,
                color: const Color(0xFFC08D73),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        StudyQuickActions(data: data),
        SectionTitle(
          'آزمون های پیشنهادی',
          action: 'همه آزمون ها',
          onTap: () => onNavigate(1),
        ),
        const SizedBox(height: 12),
        ExamGrid(exams: data.exams.take(3).toList(), data: data),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: const Color(0xFF203F32),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(
                    Icons.local_fire_department_outlined,
                    color: Color(0xFFD7CCA6),
                    size: 21,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'تمرین پیشنهادی',
                      style: TextStyle(fontSize: 12, color: Color(0xFFD7CCA6)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 13),
              const Text(
                'تمرین با بانک فعلی',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'با یک آزمون کوتاه، دانسته هایت را به چالش بکش.',
                style: TextStyle(color: Color(0xFFB3C1A8), fontSize: 12),
              ),
              const SizedBox(height: 20),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFE2E8CB),
                  foregroundColor: ink,
                ),
                onPressed: data.exams.isEmpty
                    ? null
                    : () => openExam(context, data.exams.last, data),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(child: Text('من آماده ام')),
                    SizedBox(width: 35),
                    Icon(Icons.arrow_back, size: 18),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        SectionTitle(
          'یک قانون، یک نکته',
          action: 'همه قوانین',
          onTap: () => onNavigate(3),
        ),
        const SizedBox(height: 12),
        if (data.laws.isNotEmpty)
          LawTile(law: data.laws.first)
        else
          const InfoBox('در بانک فعلی ماده قانونی وجود ندارد.'),
        const SizedBox(height: 22),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(23),
            child: Column(
              children: [
                const SectionTitle('قدم های کوچک، پیشرفت بزرگ'),
                const SizedBox(height: 20),
                Semantics(
                  label:
                      '${fa(readCount)} ماده مطالعه شده از ${fa(data.laws.length)} ماده بانک',
                  child: SizedBox(
                    width: 115,
                    height: 115,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox.expand(
                          child: CircularProgressIndicator(
                            value: data.laws.isEmpty
                                ? 0
                                : readCount / data.laws.length,
                            strokeWidth: 7,
                            backgroundColor: const Color(0xFFECF1E5),
                            color: const Color(0xFF8FA778),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(10),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${fa(readCount)} از ${fa(data.laws.length)}',
                                  style: const TextStyle(
                                    fontSize: 24,
                                    color: green,
                                  ),
                                ),
                                const Text(
                                  'ماده مطالعه شده',
                                  style: TextStyle(color: muted, fontSize: 9),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 15),
                TextButton(
                  onPressed: () => onNavigate(3),
                  child: const Text('ادامه مسیر یادگیری  ←'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.width,
    required this.title,
    required this.value,
    required this.unit,
    required this.icon,
    required this.color,
  });
  final double width;
  final String title, value, unit;
  final IconData icon;
  final Color color;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(fontSize: 13, color: muted),
                  ),
                ),
                const SizedBox(width: 5),
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: .09),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: color, size: 19),
                ),
              ],
            ),
            const SizedBox(height: 13),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(unit, style: const TextStyle(color: muted, fontSize: 13)),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.action, this.onTap});
  final String title;
  final String? action;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final heading = Row(
      children: [
        Container(
          height: 16,
          width: 3,
          decoration: BoxDecoration(
            color: const Color(0xFF8BA379),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
    return action == null
        ? heading
        : AdaptivePair(
            primary: heading,
            secondary: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                onPressed: onTap,
                child: Text('$action  ‹', style: const TextStyle(fontSize: 13)),
              ),
            ),
            minimumWidth: 420,
            spacing: 4,
          );
  }
}

class ExamsPage extends ConsumerStatefulWidget {
  const ExamsPage({super.key, required this.data});
  final Content data;
  @override
  ConsumerState<ExamsPage> createState() => _ExamsPageState();
}

class _ExamsPageState extends ConsumerState<ExamsPage> {
  String filter = 'همه';
  @override
  Widget build(BuildContext context) {
    final history = ref.watch(preferencesControllerProvider).history;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const InfoBox(
          'پس از انتخاب پاسخ، گزینه صحیح نمایش داده میشود و به سوال بعد میروید. پاسخ با کلیدهای ۱ تا ۴ هم امکان پذیر است.',
        ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final name in {
              'همه',
              ...widget.data.exams.map((exam) => exam.subject),
            })
              ChoiceChip(
                label: Text(name, style: const TextStyle(fontSize: 11)),
                selected: filter == name,
                onSelected: (_) => setState(() => filter = name),
              ),
          ],
        ),
        const SizedBox(height: 20),
        ExamGrid(
          exams: widget.data.exams
              .where((e) => filter == 'همه' || e.subject == filter)
              .toList(),
          data: widget.data,
        ),
        if (history.isNotEmpty) ...[
          const SizedBox(height: 28),
          const SectionTitle('کارنامه های شما'),
          const SizedBox(height: 12),
          for (final result in history)
            Card(
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 17,
                  vertical: 8,
                ),
                leading: const Icon(Icons.task_alt, color: green),
                title: Text(result.title, style: const TextStyle(fontSize: 13)),
                subtitle: Text(
                  '${fa(result.correct)} پاسخ صحیح از ${fa(result.total)} سوال',
                  style: const TextStyle(fontSize: 11, color: muted),
                ),
                trailing: Text(
                  '${fa(result.percentText)}٪',
                  style: const TextStyle(fontSize: 21, color: green),
                ),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        ResultScreen(result: result, data: widget.data),
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }
}

class ExamGrid extends StatelessWidget {
  const ExamGrid({super.key, required this.exams, required this.data});
  final List<Exam> exams;
  final Content data;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final columns = adaptiveColumns(
        context,
        c.maxWidth,
        minimumWidth: 290,
        maximum: 3,
        spacing: 14,
      );
      return Wrap(
        spacing: 14,
        runSpacing: 14,
        children: [
          for (final exam in exams)
            SizedBox(
              width: (c.maxWidth - (columns - 1) * 14) / columns,
              child: Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: subjectColor(
                                exam.color,
                              ).withValues(alpha: .1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              subjectIcon(exam.icon),
                              size: 26,
                              color: subjectColor(exam.color),
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: background,
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              exam.level,
                              style: const TextStyle(
                                fontSize: 10,
                                color: muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Text(
                        exam.title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        exam.subtitle,
                        style: const TextStyle(fontSize: 11, color: muted),
                      ),
                      const SizedBox(height: 22),
                      Wrap(
                        spacing: 16,
                        runSpacing: 10,
                        children: [
                          Text(
                            '${fa(data.forExam(exam).length)} سوال',
                            style: const TextStyle(fontSize: 11, color: muted),
                          ),
                          Text(
                            '${fa(exam.minutes)} دقیقه',
                            style: const TextStyle(fontSize: 11, color: muted),
                          ),
                          const Text(
                            'تمرین',
                            style: TextStyle(fontSize: 10, color: green),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      const Divider(),
                      TextButton(
                        onPressed: () => openExam(context, exam, data),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(child: Text('شروع آزمون')),
                            Icon(Icons.arrow_back, size: 18),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

void openExam(BuildContext context, Exam exam, Content data) {
  Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => QuizScreen(exam: exam, data: data),
    ),
  );
}

Color subjectColor(String color) => switch (color) {
  'gold' => const Color(0xFFB29B63),
  'coral' => const Color(0xFFBD8E76),
  'blue' => const Color(0xFF7999A7),
  _ => const Color(0xFF638B62),
};
IconData subjectIcon(String icon) => switch (icon) {
  'ShieldCheck' => Icons.shield_outlined,
  'Landmark' => Icons.account_balance_outlined,
  'BriefcaseBusiness' => Icons.business_center_outlined,
  'GraduationCap' => Icons.school_outlined,
  'Zap' => Icons.bolt_rounded,
  _ => Icons.balance_outlined,
};

class LawDirectoryView extends ConsumerStatefulWidget {
  const LawDirectoryView({
    super.key,
    required this.data,
    this.onlySaved = false,
  });
  final Content data;
  final bool onlySaved;
  @override
  ConsumerState<LawDirectoryView> createState() => _LawDirectoryViewState();
}

class _LawDirectoryViewState extends ConsumerState<LawDirectoryView> {
  String? folder;
  int? selectedId;
  String query = '';
  final controller = TextEditingController();
  @override
  void didUpdateWidget(covariant LawDirectoryView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.onlySaved != widget.onlySaved ||
        !identical(oldWidget.data, widget.data)) {
      folder = null;
      query = '';
      selectedId = null;
      controller.clear();
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(preferencesControllerProvider);
    final items = widget.data.laws
        .where(
          (l) =>
              (!widget.onlySaved || prefs.saved.contains(l.id)) &&
              (folder == null || l.folder == folder) &&
              matchesSearch(
                '${l.title} ${l.folder} ${l.text} ${l.note} ${l.citation}',
                query,
              ),
        )
        .toList();
    final selected = items.where((l) => l.id == selectedId).firstOrNull;
    return LayoutBuilder(
      builder: (context, c) {
        final split =
            c.maxWidth >= 860 &&
            c.maxHeight >= 500 &&
            MediaQuery.textScalerOf(context).scale(1) <= 1.5;
        final list = ListView.builder(
          key: PageStorageKey('law-directory-${widget.onlySaved}'),
          padding: EdgeInsets.all(split ? 20 : 18),
          itemCount: items.length + 1,
          itemBuilder: (context, index) {
            if (index == 0)
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  WorkspaceHeading(
                    widget.onlySaved ? 'نشان شده های من' : 'قوانین و مقررات',
                    subtitle: split
                        ? 'از فهرست انتخاب کنید؛ متن در کنار آن باز میشود.'
                        : 'یک ماده را برای ورود به فضای مطالعه انتخاب کنید.',
                  ),
                  TextField(
                    key: const ValueKey('directory-query'),
                    controller: controller,
                    onChanged: (v) => setState(() => query = v),
                    decoration: InputDecoration(
                      labelText: 'جستجو در متن، توضیح و ارجاع',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: query.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'پاک کردن جستجوی مواد',
                              onPressed: () {
                                controller.clear();
                                setState(() => query = '');
                              },
                              icon: const Icon(Icons.close_rounded),
                            ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  InputDecorator(
                    decoration: const InputDecoration(labelText: 'پوشه قوانین'),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        key: const ValueKey('directory-folder'),
                        isExpanded: true,
                        value: folder,
                        hint: const Text('همه پوشه ها'),
                        items: [
                          const DropdownMenuItem<String>(
                            value: null,
                            child: Text('همه پوشه ها'),
                          ),
                          for (final name
                              in widget.data.laws.map((l) => l.folder).toSet())
                            DropdownMenuItem(
                              value: name,
                              child: Text(
                                name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (value) => setState(() => folder = value),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: const Text(
                      'منبع و اعتبار محتوا',
                      style: TextStyle(fontSize: 13),
                    ),
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Text(
                          widget.data.metadata == null
                              ? 'ارجاع هر ماده را بررسی کنید. منبع این بانک ثبت نشده است.'
                              : '${widget.data.metadata!.publisher} • تاریخ اعلام شده ${fa(widget.data.metadata!.asOf)}\nدرج منبع به معنی تایید رسمی یا آخرین اصلاحات نیست.',
                          style: const TextStyle(fontSize: 13, height: 2),
                        ),
                      ),
                    ],
                  ),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      '${fa(items.length)} ماده',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (items.isEmpty)
                    StudyEmpty(
                      icon: Icons.find_in_page_outlined,
                      title: widget.onlySaved
                          ? 'ماده نشان شده ای در این فیلتر نیست.'
                          : 'ماده ای در این فیلتر نیست.',
                      message:
                          'عبارت یا پوشه را تغییر بدهید؛ برای مطالعه به بانک دارای منبع نیاز دارید.',
                    ),
                ],
              );
            final law = items[index - 1];
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                margin: EdgeInsets.zero,
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  key: ValueKey('directory-law-${law.id}'),
                  selected: split && selected?.id == law.id,
                  selectedTileColor: const Color(0xFFE4EFE8),
                  contentPadding: const EdgeInsets.all(16),
                  title: Text(
                    law.title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      height: 1.9,
                    ),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      '${law.folder}\n${prefs.read.contains(law.id) ? 'مطالعه شده' : 'مطالعه نشده'}',
                      style: const TextStyle(fontSize: 13, height: 1.9),
                    ),
                  ),
                  isThreeLine: true,
                  trailing: IconButton(
                    tooltip: prefs.saved.contains(law.id)
                        ? 'حذف نشان'
                        : 'نشان کردن ماده',
                    icon: Icon(
                      prefs.saved.contains(law.id)
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_border_rounded,
                    ),
                    onPressed: () => studyAction(
                      context,
                      () => ref
                          .read(preferencesControllerProvider.notifier)
                          .toggleSaved(law.id),
                    ),
                  ),
                  onTap: () {
                    ref.read(speechProvider).stop();
                    setState(() => selectedId = law.id);
                    if (!split)
                      openStudyPage(
                        context,
                        LegalReader(laws: items, initialId: law.id),
                      );
                  },
                ),
              ),
            );
          },
        );
        if (!split) return list;
        return Row(
          key: const ValueKey('law-list-detail'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(width: 330, child: list),
            const VerticalDivider(width: 1),
            Expanded(
              child: selected == null
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(28),
                        child: StudyEmpty(
                          icon: Icons.chrome_reader_mode_outlined,
                          title: 'یک ماده را انتخاب کنید.',
                          message:
                              'متن، ارجاع منبع و ابزارهای مطالعه اینجا نمایش داده میشوند. تا پیش از انتخاب، ماده ای مطالعه شده حساب نمیشود.',
                        ),
                      ),
                    )
                  : LegalReader(
                      key: const ValueKey('directory-reader'),
                      laws: items,
                      initialId: selected.id,
                      embedded: true,
                      onLawChanged: (id) => setState(() => selectedId = id),
                    ),
            ),
          ],
        );
      },
    );
  }
}

class LawTile extends ConsumerWidget {
  const LawTile({super.key, required this.law});
  final Law law;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(
      preferencesControllerProvider.select((s) => s.saved.contains(law.id)),
    );
    return Card(
      margin: EdgeInsets.zero,
      child: ExpansionTile(
        key: PageStorageKey('law-${law.id}'),
        tilePadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 7),
        shape: const Border(),
        onExpansionChanged: (open) {
          if (open) {
            ref.read(preferencesControllerProvider.notifier).markRead(law.id);
            studyAction(
              context,
              () => ref.read(studyProvider.notifier).openLaw(law.id),
            );
          }
        },
        title: Text(
          law.title,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 7),
          child: Text(
            law.folder,
            style: const TextStyle(fontSize: 10, color: muted),
          ),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    TextButton.icon(
                      icon: const Icon(Icons.volume_up_outlined, size: 19),
                      label: const Text(
                        'خواندن ماده',
                        style: TextStyle(fontSize: 11),
                      ),
                      onPressed: () =>
                          readAloud(context, ref, '${law.title}. ${law.text}'),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: saved ? 'حذف نشان' : 'نشان کردن ماده',
                      icon: Icon(
                        saved ? Icons.bookmark : Icons.bookmark_border,
                        color: saved ? const Color(0xFFB49C63) : muted,
                      ),
                      onPressed: () => ref
                          .read(preferencesControllerProvider.notifier)
                          .toggleSaved(law.id),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    TextButton.icon(
                      onPressed: () =>
                          openStudyPage(context, LegalReader(laws: [law])),
                      icon: const Icon(
                        Icons.chrome_reader_mode_outlined,
                        size: 18,
                      ),
                      label: const Text(
                        'مطالعه آرام',
                        style: TextStyle(fontSize: 11),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => editStudyNote(context, ref, law: law),
                      icon: const Icon(Icons.edit_note_rounded, size: 18),
                      label: const Text(
                        'یادداشت',
                        style: TextStyle(fontSize: 11),
                      ),
                    ),
                  ],
                ),
                SelectableText(
                  law.text,
                  style: const TextStyle(fontSize: 14, height: 2.5, color: ink),
                ),
                const SizedBox(height: 10),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  shape: const Border(),
                  title: const Text(
                    'نمایش تفسیر آموزشی',
                    style: TextStyle(fontSize: 12, color: Color(0xFF806838)),
                  ),
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color: background,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SelectableText(
                            law.note,
                            style: const TextStyle(
                              fontSize: 12,
                              height: 2.2,
                              color: muted,
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () => readAloud(context, ref, law.note),
                            icon: const Icon(
                              Icons.volume_up_outlined,
                              size: 18,
                            ),
                            label: const Text(
                              'خواندن تفسیر',
                              style: TextStyle(fontSize: 11),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class LibraryPage extends StatelessWidget {
  const LibraryPage({super.key, required this.data});
  final Content data;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const InfoBox(
        'این مجموعه ها از مواد همین بانک ساخته میشوند؛ فایل کامل کتاب نیستند. خروجی اشتراک، فایل متنی مواد همراه با ارجاع منبع است.',
      ),
      const SizedBox(height: 24),
      LayoutBuilder(
        builder: (context, c) {
          final count = adaptiveColumns(
            context,
            c.maxWidth,
            minimumWidth: 210,
            maximum: 4,
            spacing: 16,
          );
          return Wrap(
            spacing: 16,
            runSpacing: 20,
            children: [
              for (final book in data.books)
                SizedBox(
                  width: (c.maxWidth - (count - 1) * 16) / count,
                  child: Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Semantics(
                            button: true,
                            label: 'مطالعه ${book.title}',
                            child: InkWell(
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      BookReader(book: book, data: data),
                                ),
                              ),
                              child: AspectRatio(
                                aspectRatio: .68,
                                child: Container(
                                  padding: const EdgeInsets.all(13),
                                  decoration: BoxDecoration(
                                    color: subjectColor(
                                      book.color,
                                    ).withValues(alpha: .95),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                        color: const Color(0xFFDED1AA),
                                        width: .6,
                                      ),
                                    ),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: SizedBox(
                                        width: 160,
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            const Icon(
                                              Icons.balance,
                                              color: Color(0xFFEFE2B5),
                                              size: 35,
                                            ),
                                            const SizedBox(height: 18),
                                            Text(
                                              book.title,
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                fontSize: 20,
                                                color: Color(0xFFFFF1CA),
                                                fontWeight: FontWeight.bold,
                                                height: 1.8,
                                              ),
                                            ),
                                            const SizedBox(height: 12),
                                            Text(
                                              book.subtitle,
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                fontSize: 9,
                                                color: Color(0xFFEADDB6),
                                              ),
                                            ),
                                            const SizedBox(height: 22),
                                            const Text(
                                              'پرتوی قانون',
                                              style: TextStyle(
                                                fontSize: 9,
                                                color: Color(0xFFEADDB6),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            book.title,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'گزیده آموزشی',
                            style: TextStyle(color: muted, fontSize: 10),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: TextButton(
                                  onPressed: () => Navigator.push(
                                    context,
                                    MaterialPageRoute<void>(
                                      builder: (_) =>
                                          BookReader(book: book, data: data),
                                    ),
                                  ),
                                  child: const Text(
                                    'مطالعه مجموعه',
                                    style: TextStyle(fontSize: 11),
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'دریافت و اشتراک مجموعه متنی',
                                icon: const Icon(
                                  Icons.download_outlined,
                                  size: 20,
                                ),
                                onPressed: () => shareBook(context, book, data),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ],
  );
}

class BookReader extends StatelessWidget {
  const BookReader({super.key, required this.book, required this.data});
  final LawBook book;
  final Content data;
  @override
  Widget build(BuildContext context) => LegalReader(
    laws: data.laws.where((l) => l.folder == book.folder).toList(),
  );
}

Future<void> shareBook(BuildContext context, LawBook book, Content data) async {
  try {
    final directory = await getTemporaryDirectory();
    final file = File('${directory.path}/${book.id}.txt');
    final content =
        '${book.title}\n${book.author}\nبانک: ${data.metadata?.title ?? 'منبع ثبت نشده'}\nارائه دهنده: ${data.metadata?.publisher ?? 'ثبت نشده'}\nاین فایل مجموعه متنی مواد بانک است، نه فایل کتاب تجاری.\n\n' +
        data.laws
            .where((l) => l.folder == book.folder)
            .map(
              (l) =>
                  '${l.title}\n${l.text}\nتوضیح ارائه دهنده: ${l.note}\nارجاع: ${l.citation.isEmpty ? 'ثبت نشده' : l.citation}\n${l.sourceUrl}',
            )
            .join('\n\n');
    await file.writeAsString('\uFEFF$content');
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'text/plain')],
        title: book.title,
      ),
    );
  } on Object {
    if (context.mounted)
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('آماده سازی فایل انجام نشد. دوباره تلاش کنید.'),
        ),
      );
  }
}

Future<void> readAloud(BuildContext context, WidgetRef ref, String text) async {
  final ok = await ref.read(speechProvider).speak(text);
  if (!ok && context.mounted)
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'صدای فارسی در دستگاه در دسترس نیست. تنظیمات تبدیل متن به گفتار یا صفحه خوان را بررسی کنید.',
        ),
        duration: Duration(seconds: 6),
      ),
    );
}

class InfoBox extends StatelessWidget {
  const InfoBox(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: const Color(0xFFEFF4E9),
      border: Border.all(color: border),
      borderRadius: BorderRadius.circular(9),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline, size: 20, color: muted),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: muted, fontSize: 11, height: 2),
          ),
        ),
      ],
    ),
  );
}

Future<void> showSettings(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.white,
  showDragHandle: true,
  builder: (context) => const SettingsSheet(),
);

class SettingsSheet extends ConsumerWidget {
  const SettingsSheet({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(preferencesControllerProvider);
    final study = ref.watch(studyProvider);
    final controller = ref.read(preferencesControllerProvider.notifier);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 25),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'تنظیمات و دسترس پذیری',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 15),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'خواندن خودکار سوالات',
                style: TextStyle(fontSize: 14),
              ),
              subtitle: const Text(
                'با استفاده از صدای فارسی دستگاه',
                style: TextStyle(fontSize: 11),
              ),
              value: p.audio,
              onChanged: (v) => controller.update(audio: v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'نمایش متن بزرگ تر',
                style: TextStyle(fontSize: 14),
              ),
              value: p.large,
              onChanged: (v) => controller.update(large: v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'کنتراست بیشتر',
                style: TextStyle(fontSize: 14),
              ),
              value: p.contrast,
              onChanged: (v) => controller.update(contrast: v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'بازخورد لرزشی پاسخ',
                style: TextStyle(fontSize: 14),
              ),
              value: study.haptics,
              onChanged: (v) => studyAction(
                context,
                () => ref.read(studyProvider.notifier).preferences(haptics: v),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'سرعت خواندن: ${fa((study.speechRate * 100).round())} از ۱۰۰',
              style: const TextStyle(fontSize: 13),
            ),
            Slider(
              value: study.speechRate,
              min: .2,
              max: .7,
              divisions: 10,
              label: fa((study.speechRate * 100).round()),
              onChanged: (v) => studyAction(
                context,
                () =>
                    ref.read(studyProvider.notifier).preferences(speechRate: v),
              ),
            ),
            TextButton.icon(
              onPressed: () => speakStudy(
                context,
                ref,
                'به پرتوی قانون خوش آمدید. این صدای فارسی دستگاه شما است.',
              ),
              icon: const Icon(Icons.record_voice_over_outlined),
              label: const Text('آزمایش صدای فارسی'),
            ),
            TextButton.icon(
              onPressed: () {
                ref.invalidate(contentProvider);
                studyMessage(
                  context,
                  'دریافت آخرین محتوا شروع شد. وضعیت دریافت در پایین صفحه اصلی نمایش داده میشود.',
                );
              },
              icon: const Icon(Icons.sync_rounded),
              label: const Text('به روز رسانی محتوای آنلاین'),
            ),
            TextButton.icon(
              onPressed: () => ref.read(speechProvider).stop(),
              icon: const Icon(Icons.stop_circle_outlined),
              label: const Text('توقف خواندن متن'),
            ),
            const SizedBox(height: 10),
            const InfoBox(
              'در آزمون با کلیدهای ۱ تا ۴ پاسخ دهید. کنترل ها با تب و صفحه خوان قابل استفاده هستند. برای خواندن صوتی، صدای فارسی را در دستگاه نصب کنید.',
            ),
            const SizedBox(height: 22),
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('ذخیره و بازگشت'),
            ),
          ],
        ),
      ),
    );
  }
}
