import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'models.dart';
import 'providers.dart';
import 'reader.dart';
import 'quiz.dart';
import 'study_models.dart';
import 'study_provider.dart';
import 'study_screens.dart' show editStudyNote;
import 'study_ui.dart';

class LawSearch extends SearchDelegate<void> {
  LawSearch(this.data) : super(searchFieldLabel: 'جستجو در همه دانسته ها');
  final Content data;
  @override
  List<Widget> buildActions(BuildContext context) => [
    IconButton(
      tooltip: 'پاک کردن عبارت',
      onPressed: () => query = '',
      icon: const Icon(Icons.close),
    ),
  ];
  @override
  Widget buildLeading(BuildContext context) => IconButton(
    tooltip: 'بازگشت',
    onPressed: () => close(context, null),
    icon: const Icon(Icons.arrow_back),
  );
  @override
  Widget buildSuggestions(BuildContext context) => buildResults(context);
  @override
  Widget buildResults(BuildContext context) =>
      _SearchContent(data: data, query: query, onQuery: (v) => query = v);
}

class _SearchContent extends ConsumerStatefulWidget {
  const _SearchContent({
    required this.data,
    required this.query,
    required this.onQuery,
  });
  final Content data;
  final String query;
  final ValueChanged<String> onQuery;
  @override
  ConsumerState<_SearchContent> createState() => _SearchContentState();
}

class _SearchContentState extends ConsumerState<_SearchContent> {
  String filter = 'همه';
  Future<void> _remember() async {
    await studyAction(
      context,
      () => ref.read(studyProvider.notifier).rememberSearch(widget.query),
    );
  }

  @override
  Widget build(BuildContext context) {
    final study = ref.watch(studyProvider);
    final saved = ref.watch(preferencesControllerProvider).saved;
    final query = widget.query.trim();
    final laws = widget.data.laws
        .where(
          (l) =>
              (filter == 'همه' || filter == 'قوانین' || filter == 'نشان ها') &&
              (filter != 'نشان ها' || saved.contains(l.id)) &&
              matchesSearch(
                '${l.title} ${l.folder} ${l.text} ${l.note}',
                query,
              ),
        )
        .toList();
    final exams = widget.data.exams
        .where(
          (e) =>
              (filter == 'همه' || filter == 'آزمون ها') &&
              matchesSearch('${e.title} ${e.subtitle}', query),
        )
        .toList();
    final books = widget.data.books
        .where(
          (e) =>
              (filter == 'همه' || filter == 'کتاب ها') &&
              matchesSearch('${e.title} ${e.subtitle}', query),
        )
        .toList();
    final notes = study.notes
        .where(
          (e) =>
              (filter == 'همه' || filter == 'یادداشت ها') &&
              matchesSearch('${e.title} ${e.body}', query),
        )
        .toList();
    final count = laws.length + exams.length + books.length + notes.length;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 7,
          children: [
            for (final f in [
              'همه',
              'قوانین',
              'آزمون ها',
              'کتاب ها',
              'یادداشت ها',
              'نشان ها',
            ])
              ChoiceChip(
                label: Text(f, style: const TextStyle(fontSize: 11)),
                selected: filter == f,
                onSelected: (_) => setState(() => filter = f),
              ),
          ],
        ),
        const SizedBox(height: 20),
        if (query.isEmpty) ...[
          const Text(
            'جستجوی دقیق، بدون حساسیت به شکل حروف',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
          ),
          const SizedBox(height: 12),
          const Text(
            'نام درس، شماره ماده یا چند واژه از متن را بنویسید. حروف عربی و فارسی و شکل های مختلف اعداد یکسان جستجو میشوند.',
            style: TextStyle(fontSize: 12, height: 2.2),
          ),
          const SizedBox(height: 25),
          if (study.searches.isNotEmpty) ...[
            const Text(
              'جستجوهای اخیر',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final q in study.searches)
                  ActionChip(
                    avatar: const Icon(Icons.history_rounded, size: 16),
                    label: Text(fa(q)),
                    onPressed: () => widget.onQuery(q),
                  ),
              ],
            ),
          ],
        ] else ...[
          Text(
            '${fa(count)} نتیجه',
            style: const TextStyle(color: studyGreen, fontSize: 12),
          ),
          const SizedBox(height: 12),
          if (count == 0)
            const StudyEmpty(
              icon: Icons.search_off_rounded,
              title: 'نتیجه ای پیدا نشد.',
              message: 'عبارت کوتاه تری بنویسید یا نوع محتوا را تغییر بدهید.',
            ),
          for (final law in laws)
            _tile(Icons.balance_outlined, law.title, law.folder, () async {
              await _remember();
              if (context.mounted)
                openStudyPage(
                  context,
                  LegalReader(laws: widget.data.laws, initialId: law.id),
                );
            }),
          for (final exam in exams)
            _tile(
              Icons.assignment_outlined,
              exam.title,
              'آزمون • ${fa(widget.data.forExam(exam).length)} سوال',
              () async {
                await _remember();
                if (context.mounted)
                  openStudyPage(
                    context,
                    QuizScreen(exam: exam, data: widget.data),
                  );
              },
            ),
          for (final book in books)
            _tile(
              Icons.menu_book_outlined,
              book.title,
              'کتابچه • ${book.subtitle}',
              () async {
                await _remember();
                if (context.mounted)
                  openStudyPage(
                    context,
                    LegalReader(
                      laws: widget.data.laws
                          .where((l) => l.folder == book.folder)
                          .toList(),
                    ),
                  );
              },
            ),
          for (final note in notes)
            _tile(
              Icons.edit_note_rounded,
              note.title,
              'یادداشت شخصی',
              () async {
                await _remember();
                if (context.mounted)
                  await editStudyNote(context, ref, note: note);
              },
            ),
        ],
      ],
    );
  }

  Widget _tile(
    IconData icon,
    String title,
    String subtitle,
    VoidCallback open,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 10,
        ),
        leading: Icon(icon, color: studyGreen),
        title: Text(title, style: const TextStyle(fontSize: 14, height: 2)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 11)),
        trailing: const Icon(Icons.chevron_left_rounded),
        onTap: open,
      ),
    ),
  );
}
