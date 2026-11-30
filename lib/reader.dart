import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'models.dart';
import 'legal_links.dart';
import 'study_models.dart' show matchesSearch;
import 'providers.dart';
import 'study_provider.dart';
import 'study_screens.dart' show editStudyNote;
import 'study_ui.dart';

class LegalReader extends ConsumerStatefulWidget {
  const LegalReader({
    super.key,
    required this.laws,
    this.initialId,
    this.embedded = false,
    this.onLawChanged,
  });
  final List<Law> laws;
  final int? initialId;
  final bool embedded;
  final ValueChanged<int>? onLawChanged;
  @override
  ConsumerState<LegalReader> createState() => _LegalReaderState();
}

class _LegalReaderState extends ConsumerState<LegalReader> {
  int index = 0;
  bool controls = true;
  double? previousViewportHeight;
  late double size;
  late String tone;
  bool speaking = false;
  int generation = 0;
  final scroll = ScrollController();
  SpeechService? speech;
  @override
  void initState() {
    super.initState();
    speech = ref.read(speechProvider);
    controls = !widget.embedded;
    final settings = ref.read(studyProvider);
    size = settings.readerSize;
    tone = settings.readerTone;
    final found = widget.laws.indexWhere((l) => l.id == widget.initialId);
    index = found < 0 ? 0 : found;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.laws.isNotEmpty) _record();
    });
  }

  @override
  void didUpdateWidget(covariant LegalReader oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = widget.laws.indexWhere((l) => l.id == widget.initialId);
    final target = next < 0 ? 0 : next;
    if (target != index || oldWidget.initialId != widget.initialId) {
      if (index < oldWidget.laws.length &&
          index < widget.laws.length &&
          oldWidget.laws[index].id == widget.laws[index].id &&
          target == index)
        return;
      generation++;
      speech?.stop();
      speaking = false;
      index = target;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.laws.isNotEmpty) {
          if (scroll.hasClients) scroll.jumpTo(0);
          _record();
        }
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final height = MediaQuery.sizeOf(context).height;
    if (height < 450 &&
        (previousViewportHeight == null || previousViewportHeight! >= 450))
      controls = false;
    previousViewportHeight = height;
  }

  Future<void> _record() async {
    await studyAction(context, () async {
      final id = widget.laws[index].id;
      await ref.read(studyProvider.notifier).openLaw(id);
      await ref.read(preferencesControllerProvider.notifier).markRead(id);
    });
  }

  void _move(int next) {
    if (next < 0 || next >= widget.laws.length) return;
    generation++;
    ref.read(speechProvider).stop();
    setState(() {
      index = next;
      speaking = false;
    });
    if (scroll.hasClients) scroll.jumpTo(0);
    _record();
    widget.onLawChanged?.call(widget.laws[index].id);
  }

  Future<void> _jump() async {
    generation++;
    ref.read(speechProvider).stop();
    setState(() => speaking = false);
    final target = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => DocumentJumpSheet(laws: widget.laws),
    );
    if (!mounted || target == null) return;
    _move(target);
  }

  Future<void> _speak() async {
    final current = ++generation;
    if (speaking) {
      await ref.read(speechProvider).stop();
      if (mounted) setState(() => speaking = false);
      return;
    }
    setState(() => speaking = true);
    final law = widget.laws[index];
    await speakStudy(
      context,
      ref,
      '${law.title}. ${law.text}. توضیح ارائه دهنده. ${law.note}',
    );
    if (mounted && generation == current) setState(() => speaking = false);
  }

  @override
  void dispose() {
    generation++;
    speech?.stop();
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final night = tone == 'night';
    final paper = night
        ? const Color(0xFF17231F)
        : tone == 'sepia'
        ? const Color(0xFFF5EBD6)
        : const Color(0xFFFAFBF7);
    final text = night ? const Color(0xFFE0E7D9) : const Color(0xFF2E4437);
    final secondary = night ? const Color(0xFFB3C2A5) : const Color(0xFF556A49);
    if (widget.laws.isEmpty)
      return const Scaffold(
        body: Center(child: Text('متنی برای مطالعه موجود نیست.')),
      );
    final law = widget.laws[index];
    final saved = ref.watch(
      preferencesControllerProvider.select((s) => s.saved.contains(law.id)),
    );
    return PopScope(
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          generation++;
          ref.read(speechProvider).stop();
        }
      },
      child: Scaffold(
        backgroundColor: paper,
        appBar: AppBar(
          automaticallyImplyLeading: !widget.embedded,
          backgroundColor: paper,
          foregroundColor: text,
          title: Text(law.folder, style: const TextStyle(fontSize: 15)),
          actions: [
            IconButton(
              tooltip: 'رفتن به ماده یا مدرک',
              onPressed: _jump,
              icon: const Icon(Icons.format_list_numbered_rtl_rounded),
            ),
            IconButton(
              tooltip: 'نمایش یا پنهان کردن ابزار مطالعه',
              onPressed: () => setState(() => controls = !controls),
              icon: Icon(
                controls
                    ? Icons.fullscreen_rounded
                    : Icons.fullscreen_exit_rounded,
              ),
            ),
            IconButton(
              tooltip: saved ? 'حذف نشان' : 'نشان کردن ماده',
              onPressed: () => studyAction(
                context,
                () => ref
                    .read(preferencesControllerProvider.notifier)
                    .toggleSaved(law.id),
              ),
              icon: Icon(
                saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                color: saved ? studyGold : text,
              ),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Container(
            color: paper,
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (controls) ...[
                  Row(
                    children: [
                      Text(
                        'اندازه متن',
                        style: TextStyle(color: secondary, fontSize: 11),
                      ),
                      Expanded(
                        child: Slider(
                          value: size,
                          min: 14,
                          max: 30,
                          divisions: 16,
                          label: fa(size.round()),
                          onChanged: (v) => setState(() => size = v),
                          onChangeEnd: (v) => studyAction(
                            context,
                            () => ref
                                .read(studyProvider.notifier)
                                .preferences(readerSize: v),
                          ),
                        ),
                      ),
                      Text(
                        fa(size.round()),
                        style: TextStyle(color: secondary, fontSize: 12),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: [
                      for (final entry in {
                        'paper': 'روشن',
                        'sepia': 'کاغذی',
                        'night': 'شب',
                      }.entries)
                        ChoiceChip(
                          label: Text(entry.value),
                          selected: tone == entry.key,
                          onSelected: (_) {
                            setState(() => tone = entry.key);
                            studyAction(
                              context,
                              () => ref
                                  .read(studyProvider.notifier)
                                  .preferences(readerTone: entry.key),
                            );
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 7),
                ],
                Row(
                  children: [
                    IconButton(
                      tooltip: 'ماده قبلی',
                      onPressed: index == 0 ? null : () => _move(index - 1),
                      icon: Icon(
                        Icons.chevron_right,
                        color: index == 0
                            ? secondary.withValues(alpha: .4)
                            : secondary,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        '${fa(index + 1)} از ${fa(widget.laws.length)}',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: secondary, fontSize: 11),
                      ),
                    ),
                    IconButton(
                      tooltip: speaking ? 'توقف خواندن' : 'خواندن ماده و تفسیر',
                      onPressed: _speak,
                      icon: Icon(
                        speaking
                            ? Icons.stop_circle_outlined
                            : Icons.volume_up_outlined,
                        color: secondary,
                      ),
                    ),
                    IconButton(
                      tooltip: 'یادداشت این ماده',
                      onPressed: () => editStudyNote(context, ref, law: law),
                      icon: Icon(Icons.edit_note_rounded, color: secondary),
                    ),
                    IconButton(
                      tooltip: 'ماده بعدی',
                      onPressed: index + 1 >= widget.laws.length
                          ? null
                          : () => _move(index + 1),
                      icon: Icon(
                        Icons.chevron_left,
                        color: index + 1 >= widget.laws.length
                            ? secondary.withValues(alpha: .4)
                            : secondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        body: SafeArea(
          child: Scrollbar(
            controller: scroll,
            child: SingleChildScrollView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(25, 22, 25, 40),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 700),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'فضای آرام مطالعه',
                        style: TextStyle(color: secondary, fontSize: 11),
                      ),
                      const SizedBox(height: 15),
                      Semantics(
                        header: true,
                        liveRegion: true,
                        child: Text(
                          law.title,
                          style: TextStyle(
                            fontSize: size + 5,
                            fontWeight: FontWeight.bold,
                            color: text,
                            height: 1.9,
                          ),
                        ),
                      ),
                      Text(
                        '${law.kind.label}${law.number.isEmpty ? '' : ' • شماره ${law.number}'}${law.year == null ? '' : ' • سال ${fa(law.year!)}'}',
                        style: TextStyle(color: secondary, fontSize: 12),
                      ),
                      const SizedBox(height: 25),
                      SelectableText(
                        law.text,
                        style: TextStyle(
                          fontSize: size,
                          height: 2.4,
                          color: text,
                        ),
                      ),
                      const SizedBox(height: 28),
                      Divider(color: secondary.withValues(alpha: .3)),
                      const SizedBox(height: 18),
                      if (law.note.trim().isNotEmpty)
                        Theme(
                          data: Theme.of(
                            context,
                          ).copyWith(dividerColor: Colors.transparent),
                          child: ExpansionTile(
                            key: ValueKey('reader-note-${law.id}'),
                            tilePadding: EdgeInsets.zero,
                            iconColor: secondary,
                            collapsedIconColor: secondary,
                            title: Text(
                              'توضیح ارائه دهنده',
                              style: TextStyle(
                                fontSize: size - 3,
                                color: secondary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(bottom: 16),
                                child: SelectableText(
                                  law.note,
                                  style: TextStyle(
                                    fontSize: size - 2,
                                    height: 2.3,
                                    color: secondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 22),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: secondary,
                            ),
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(
                                  text:
                                      '${law.title}\n${law.text}\n${law.folder}\nارجاع: ${law.citation.isEmpty ? 'ثبت نشده' : law.citation}\n${law.sourceUrl}',
                                ),
                              );
                              if (context.mounted)
                                studyMessage(context, 'متن ماده کپی شد.');
                            },
                            icon: const Icon(Icons.copy_outlined, size: 18),
                            label: const Text('کپی متن'),
                          ),
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: secondary,
                            ),
                            onPressed: () => studyAction(context, () async {
                              await SharePlus.instance.share(
                                ShareParams(
                                  text:
                                      '${law.title}\n${law.text}\n\n${law.folder}\nارجاع: ${law.citation.isEmpty ? 'ثبت نشده' : law.citation}\n${law.sourceUrl}\nپیش از استناد، منبع و آخرین اصلاحات بررسی شود.',
                                ),
                              );
                            }),
                            icon: const Icon(Icons.ios_share_rounded, size: 18),
                            label: const Text('اشتراک'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 22),
                      LegalLinks(law: law),
                      const SizedBox(height: 22),
                      Text(
                        'ارجاع منبع: ${law.citation.isEmpty ? 'ثبت نشده' : law.citation}\n${law.sourceUrl}\nمنبع و آخرین اصلاحات را پیش از استناد حقوقی بررسی کنید.',
                        style: TextStyle(
                          color: secondary,
                          fontSize: 11,
                          height: 2,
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
    );
  }
}

/// A bounded, searchable contents sheet. It never guesses a legal article number.
class DocumentJumpSheet extends StatefulWidget {
  const DocumentJumpSheet({super.key, required this.laws});
  final List<Law> laws;
  @override
  State<DocumentJumpSheet> createState() => _DocumentJumpSheetState();
}

class _DocumentJumpSheetState extends State<DocumentJumpSheet> {
  String query = '';
  @override
  Widget build(BuildContext context) {
    final entries = widget.laws
        .asMap()
        .entries
        .where(
          (entry) => matchesSearch(
            '${entry.value.title} ${entry.value.number} ${entry.value.folder}',
            query,
          ),
        )
        .toList();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: FractionallySizedBox(
        heightFactor: .85,
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.all(18),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'رفتن به ماده یا مدرک',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      autofocus: true,
                      onChanged: (value) => setState(() => query = value),
                      decoration: const InputDecoration(
                        labelText: 'عنوان، شماره یا پوشه',
                        prefixIcon: Icon(Icons.search),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text('${fa(entries.length)} مدرک'),
                    if (entries.isEmpty)
                      const Text('مدرکی با این عبارت پیدا نشد.'),
                  ],
                ),
              ),
            ),
            SliverList.builder(
              itemCount: entries.length,
              itemBuilder: (context, index) {
                final entry = entries[index];
                return ListTile(
                  title: Text(entry.value.title),
                  subtitle: Text(entry.value.folder),
                  onTap: () => Navigator.pop(context, entry.key),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
