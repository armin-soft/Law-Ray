import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'models.dart';
import 'design_system.dart';
import 'providers.dart';
import 'reader.dart';
import 'quiz.dart';
import 'search_catalog.dart';
import 'study_models.dart';
import 'study_provider.dart';
import 'study_screens.dart' show editStudyNote;
import 'study_ui.dart';

const emptySearchContent = Content(
  questions: [],
  exams: [],
  laws: [],
  books: [],
);

Future<void> showAdaptiveSearch(BuildContext context, Content data) async {
  final size = MediaQuery.sizeOf(context);
  if (size.width >= 840 &&
      size.height >= 500 &&
      MediaQuery.textScalerOf(context).scale(1) <= 1.5) {
    await showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        key: const ValueKey('docked-search'),
        clipBehavior: Clip.antiAlias,
        insetPadding: const EdgeInsets.all(32),
        child: SizedBox(
          width: 920,
          height: size.height * .85,
          child: SearchWorkspace(data: data),
        ),
      ),
    );
  } else {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          key: const ValueKey('fullscreen-search'),
          body: SafeArea(child: SearchWorkspace(data: data)),
        ),
      ),
    );
  }
}

class SearchEntryBar extends StatelessWidget {
  const SearchEntryBar({super.key, required this.data});
  final Content data;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Semantics(
      button: true,
      child: Material(
        color: const Color(0xFFEBEEE8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Theme.of(context).dividerColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const ValueKey('global-search-entry'),
          onTap: () => showAdaptiveSearch(context, data),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 15),
            child: Row(
              children: [
                Icon(Icons.search_rounded, color: StudioColors.jade, size: 22),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'جستجو در محتوای شما',
                    style: TextStyle(fontSize: 14, height: 1.8),
                  ),
                ),
                SizedBox(width: 8),
                Icon(
                  Icons.north_west_rounded,
                  size: 17,
                  color: StudioColors.muted,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class SearchWorkspace extends ConsumerStatefulWidget {
  const SearchWorkspace({super.key, required this.data});
  final Content data;
  @override
  ConsumerState<SearchWorkspace> createState() => _SearchWorkspaceState();
}

class _SearchWorkspaceState extends ConsumerState<SearchWorkspace> {
  final controller = TextEditingController();
  final scroll = ScrollController();
  String filter = 'همه';
  SearchCatalog? catalog;
  Content? indexedData;
  List<StudyNote>? indexedNotes;
  @override
  void dispose() {
    controller.dispose();
    scroll.dispose();
    super.dispose();
  }

  void _query(String value) {
    controller.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
    setState(() {});
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  Future<void> _open(SearchDocument doc) async {
    await studyAction(
      context,
      () => ref.read(studyProvider.notifier).rememberSearch(controller.text),
    );
    if (!mounted) return;
    switch (doc.kind) {
      case SearchKind.law:
        final law = widget.data.laws.firstWhere((l) => '${l.id}' == doc.id);
        openStudyPage(
          context,
          LegalReader(laws: widget.data.laws, initialId: law.id),
        );
      case SearchKind.exam:
        final exam = widget.data.exams.firstWhere((e) => e.id == doc.id);
        openStudyPage(context, QuizScreen(exam: exam, data: widget.data));
      case SearchKind.collection:
        final book = widget.data.books.firstWhere((b) => b.id == doc.id);
        openStudyPage(
          context,
          LegalReader(
            laws: widget.data.laws
                .where((l) => l.folder == book.folder)
                .toList(),
          ),
        );
      case SearchKind.note:
        final note = ref
            .read(studyProvider)
            .notes
            .where((n) => n.id == doc.id)
            .firstOrNull;
        if (note != null) await editStudyNote(context, ref, note: note);
    }
  }

  @override
  Widget build(BuildContext context) {
    final study = ref.watch(studyProvider);
    final saved = ref.watch(preferencesControllerProvider).saved;
    if (catalog == null ||
        !identical(indexedData, widget.data) ||
        !identical(indexedNotes, study.notes)) {
      indexedData = widget.data;
      indexedNotes = study.notes;
      catalog = SearchCatalog(widget.data, study.notes);
    }
    final query = controller.text.trim();
    final matches = catalog!.find(query);
    bool includes(SearchDocument d, String kind) => switch (kind) {
      'قوانین' => d.kind == SearchKind.law,
      'آزمون ها' => d.kind == SearchKind.exam,
      'مجموعه ها' => d.kind == SearchKind.collection,
      'یادداشت ها' => d.kind == SearchKind.note,
      'نشان ها' =>
        d.kind == SearchKind.law && saved.contains(int.tryParse(d.id)),
      _ => true,
    };
    final results = matches
        .where((d) => includes(d, filter))
        .toList(growable: false);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).pop(),
      },
      child: Material(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'بستن جستجو',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  Expanded(
                    child: TextField(
                      key: const ValueKey('search-query'),
                      controller: controller,
                      autofocus: true,
                      maxLength: 160,
                      textInputAction: TextInputAction.search,
                      onChanged: (_) => setState(() {}),
                      onSubmitted: (_) => studyAction(
                        context,
                        () => ref
                            .read(studyProvider.notifier)
                            .rememberSearch(controller.text),
                      ),
                      decoration: InputDecoration(
                        counterText: '',
                        labelText: 'جستجو در محتوای دستگاه',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: query.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'پاک کردن عبارت',
                                onPressed: () => _query(''),
                                icon: const Icon(Icons.close_rounded),
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Scrollbar(
                controller: scroll,
                child: CustomScrollView(
                  controller: scroll,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  for (final scope in [
                                    'همه',
                                    'قوانین',
                                    'آزمون ها',
                                    'مجموعه ها',
                                    'یادداشت ها',
                                    'نشان ها',
                                  ])
                                    Padding(
                                      padding: const EdgeInsetsDirectional.only(
                                        end: 8,
                                      ),
                                      child: ChoiceChip(
                                        label: Text(
                                          query.isEmpty
                                              ? scope
                                              : '$scope (${fa(matches.where((d) => includes(d, scope)).length)})',
                                        ),
                                        selected: filter == scope,
                                        onSelected: (_) {
                                          setState(() => filter = scope);
                                          if (scroll.hasClients)
                                            scroll.jumpTo(0);
                                        },
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 20),
                            if (query.isEmpty) ...[
                              const Text(
                                'آنچه نیاز دارید، سریع تر پیدا کنید.',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  height: 1.8,
                                ),
                              ),
                              const SizedBox(height: 10),
                              const Text(
                                'شماره ماده، بخشی از متن، ارجاع منبع یا یادداشت شخصی را بنویسید. جستجو روی محتوای همین دستگاه انجام میشود؛ نتیجه اینترنتی یا پاسخ تولید شده ندارد.',
                                style: TextStyle(fontSize: 14, height: 2),
                              ),
                              const SizedBox(height: 18),
                              if (study.searches.isNotEmpty) ...[
                                Wrap(
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    const Text(
                                      'جستجوهای اخیر',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: () => studyAction(
                                        context,
                                        () => ref
                                            .read(studyProvider.notifier)
                                            .clearSearches(),
                                      ),
                                      child: const Text('پاک کردن سابقه'),
                                    ),
                                  ],
                                ),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    for (final previous in study.searches)
                                      ActionChip(
                                        avatar: const Icon(
                                          Icons.history_rounded,
                                          size: 18,
                                        ),
                                        label: Text(fa(previous)),
                                        onPressed: () => _query(previous),
                                      ),
                                  ],
                                ),
                              ],
                            ] else ...[
                              Semantics(
                                liveRegion: true,
                                child: Text(
                                  '${fa(results.length)} نتیجه در $filter',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'مرتب شده بر اساس ارتباط عنوان با عبارت جستجو',
                                style: TextStyle(fontSize: 13, height: 1.9),
                              ),
                              if (results.isEmpty)
                                StudyEmpty(
                                  icon: Icons.search_off_rounded,
                                  title: 'نتیجه ای پیدا نشد.',
                                  message:
                                      'عبارت کوتاه تری بنویسید یا فیلتر را به «همه» تغییر دهید.',
                                ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                      sliver: SliverList.builder(
                        itemCount: results.length,
                        itemBuilder: (context, index) {
                          final result = results[index];
                          final icon = switch (result.kind) {
                            SearchKind.law => Icons.balance_outlined,
                            SearchKind.exam => Icons.assignment_outlined,
                            SearchKind.collection => Icons.menu_book_outlined,
                            SearchKind.note => Icons.edit_note_rounded,
                          };
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Card(
                              key: ValueKey(result.key),
                              margin: EdgeInsets.zero,
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: () => _open(result),
                                child: Padding(
                                  padding: const EdgeInsets.all(18),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Icon(icon, color: studyGreen),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Text(
                                              result.title,
                                              style: const TextStyle(
                                                fontSize: 17,
                                                fontWeight: FontWeight.w600,
                                                height: 1.8,
                                              ),
                                            ),
                                          ),
                                          const Icon(
                                            Icons.chevron_left_rounded,
                                            size: 20,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        result.subtitle,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: studyGreen,
                                          height: 1.9,
                                        ),
                                      ),
                                      if (result.excerpt.isNotEmpty) ...[
                                        const SizedBox(height: 8),
                                        Text(
                                          result.excerpt,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            height: 2,
                                          ),
                                        ),
                                      ],
                                      if (result.kind == SearchKind.law) ...[
                                        const SizedBox(height: 10),
                                        Text(
                                          'ارجاع: ${result.citation.isEmpty ? 'در این محتوا ثبت نشده' : result.citation}',
                                          style: const TextStyle(
                                            fontSize: 13,
                                            height: 1.9,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
