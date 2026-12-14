import 'dart:io';
import 'adaptive.dart';
import 'dart:math';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'models.dart';
import 'providers.dart';
import 'quiz.dart';
import 'study_models.dart';
import 'study_provider.dart';
import 'study_ui.dart';
import 'reader.dart';
import 'law_commentary.dart';
import 'calendar_export.dart';
import 'exam_resume_card.dart';
import 'exam_session_provider.dart';

class StudyHub extends ConsumerWidget {
  const StudyHub({super.key, required this.data});
  final Content data;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final study = ref.watch(studyProvider);
    final prefs = ref.watch(preferencesControllerProvider);
    final now = DateTime.now();
    final due = data.laws
        .where(
          (l) => !((study.reviews[l.id]?.due ?? dayOnly(now)).isAfter(
            dayOnly(now),
          )),
        )
        .length;
    final mistakes = mistakeQuestions(
      prefs.history,
      currentQuestions: data.questions,
    );
    final metrics = subjectPerformance(prefs.history);
    final minutes = study.focusedMinutes(now);
    final last = data.laws.where((l) => l.id == study.lastLawId).firstOrNull;
    final suggestion = metrics
        .where((m) => m.correct * 100 < 70 * m.attempts)
        .firstOrNull;
    final entries =
        <({String title, String subtitle, IconData icon, VoidCallback open})>[
          (
            title: 'آزمون شخصی',
            subtitle: 'درس، زمان و تعداد به انتخاب شما',
            icon: Icons.tune_rounded,
            open: () => openStudyPage(context, CustomExamScreen(data: data)),
          ),
          (
            title: 'مرور اشتباهات',
            subtitle: '${fa(mistakes.length)} سوال نیازمند مرور',
            icon: Icons.psychology_alt_outlined,
            open: () => openStudyPage(context, MistakesScreen(data: data)),
          ),
          (
            title: 'فلش کارت',
            subtitle: '${fa(due)} کارت آماده مرور',
            icon: Icons.style_outlined,
            open: () => openStudyPage(context, FlashcardsScreen(data: data)),
          ),
          (
            title: 'برنامه مطالعه',
            subtitle: 'هدف های کوچک، قدم های پیوسته',
            icon: Icons.calendar_month_outlined,
            open: () => openStudyPage(context, const PlannerScreen()),
          ),
          (
            title: 'اتاق تمرکز',
            subtitle: 'زمان اختصاصی برای یادگیری عمیق',
            icon: Icons.self_improvement_rounded,
            open: () => openStudyPage(context, const FocusScreen()),
          ),
          (
            title: 'دفتر یادداشت',
            subtitle: '${fa(study.notes.length)} یادداشت شخصی',
            icon: Icons.edit_note_rounded,
            open: () => openStudyPage(context, const NotebookScreen()),
          ),
          (
            title: 'تحلیل یادگیری',
            subtitle: 'پیشرفت واقعی، بر اساس کارنامه شما',
            icon: Icons.insights_outlined,
            open: () => openStudyPage(context, const InsightsScreen()),
          ),
          (
            title: 'پشتیبان و حریم خصوصی',
            subtitle: 'دریافت، بازیابی و مدیریت داده ها',
            icon: Icons.shield_outlined,
            open: () => openStudyPage(context, const BackupScreen()),
          ),
        ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExamResumeCard(data: data),
        Container(
          padding: const EdgeInsets.all(26),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF183A32), Color(0xFF376D55)],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(25),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Icon(
                    Icons.auto_awesome_outlined,
                    color: studyGold,
                    size: 21,
                  ),
                  const Text(
                    'مسیر شخصی یادگیری',
                    style: TextStyle(color: Color(0xFFD9E5CC), fontSize: 12),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(color: const Color(0xFF879C78)),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'ذخیره محلی',
                      style: TextStyle(color: Color(0xFFE4D6AD), fontSize: 10),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                study.name.isEmpty
                    ? 'آینده ات را آگاهانه بساز.'
                    : '${study.name}، مسیرت را ادامه بده.',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  height: 1.8,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'هر مرور یک کشف تازه؛ هر قدم، نزدیک تر به تسلط.',
                style: TextStyle(
                  color: Color(0xFFC3D3BB),
                  fontSize: 12,
                  height: 2,
                ),
              ),
              const SizedBox(height: 24),
              Wrap(
                spacing: 26,
                runSpacing: 14,
                children: [
                  _heroMetric(
                    'روز پیوسته',
                    fa(study.streak(now)),
                    Icons.local_fire_department_outlined,
                  ),
                  _heroMetric(
                    'امتیاز مطالعه',
                    fa(study.points),
                    Icons.stars_outlined,
                  ),
                  _heroMetric(
                    'آزمون تکمیل شده',
                    fa(prefs.history.length),
                    Icons.task_alt_rounded,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        StudyPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AdaptivePair(
                primary: const Row(
                  children: [
                    Icon(
                      Icons.track_changes_rounded,
                      color: studyGreen,
                      size: 21,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'هدف تمرکز امروز',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                secondary: Text(
                  '${fa(minutes)} از ${fa(study.dailyGoal)} دقیقه',
                  style: const TextStyle(fontSize: 11, color: studyGreen),
                ),
              ),
              const SizedBox(height: 17),
              Semantics(
                label:
                    '${fa(minutes)} دقیقه تمرکز از هدف ${fa(study.dailyGoal)} دقیقه',
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    value: (minutes / study.dailyGoal).clamp(0, 1).toDouble(),
                    minHeight: 8,
                    backgroundColor: const Color(0xFFECF1E4),
                    color: const Color(0xFF8AA86E),
                  ),
                ),
              ),
              const SizedBox(height: 13),
              TextButton(
                onPressed: () => openStudyPage(context, const FocusScreen()),
                child: Text(
                  minutes >= study.dailyGoal
                      ? 'هدف امروز کامل شد؛ ادامه میدهیم؟'
                      : 'یک جلسه تمرکز شروع کن  ←',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        if (last != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: StudyPanel(
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.history_edu_rounded,
                  color: studyGold,
                ),
                title: const Text(
                  'ادامه آخرین مطالعه',
                  style: TextStyle(fontSize: 12),
                ),
                subtitle: Text(
                  last.title,
                  style: const TextStyle(fontSize: 13, height: 2),
                ),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => openStudyPage(
                  context,
                  LegalReader(laws: data.laws, initialId: last.id),
                ),
              ),
            ),
          ),
        if (suggestion != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: StudyPanel(
              color: const Color(0xFFF4F0E5),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'پیشنهاد بعدی برای شما',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'در درس ${suggestion.subject}، دقت ثبت شده ${fa(suggestion.percentText)} درصد است. مرور اشتباهات این درس را پیشنهاد میکنیم.',
                    style: const TextStyle(fontSize: 12, height: 2.2),
                  ),
                  TextButton(
                    onPressed: () =>
                        openStudyPage(context, MistakesScreen(data: data)),
                    child: const Text('مرور هدفمند  ←'),
                  ),
                ],
              ),
            ),
          ),
        const Text(
          'جعبه ابزار یادگیری',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 15),
        LayoutBuilder(
          builder: (context, c) {
            final cols = adaptiveColumns(
              context,
              c.maxWidth,
              minimumWidth: 200,
              maximum: 3,
            );
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final entry in entries)
                  SizedBox(
                    width: (c.maxWidth - (cols - 1) * 12) / cols,
                    child: Card(
                      margin: EdgeInsets.zero,
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: entry.open,
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEDF3E6),
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                child: Icon(
                                  entry.icon,
                                  color: studyGreen,
                                  size: 25,
                                ),
                              ),
                              const SizedBox(height: 18),
                              Text(
                                entry.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  height: 1.8,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                entry.subtitle,
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: Color(0xFF62715D),
                                  height: 2,
                                ),
                              ),
                              const SizedBox(height: 12),
                              const Align(
                                alignment: Alignment.centerLeft,
                                child: Icon(
                                  Icons.arrow_back_rounded,
                                  size: 19,
                                  color: studyGreen,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        OutlinedButton.icon(
          onPressed: () => editProfile(context, ref),
          icon: const Icon(Icons.manage_accounts_outlined),
          label: const Text('نام و هدف مطالعه من'),
        ),
      ],
    );
  }

  Widget _heroMetric(String label, String number, IconData icon) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: studyGold, size: 18),
          const SizedBox(width: 6),
          Text(
            number,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
      const SizedBox(height: 4),
      Text(
        label,
        style: const TextStyle(color: Color(0xFFBBCDB2), fontSize: 10),
      ),
    ],
  );
}

class StudyQuickActions extends StatelessWidget {
  const StudyQuickActions({super.key, required this.data});
  final Content data;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 18),
    child: StudyPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.auto_awesome_outlined, color: studyGold, size: 21),
              SizedBox(width: 9),
              Expanded(
                child: Text(
                  'یادگیری به سبک شما',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              ActionChip(
                avatar: const Icon(Icons.tune_rounded, size: 18),
                label: const Text('آزمون شخصی'),
                onPressed: () =>
                    openStudyPage(context, CustomExamScreen(data: data)),
              ),
              ActionChip(
                avatar: const Icon(Icons.style_outlined, size: 18),
                label: const Text('فلش کارت'),
                onPressed: () =>
                    openStudyPage(context, FlashcardsScreen(data: data)),
              ),
              ActionChip(
                avatar: const Icon(Icons.self_improvement_rounded, size: 18),
                label: const Text('تمرکز'),
                onPressed: () => openStudyPage(context, const FocusScreen()),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

Future<void> editProfile(BuildContext context, WidgetRef ref) async {
  final state = ref.read(studyProvider);
  var name = state.name;
  var goal = state.dailyGoal.toDouble();
  final result = await showDialog<({String name, int goal})>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        scrollable: true,
        title: const Text('مسیر شخصی من'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                initialValue: name,
                onChanged: (v) => name = v,
                maxLength: 60,
                decoration: const InputDecoration(
                  labelText: 'نام دلخواه',
                  counterText: '',
                ),
              ),
              const SizedBox(height: 24),
              Text('هدف تمرکز روزانه: ${fa(goal.round())} دقیقه'),
              Slider(
                value: goal,
                min: 5,
                max: 180,
                divisions: 35,
                label: '${fa(goal.round())} دقیقه',
                onChanged: (v) => set(() => goal = v),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, (name: name, goal: goal.round())),
            child: const Text('ذخیره'),
          ),
        ],
      ),
    ),
  );
  if (result != null && context.mounted)
    await studyAction(
      context,
      () => ref.read(studyProvider.notifier).profile(result.name, result.goal),
    );
}

class CustomExamScreen extends StatefulWidget {
  const CustomExamScreen({super.key, required this.data});
  final Content data;
  @override
  State<CustomExamScreen> createState() => _CustomExamScreenState();
}

class _CustomExamScreenState extends State<CustomExamScreen> {
  final selected = <String>{};
  int count = 5;
  double minutes = 5;
  bool shuffle = true;
  @override
  Widget build(BuildContext context) {
    final pool = widget.data.questions
        .where((q) => selected.isEmpty || selected.contains(q.subject))
        .toList();
    final actual = pool.isEmpty
        ? 0
        : count.clamp(1, min(pool.length, 500)).toInt();
    return StudyScaffold(
      title: 'آزمون شخصی',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const StudyPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.tune_rounded, size: 32, color: studyGreen),
                SizedBox(height: 14),
                Text(
                  'آزمون را برای خودت بساز.',
                  style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
                ),
                SizedBox(height: 10),
                Text(
                  'درس ها، تعداد سوال و زمان را انتخاب کن. پاسخ صحیح مثل همیشه بلافاصله نمایش داده میشود.',
                  style: TextStyle(fontSize: 12, height: 2.2),
                ),
              ],
            ),
          ),
          const SizedBox(height: 25),
          const Text(
            'انتخاب درس ها',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilterChip(
                label: const Text('همه درس ها'),
                selected: selected.isEmpty,
                onSelected: (_) => setState(() => selected.clear()),
              ),
              for (final subject
                  in widget.data.questions.map((q) => q.subject).toSet())
                FilterChip(
                  label: Text(subject),
                  selected: selected.contains(subject),
                  onSelected: (v) => setState(() {
                    v ? selected.add(subject) : selected.remove(subject);
                  }),
                ),
            ],
          ),
          const SizedBox(height: 22),
          StudyPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('تعداد سوال: ${fa(actual)} از ${fa(pool.length)}'),
                if (pool.length > 1)
                  Slider(
                    value: actual.toDouble(),
                    min: 1,
                    max: min(pool.length, 500).toDouble(),
                    divisions: min(pool.length, 500) - 1,
                    label: fa(actual),
                    onChanged: (v) => setState(() => count = v.round()),
                  ),
                const SizedBox(height: 16),
                Text('زمان: ${fa(minutes.round())} دقیقه'),
                Slider(
                  value: minutes,
                  min: 1,
                  max: 60,
                  divisions: 59,
                  label: '${fa(minutes.round())} دقیقه',
                  onChanged: (v) => setState(() => minutes = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'ترتیب تصادفی سوالات',
                    style: TextStyle(fontSize: 13),
                  ),
                  value: shuffle,
                  onChanged: (v) => setState(() => shuffle = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: pool.isEmpty
                ? null
                : () {
                    final items = [...pool];
                    if (shuffle) items.shuffle(Random.secure());
                    final exam = Exam(
                      id: 'custom',
                      title: 'آزمون شخصی',
                      subtitle: 'آزمون ساخته شده توسط شما',
                      subject: 'همه',
                      level: 'شخصی',
                      minutes: minutes.round(),
                      color: 'green',
                      icon: 'Scale',
                    );
                    openStudyPage(
                      context,
                      QuizScreen(
                        exam: exam,
                        data: widget.data,
                        questionOverride: items.take(actual).toList(),
                      ),
                    );
                  },
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text('شروع آزمون ${fa(actual)} سوالی'),
          ),
        ],
      ),
    );
  }
}

class MistakesScreen extends ConsumerWidget {
  const MistakesScreen({super.key, required this.data});
  final Content data;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = mistakeQuestions(
      ref.watch(preferencesControllerProvider).history,
      currentQuestions: data.questions,
    );
    return StudyScaffold(
      title: 'مرور اشتباهات',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (items.isEmpty)
            const StudyEmpty(
              icon: Icons.verified_outlined,
              title: 'اشتباهی برای مرور ندارید.',
              message:
                  'پس از آزمون، پاسخ های نادرست و سوالات بدون پاسخ اینجا قرار میگیرند. با پاسخ صحیح در آزمون بعد، از این فهرست خارج میشوند.',
            ),
          if (items.isNotEmpty) ...[
            StudyPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${fa(items.length)} فرصت برای یادگیری بهتر',
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'آخرین پاسخ ثبت شده هر سوال ملاک است؛ پاسخ های بدون جواب هم برای مرور نگه داشته میشوند.',
                    style: TextStyle(fontSize: 12, height: 2.2),
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: () => openStudyPage(
                      context,
                      QuizScreen(
                        exam: Exam(
                          id: 'mistakes',
                          title: 'مرور اشتباهات',
                          subtitle: 'یادگیری هدفمند',
                          subject: 'همه',
                          level: 'مرور',
                          minutes: items.length.clamp(1, 180).toInt(),
                          color: 'gold',
                          icon: 'Zap',
                        ),
                        data: data,
                        questionOverride: items.take(500).toList(),
                      ),
                    ),
                    icon: const Icon(Icons.replay_rounded),
                    label: const Text('شروع آزمون مرور'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            for (final q in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: StudyPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        q.subject,
                        style: const TextStyle(color: studyGreen, fontSize: 11),
                      ),
                      const SizedBox(height: 9),
                      Text(
                        q.text,
                        style: const TextStyle(fontSize: 14, height: 2),
                      ),
                      const SizedBox(height: 10),
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: const Text(
                          'پاسخ و نکته آموزشی',
                          style: TextStyle(fontSize: 12),
                        ),
                        children: [
                          Text(
                            'پاسخ صحیح: ${q.options[q.answer]}\n\n${q.explanation}',
                            style: const TextStyle(fontSize: 12, height: 2.3),
                          ),
                          TextButton.icon(
                            onPressed: () => speakStudy(
                              context,
                              ref,
                              '${q.text}. ${q.explanation}',
                            ),
                            icon: const Icon(
                              Icons.volume_up_outlined,
                              size: 19,
                            ),
                            label: const Text('خواندن پاسخ'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class FlashcardsScreen extends ConsumerStatefulWidget {
  const FlashcardsScreen({super.key, required this.data});
  final Content data;
  @override
  ConsumerState<FlashcardsScreen> createState() => _FlashcardsScreenState();
}

class _FlashcardsScreenState extends ConsumerState<FlashcardsScreen> {
  late List<Law> queue;
  int index = 0;
  bool revealed = false;
  bool busy = false;
  bool all = false;
  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final state = ref.read(studyProvider);
    final today = dayOnly(DateTime.now());
    queue = widget.data.laws
        .where(
          (l) => all || !(state.reviews[l.id]?.due ?? today).isAfter(today),
        )
        .toList();
    index = 0;
    revealed = false;
  }

  Future<void> _grade(bool remembered) async {
    if (busy) return;
    setState(() => busy = true);
    final ok = await studyAction(
      context,
      () => ref
          .read(studyProvider.notifier)
          .gradeCard(queue[index].id, remembered),
    );
    if (!mounted) return;
    setState(() {
      busy = false;
      if (ok) {
        index++;
        revealed = false;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.data.laws.isEmpty)
      return const StudyScaffold(
        title: 'مرور مواد',
        child: StudyEmpty(
          icon: Icons.menu_book_outlined,
          title: 'ماده ای برای مرور وجود ندارد.',
          message: 'ابتدا بانک محتوای دارای منبع وارد کنید.',
        ),
      );
    final done = index >= queue.length;
    final law = done ? widget.data.laws.first : queue[index];
    return StudyScaffold(
      title: 'فلش کارت و مرور فاصله دار',
      actions: [
        IconButton(
          tooltip: 'توقف خواندن',
          onPressed: () => ref.read(speechProvider).stop(),
          icon: const Icon(Icons.stop_circle_outlined),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'یک مرور کوچک، ماندگاری بیشتر',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          const Text(
            'برنامه مرور: یک روز، سه روز، سپس دو برابر تا شصت روز. اگر فراموش کرده باشید، کارت برای فردا برمیگردد.',
            style: TextStyle(fontSize: 12, height: 2.2),
          ),
          const SizedBox(height: 15),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'مرور همه کارت ها',
              style: TextStyle(fontSize: 13),
            ),
            subtitle: const Text(
              'به جای فقط کارت های موعد رسیده',
              style: TextStyle(fontSize: 11),
            ),
            value: all,
            onChanged: busy
                ? null
                : (v) => setState(() {
                    all = v;
                    _load();
                  }),
          ),
          const SizedBox(height: 16),
          if (done) ...[
            const StudyEmpty(
              icon: Icons.auto_awesome_outlined,
              title: 'مرور این نوبت تمام شد.',
              message:
                  'یادگیری با تکرار فاصله دار ماندگارتر میشود. نوبت بعدی کارت ها در دستگاه ذخیره شد.',
            ),
            OutlinedButton(
              onPressed: () => setState(_load),
              child: const Text('بررسی دوباره کارت های موعد رسیده'),
            ),
          ] else ...[
            Text(
              'کارت ${fa(index + 1)} از ${fa(queue.length)}',
              style: const TextStyle(color: studyGreen, fontSize: 12),
            ),
            const SizedBox(height: 15),
            AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 250),
              child: StudyPanel(
                key: ValueKey('${law.id}-$revealed'),
                color: revealed ? const Color(0xFFF6F1E4) : Colors.white,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      law.folder,
                      style: const TextStyle(fontSize: 11, color: studyGreen),
                    ),
                    const SizedBox(height: 25),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        revealed ? law.text : law.title,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: revealed ? 18 : 23,
                          height: 2.2,
                          fontWeight: revealed
                              ? FontWeight.normal
                              : FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    if (revealed) ...[
                      Text(
                        'ارجاع منبع: ${law.citation.isEmpty ? 'ثبت نشده' : law.citation}',
                      ),
                      if (law.sourceUrl.isNotEmpty)
                        SelectableText(law.sourceUrl),
                      LawCommentary(law: law, fontSize: 12),
                    ],
                    TextButton.icon(
                      onPressed: () => speakStudy(
                        context,
                        ref,
                        revealed ? '${law.title}. ${law.text}' : law.title,
                      ),
                      icon: const Icon(Icons.volume_up_outlined),
                      label: const Text('خواندن کارت'),
                    ),
                    if (!revealed)
                      FilledButton(
                        onPressed: () => setState(() => revealed = true),
                        child: const Text('نمایش متن و تفسیر'),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            if (revealed)
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                runSpacing: 10,
                children: [
                  OutlinedButton.icon(
                    onPressed: busy ? null : () => _grade(false),
                    icon: const Icon(Icons.replay_rounded),
                    label: const Text('نیاز به مرور دارم'),
                  ),
                  FilledButton.icon(
                    onPressed: busy ? null : () => _grade(true),
                    icon: const Icon(Icons.check_rounded),
                    label: const Text('به خاطر داشتم'),
                  ),
                ],
              ),
          ],
        ],
      ),
    );
  }
}

class PlannerScreen extends ConsumerStatefulWidget {
  const PlannerScreen({super.key});
  @override
  ConsumerState<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends ConsumerState<PlannerScreen> {
  DateTime selected = dayOnly(DateTime.now());
  bool showAll = false;
  bool exporting = false;
  Future<void> _exportCalendar() async {
    final tasks =
        ref
            .read(studyProvider)
            .tasks
            .where((t) => !t.done && (showAll || t.day == dayKey(selected)))
            .toList()
          ..sort((a, b) => a.day.compareTo(b.day));
    if (tasks.isEmpty) {
      studyMessage(
        context,
        'در این نما برنامه انجام نشده ای برای خروجی ندارید.',
      );
      return;
    }
    final confirmed = await studyConfirm(
      context,
      title: 'خروجی برنامه به تقویم',
      text:
          '${fa(tasks.length)} برنامه انجام نشده از نمای فعلی به صورت رویداد تمام روز صادر میشود. عنوان و تاریخ برنامه ها در فایل قرار میگیرند. پس از وارد کردن فایل، یادآور را در برنامه تقویم تنظیم کنید. ویرایش و حذف بعدی این برنامه ها در تقویم خودکار همگام نمیشود.',
    );
    if (!mounted || !confirmed) return;
    setState(() => exporting = true);
    Directory? temporary;
    try {
      final contents = studyCalendar(tasks, now: DateTime.now());
      temporary = await (await getTemporaryDirectory()).createTemp(
        'study-calendar-',
      );
      final file = File('${temporary.path}/partove-ghanoun-study.ics');
      await file.writeAsString(contents, flush: true);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'text/calendar')],
          subject: 'برنامه مطالعه پرتوی قانون',
        ),
      );
    } on Object {
      if (mounted)
        studyMessage(
          context,
          'ساخت یا اشتراک فایل تقویم انجام نشد. دوباره تلاش کنید.',
        );
    } finally {
      if (temporary != null) {
        try {
          await temporary.delete(recursive: true);
        } on Object {
          /* Best effort temporary cleanup. */
        }
      }
      if (mounted) setState(() => exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(studyProvider);
    final tasks =
        state.tasks.where((t) => showAll || t.day == dayKey(selected)).toList()
          ..sort((a, b) => a.day.compareTo(b.day));
    final now = dayOnly(DateTime.now());
    return StudyScaffold(
      title: 'برنامه مطالعه',
      actions: [
        IconButton(
          tooltip: 'خروجی برنامه به تقویم',
          onPressed: exporting ? null : _exportCalendar,
          icon: const Icon(Icons.calendar_month_outlined),
        ),
      ],
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addTask(context),
        icon: const Icon(Icons.add),
        label: const Text('برنامه جدید'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'قدم هایت را از قبل بچین.',
            style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          Text(
            showAll ? 'همه برنامه های مطالعه' : persianDate(selected),
            style: const TextStyle(color: studyGreen),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 9,
            children: [
              ChoiceChip(
                label: const Text('همه برنامه ها'),
                selected: showAll,
                onSelected: (_) => setState(() => showAll = true),
              ),
              for (var i = 0; i < 7; i++)
                ChoiceChip(
                  label: Text(
                    i == 0
                        ? 'امروز'
                        : i == 1
                        ? 'فردا'
                        : persianDate(calendarDay(now, i), short: true),
                  ),
                  selected:
                      !showAll &&
                      dayKey(selected) == dayKey(calendarDay(now, i)),
                  onSelected: (_) => setState(() {
                    showAll = false;
                    selected = calendarDay(now, i);
                  }),
                ),
            ],
          ),
          const SizedBox(height: 18),
          StudyPanel(
            child: AdaptivePair(
              primary: Text(
                '${fa(tasks.where((t) => t.done).length)} از ${fa(tasks.length)} برنامه انجام شده',
                style: const TextStyle(fontSize: 13),
              ),
              secondary: Text(
                '${fa(tasks.fold<int>(0, (sum, t) => sum + t.minutes))} دقیقه',
                style: const TextStyle(color: studyGreen, fontSize: 12),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'از دکمه تقویم بالا، برنامه های انجام نشده همین نما را به فایل تقویم تبدیل کنید.',
            style: TextStyle(fontSize: 11, height: 2),
          ),
          if (tasks.isEmpty)
            const StudyEmpty(
              icon: Icons.event_note_outlined,
              title: 'برای این روز برنامه ای ندارید.',
              message:
                  'یک هدف قابل انجام بنویسید؛ مثلا مرور پنج ماده از قانون مدنی.',
            ),
          for (final task in tasks)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: StudyPanel(
                child: Column(
                  children: [
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: task.done,
                      onChanged: (_) => studyAction(
                        context,
                        () => ref
                            .read(studyProvider.notifier)
                            .toggleTask(task.id),
                      ),
                      title: Text(
                        task.title,
                        style: TextStyle(
                          fontSize: 14,
                          height: 2,
                          decoration: task.done
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                      subtitle: Text(
                        '${fa(task.minutes)} دقیقه • ${persianDate(DateTime.parse(task.day))}',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: IconButton(
                        tooltip: 'حذف برنامه',
                        onPressed: () async {
                          if (await studyConfirm(
                                context,
                                title: 'حذف برنامه؟',
                                text: task.title,
                                confirm: 'حذف',
                              ) &&
                              context.mounted) {
                            final controller = ref.read(studyProvider.notifier);
                            final ok = await studyAction(
                              context,
                              () => controller.deleteTask(task.id),
                            );
                            if (context.mounted)
                              studyUndo(
                                context,
                                ok
                                    ? 'برنامه حذف شد.'
                                    : 'حذف برنامه ذخیره نشد؛ میتوانید آن را بازگردانید.',
                                () => controller.restoreTask(task),
                              );
                          }
                        },
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 20,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _addTask(BuildContext context) async {
    var title = '';
    double minutes = 25;
    final result = await showDialog<StudyTask>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          scrollable: true,
          title: const Text('برنامه جدید'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  persianDate(selected),
                  style: const TextStyle(color: studyGreen, fontSize: 12),
                ),
                const SizedBox(height: 15),
                TextFormField(
                  initialValue: title,
                  onChanged: (v) => title = v,
                  maxLength: 160,
                  decoration: const InputDecoration(
                    labelText: 'چه چیزی مطالعه میکنید؟',
                  ),
                  minLines: 1,
                  maxLines: 3,
                ),
                const SizedBox(height: 14),
                Text('زمان: ${fa(minutes.round())} دقیقه'),
                Slider(
                  value: minutes,
                  min: 5,
                  max: 180,
                  divisions: 35,
                  label: fa(minutes.round()),
                  onChanged: (v) => set(() => minutes = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('انصراف'),
            ),
            FilledButton(
              onPressed: () {
                if (title.trim().isEmpty) return;
                Navigator.pop(
                  c,
                  StudyTask(
                    id: 'task-${DateTime.now().microsecondsSinceEpoch}',
                    title: title.trim(),
                    day: dayKey(selected),
                    minutes: minutes.round(),
                  ),
                );
              },
              child: const Text('افزودن'),
            ),
          ],
        ),
      ),
    );
    if (result != null && context.mounted)
      await studyAction(
        context,
        () => ref.read(studyProvider.notifier).addTask(result),
      );
  }
}

class FocusScreen extends ConsumerStatefulWidget {
  const FocusScreen({super.key});
  @override
  ConsumerState<FocusScreen> createState() => _FocusScreenState();
}

class _FocusScreenState extends ConsumerState<FocusScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(focusClockProvider.notifier).synchronize();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed)
      ref.read(focusClockProvider.notifier).synchronize();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final clock = ref.watch(focusClockProvider);
    final controller = ref.read(focusClockProvider.notifier);
    final study = ref.watch(studyProvider);
    final progress = (1 - clock.seconds / (clock.minutes * 60))
        .clamp(0, 1)
        .toDouble();
    return StudyScaffold(
      title: 'اتاق تمرکز',
      child: Column(
        children: [
          const SizedBox(height: 15),
          const Icon(Icons.spa_outlined, size: 40, color: studyGreen),
          const SizedBox(height: 15),
          const Text(
            'فقط تو و یک قدم رو به جلو',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          const Text(
            'یک بازه آرام برای مطالعه بدون جابجایی بین کارها.',
            style: TextStyle(fontSize: 12, height: 2),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 35),
          SizedBox(
            width: min(245, MediaQuery.sizeOf(context).width - 80),
            height: min(245, MediaQuery.sizeOf(context).width - 80),
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox.expand(
                  child: CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 9,
                    color: const Color(0xFF90AA76),
                    backgroundColor: const Color(0xFFE7EEDD),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      label:
                          'زمان باقی مانده ${fa(clock.seconds ~/ 60)} دقیقه و ${fa(clock.seconds % 60)} ثانیه',
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${fa(clock.seconds ~/ 60)}:${fa((clock.seconds % 60).toString().padLeft(2, '0'))}',
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(
                            fontSize: 52,
                            fontWeight: FontWeight.bold,
                            color: studyGreen,
                          ),
                        ),
                      ),
                    ),
                    Text(
                      clock.saving
                          ? 'در حال ذخیره جلسه...'
                          : clock.saveError
                          ? 'ذخیره کامل نشده'
                          : clock.completed
                          ? 'جلسه کامل شد ✦'
                          : clock.running
                          ? 'در حال تمرکز'
                          : 'آماده شروع',
                      style: const TextStyle(color: studyGreen, fontSize: 12),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 30),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              for (final minute in [15, 25, 45])
                ChoiceChip(
                  label: Text('${fa(minute)} دقیقه'),
                  selected: clock.minutes == minute,
                  onSelected: clock.running || clock.pendingSave
                      ? null
                      : (_) => controller.configure(minute),
                ),
            ],
          ),
          const SizedBox(height: 24),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              FilledButton.icon(
                onPressed: clock.pendingSave
                    ? null
                    : clock.running
                    ? controller.pause
                    : controller.start,
                icon: Icon(
                  clock.running
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                ),
                label: Text(
                  clock.running
                      ? 'مکث'
                      : clock.completed
                      ? 'جلسه تازه'
                      : 'شروع تمرکز',
                ),
              ),
              OutlinedButton.icon(
                onPressed: clock.pendingSave
                    ? null
                    : () async {
                        if (clock.id.isEmpty ||
                            await studyConfirm(
                              context,
                              title: 'شروع دوباره؟',
                              text:
                                  'زمان جلسه ناتمام صفر میشود. فقط جلسه های کامل در آمار ثبت میشوند.',
                            ))
                          controller.reset();
                      },
                icon: const Icon(Icons.restart_alt_rounded),
                label: const Text('از ابتدا'),
              ),
            ],
          ),
          const SizedBox(height: 28),
          Semantics(
            liveRegion: true,
            child: Text(
              clock.saving
                  ? 'در حال ذخیره جلسه تمرکز...'
                  : clock.saveError
                  ? 'جلسه کامل شد اما ذخیره انجام نشد؛ دوباره تلاش کنید.'
                  : clock.completed
                  ? 'آفرین! ${fa(clock.minutes)} دقیقه تمرکز ثبت شد.'
                  : 'امروز ${fa(study.focusedMinutes(DateTime.now()))} دقیقه تمرکز کامل داشته اید.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                height: 2,
                color: studyGreen,
              ),
            ),
          ),
          if (clock.saveError)
            TextButton(
              onPressed: controller.persistCompletion,
              child: const Text('تلاش دوباره برای ذخیره جلسه'),
            ),
          const SizedBox(height: 20),
          const StudyPanel(
            child: Text(
              'زمان سنج هنگام جابجایی بین صفحه های اپ ادامه دارد. با بستن کامل فرایند برنامه جلسه ناتمام نگه داشته نمیشود. یادآوری یا اعلان پس زمینه سیستم در این نسخه فعال نیست.',
              style: TextStyle(fontSize: 11, height: 2.2),
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> editStudyNote(
  BuildContext context,
  WidgetRef ref, {
  Law? law,
  StudyNote? note,
}) async {
  final existing =
      note ??
      ref
          .read(studyProvider)
          .notes
          .where((n) => law != null && n.lawId == law.id)
          .firstOrNull;
  var title = existing?.title ?? law?.title ?? '';
  var body = existing?.body ?? '';
  final result = await showModalBottomSheet<StudyNote>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => Padding(
      padding: EdgeInsets.fromLTRB(
        22,
        0,
        22,
        MediaQuery.viewInsetsOf(c).bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'دفتر یادداشت من',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  tooltip: 'بستن',
                  onPressed: () => Navigator.pop(c),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            TextFormField(
              initialValue: title,
              onChanged: (v) => title = v,
              maxLength: 160,
              decoration: const InputDecoration(labelText: 'عنوان یادداشت'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              initialValue: body,
              onChanged: (v) => body = v,
              minLines: 5,
              maxLines: 10,
              maxLength: 20000,
              decoration: const InputDecoration(
                labelText: 'نکته های مهم شما',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 15),
            FilledButton(
              onPressed: () {
                if (title.trim().isEmpty || body.trim().isEmpty) {
                  studyMessage(c, 'عنوان و متن یادداشت را وارد کنید.');
                  return;
                }
                Navigator.pop(
                  c,
                  StudyNote(
                    id:
                        existing?.id ??
                        'note-${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 32).toRadixString(16)}',
                    title: title.trim(),
                    body: body.trim(),
                    updatedAt: DateTime.now(),
                    lawId: existing?.lawId ?? law?.id,
                  ),
                );
              },
              child: const Text('ذخیره یادداشت'),
            ),
          ],
        ),
      ),
    ),
  );
  if (result != null && context.mounted)
    await studyAction(
      context,
      () => ref.read(studyProvider.notifier).saveNote(result),
    );
}

class NotebookScreen extends ConsumerStatefulWidget {
  const NotebookScreen({super.key});
  @override
  ConsumerState<NotebookScreen> createState() => _NotebookScreenState();
}

class _NotebookScreenState extends ConsumerState<NotebookScreen> {
  String query = '';
  @override
  Widget build(BuildContext context) {
    final notes = ref
        .watch(studyProvider)
        .notes
        .where((n) => matchesSearch('${n.title} ${n.body}', query))
        .toList();
    return StudyScaffold(
      title: 'دفتر یادداشت',
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => editStudyNote(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('یادداشت تازه'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            decoration: const InputDecoration(
              labelText: 'جستجو در یادداشت ها',
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
            ),
            onChanged: (v) => setState(() => query = v),
          ),
          const SizedBox(height: 20),
          if (notes.isEmpty)
            const StudyEmpty(
              icon: Icons.edit_note_rounded,
              title: 'هنوز نکته ای اینجا نیست.',
              message:
                  'یادداشت تازه بنویسید یا کنار هر ماده قانونی، نکته شخصی خود را ذخیره کنید.',
            ),
          for (final note in notes)
            Padding(
              padding: const EdgeInsets.only(bottom: 13),
              child: StudyPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      note.title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        height: 2,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SelectableText(
                      note.body,
                      style: const TextStyle(fontSize: 13, height: 2.3),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      persianDate(note.updatedAt),
                      style: const TextStyle(fontSize: 10, color: studyGreen),
                    ),
                    Wrap(
                      spacing: 5,
                      children: [
                        TextButton.icon(
                          onPressed: () =>
                              editStudyNote(context, ref, note: note),
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: const Text('ویرایش'),
                        ),
                        IconButton(
                          tooltip: 'خواندن یادداشت',
                          onPressed: () => speakStudy(
                            context,
                            ref,
                            '${note.title}. ${note.body}',
                          ),
                          icon: const Icon(Icons.volume_up_outlined, size: 20),
                        ),
                        IconButton(
                          tooltip: 'اشتراک یادداشت',
                          onPressed: () => studyAction(context, () async {
                            await SharePlus.instance.share(
                              ShareParams(
                                text:
                                    '${note.title}\n\n${note.body}\n\nپرتوی قانون',
                              ),
                            );
                          }),
                          icon: const Icon(Icons.ios_share_rounded, size: 19),
                        ),
                        IconButton(
                          tooltip: 'حذف یادداشت',
                          onPressed: () async {
                            if (await studyConfirm(
                                  context,
                                  title: 'حذف یادداشت؟',
                                  text: 'این یادداشت از دستگاه حذف میشود.',
                                  confirm: 'حذف',
                                ) &&
                                context.mounted) {
                              final controller = ref.read(
                                studyProvider.notifier,
                              );
                              final ok = await studyAction(
                                context,
                                () => controller.deleteNote(note.id),
                              );
                              if (context.mounted)
                                studyUndo(
                                  context,
                                  ok
                                      ? 'یادداشت حذف شد.'
                                      : 'حذف یادداشت ذخیره نشد؛ میتوانید آن را بازگردانید.',
                                  () => controller.saveNote(note),
                                );
                            }
                          },
                          icon: const Icon(Icons.delete_outline, size: 20),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class InsightsScreen extends ConsumerWidget {
  const InsightsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final study = ref.watch(studyProvider);
    final prefs = ref.watch(preferencesControllerProvider);
    final now = dayOnly(DateTime.now());
    final metrics = subjectPerformance(prefs.history);
    final badges = [
      (
        name: 'اولین آزمون',
        done: prefs.history.isNotEmpty,
        icon: Icons.emoji_events_outlined,
      ),
      (
        name: 'پنج ماده مطالعه',
        done: prefs.read.length >= 5,
        icon: Icons.menu_book_outlined,
      ),
      (
        name: 'سه روز پیوسته',
        done: study.streak(now) >= 3,
        icon: Icons.local_fire_department_outlined,
      ),
      (
        name: 'سه جلسه تمرکز',
        done: study.focusLogs.length >= 3,
        icon: Icons.self_improvement_rounded,
      ),
    ];
    return StudyScaffold(
      title: 'تحلیل یادگیری',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'پیشرفت تو، با داده های خودت',
            style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          const Text(
            'این گزارش از کارنامه ها و جلسه های کامل ذخیره شده در همین دستگاه ساخته میشود؛ پیش بینی قبولی نیست.',
            style: TextStyle(fontSize: 12, height: 2.2),
          ),
          const SizedBox(height: 22),
          StudyPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'تمرکز هفت روز گذشته',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 23),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final scaler = MediaQuery.textScalerOf(context);
                    final chartWidth = max(
                      constraints.maxWidth,
                      7 * 64 * scaler.scale(1),
                    );
                    final chartHeight =
                        128 + scaler.scale(10) * 2 + scaler.scale(9) * 2;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (chartWidth > constraints.maxWidth)
                          const Text(
                            'برای دیدن همه روزها، نمودار را افقی پیمایش کنید.',
                            style: TextStyle(fontSize: 12),
                          ),
                        SingleChildScrollView(
                          key: const ValueKey('weekly-focus-scroll'),
                          scrollDirection: Axis.horizontal,
                          child: SizedBox(
                            width: chartWidth,
                            height: chartHeight,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                for (var i = 6; i >= 0; i--)
                                  Expanded(
                                    child: Builder(
                                      builder: (context) {
                                        final day = calendarDay(now, -i);
                                        final minutes = study.focusedMinutes(
                                          day,
                                        );
                                        final value =
                                            (minutes / study.dailyGoal)
                                                .clamp(0, 1)
                                                .toDouble();
                                        return Semantics(
                                          label:
                                              '${persianDate(day)}، ${fa(minutes)} دقیقه تمرکز',
                                          child: Tooltip(
                                            message:
                                                '${persianDate(day)}: ${fa(minutes)} دقیقه',
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 5,
                                                  ),
                                              child: Column(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.end,
                                                children: [
                                                  Text(
                                                    fa(minutes),
                                                    style: const TextStyle(
                                                      fontSize: 10,
                                                      color: studyGreen,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 6),
                                                  TweenAnimationBuilder<double>(
                                                    tween: Tween(
                                                      begin: 0,
                                                      end: value,
                                                    ),
                                                    duration:
                                                        MediaQuery.disableAnimationsOf(
                                                          context,
                                                        )
                                                        ? Duration.zero
                                                        : const Duration(
                                                            milliseconds: 500,
                                                          ),
                                                    builder:
                                                        (
                                                          context,
                                                          v,
                                                          child,
                                                        ) => Container(
                                                          height: v * 100,
                                                          decoration: BoxDecoration(
                                                            color: i == 0
                                                                ? studyGreen
                                                                : const Color(
                                                                    0xFFA8BD94,
                                                                  ),
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                  7,
                                                                ),
                                                          ),
                                                        ),
                                                  ),
                                                  const SizedBox(height: 10),
                                                  Text(
                                                    persianDate(
                                                      day,
                                                      short: true,
                                                    ),
                                                    style: const TextStyle(
                                                      fontSize: 9,
                                                    ),
                                                  ),
                                                ],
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
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 23),
          const Text(
            'عملکرد درس ها',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 13),
          if (metrics.isEmpty)
            const StudyEmpty(
              icon: Icons.insights_outlined,
              title: 'گزارش شما از اولین آزمون شروع میشود.',
              message:
                  'پس از پاسخگویی، دقت هر درس و نقاط نیازمند مرور را اینجا ببینید.',
            ),
          for (final m in metrics)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: StudyPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            m.subject,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        Text(
                          '${fa(m.percentText)}٪',
                          style: const TextStyle(
                            color: studyGreen,
                            fontSize: 19,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    LinearProgressIndicator(
                      value: m.fraction,
                      minHeight: 6,
                      color: studyGreen,
                      backgroundColor: const Color(0xFFEAF0E1),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '${fa(m.correct)} پاسخ صحیح از ${fa(m.attempts)} سوال ثبت شده',
                      style: const TextStyle(fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 18),
          const Text(
            'نشان های مسیر',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final b in badges)
                Chip(
                  avatar: Icon(
                    b.done ? b.icon : Icons.lock_outline_rounded,
                    size: 19,
                    color: b.done ? studyGreen : Colors.grey,
                  ),
                  label: Text(
                    b.name,
                    style: TextStyle(
                      fontSize: 11,
                      color: b.done ? studyGreen : Colors.grey,
                    ),
                  ),
                  backgroundColor: b.done
                      ? const Color(0xFFEAF2E2)
                      : const Color(0xFFF1F2EF),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});
  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool busy = false;
  Future<void> _export() async {
    setState(() => busy = true);
    try {
      await ref.read(studyProvider.notifier).flush();
      await ref.read(preferencesControllerProvider.notifier).flush();
      final study = ref.read(studyProvider);
      final prefs = ref.read(preferencesControllerProvider);
      final text = BackupData(
        study: study,
        saved: prefs.saved,
        read: prefs.read,
        history: prefs.history,
        audio: prefs.audio,
        large: prefs.large,
        contrast: prefs.contrast,
      ).encode();
      final folder = await getTemporaryDirectory();
      final file = File('${folder.path}/partove-ghanoun-backup.json');
      await file.writeAsString(text);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/json')],
          title: 'پشتیبان پرتوی قانون',
        ),
      );
    } on Object {
      if (mounted) studyMessage(context, 'ساخت پشتیبان انجام نشد.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _import() async {
    setState(() => busy = true);
    try {
      final file = await openFile(
        acceptedTypeGroups: [
          const XTypeGroup(
            label: 'پشتیبان پرتوی قانون',
            extensions: ['json'],
            mimeTypes: ['application/json', 'text/plain'],
          ),
        ],
      );
      if (file == null) return;
      if (await file.length() > 5 * 1024 * 1024)
        throw const FormatException('فایل بزرگ است.');
      final backup = detachedBackup(
        BackupData.decode(await file.readAsString()),
      );
      if (!mounted) return;
      if (!await studyConfirm(
        context,
        title: 'جایگزینی اطلاعات دستگاه؟',
        text:
            'این فایل شامل ${fa(backup.study.notes.length)} یادداشت، ${fa(backup.study.tasks.length)} برنامه و ${fa(backup.history.length)} کارنامه است. داده های فعلی جایگزین میشوند و آزمون ناتمام دستگاه پاک میشود. آزمون ناتمام داخل پشتیبان نیست. ابتدا از اطلاعات فعلی پشتیبان بگیرید. چون پشتیبان شناسه بانک ندارد، نشان ها، مواد خوانده شده و مرورهای متصل بازیابی نمیشوند و یادداشت ها بدون اتصال به ماده بازمیگردند.',
        confirm: 'بازیابی',
      ))
        return;
      ref.read(focusClockProvider.notifier).reset(discardPending: true);
      await ref.read(speechProvider).stop();
      await ref.read(studyProvider.notifier).flush();
      await ref.read(preferencesControllerProvider.notifier).flush();
      await ref.read(activeExamProvider.notifier).flush();
      await applyBackup(ref.read(preferencesProvider), backup);
      ref.invalidate(activeExamProvider);
      ref.invalidate(studyProvider);
      ref.invalidate(preferencesControllerProvider);
      if (mounted) studyMessage(context, 'اطلاعات با موفقیت بازیابی شد.');
    } on Object {
      if (mounted)
        studyMessage(
          context,
          'فایل معتبر نیست یا بازیابی انجام نشد. پشتیبان فعلی را نگه دارید.',
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StudyScaffold(
      title: 'پشتیبان و حریم خصوصی',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const StudyPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.shield_outlined, size: 40, color: studyGreen),
                SizedBox(height: 18),
                Text(
                  'دانسته هایت، در اختیار خودت',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
                SizedBox(height: 12),
                Text(
                  'یادداشت ها، برنامه ها، کارنامه ها، نشان ها، مرورها و تنظیمات در دستگاه ذخیره میشوند. فایل پشتیبان به صورت خودکار برای هیچ سروری فرستاده نمیشود.',
                  style: TextStyle(fontSize: 12, height: 2.3),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: busy ? null : _export,
            icon: const Icon(Icons.ios_share_rounded),
            label: const Text('دریافت و اشتراک پشتیبان'),
          ),
          const SizedBox(height: 13),
          OutlinedButton.icon(
            onPressed: busy ? null : _import,
            icon: const Icon(Icons.settings_backup_restore_rounded),
            label: const Text('بازیابی از فایل پشتیبان'),
          ),
          if (busy)
            const Padding(
              padding: EdgeInsets.all(20),
              child: Center(child: CircularProgressIndicator()),
            ),
          const SizedBox(height: 24),
          const Text(
            'پشتیبان رمزگذاری نشده است. آن را فقط در محل امن نگه دارید و برای افراد ناشناس نفرستید. موتور گفتار دستگاه ممکن است طبق تنظیمات خودش از شبکه استفاده کند.',
            style: TextStyle(fontSize: 12, height: 2.3),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: busy
                ? null
                : () async {
                    if (!await studyConfirm(
                      context,
                      title: 'پاک کردن سابقه جستجو؟',
                      text: 'فقط عبارت های جستجو حذف میشوند.',
                    ))
                      return;
                    if (context.mounted)
                      await studyAction(
                        context,
                        () => ref.read(studyProvider.notifier).clearSearches(),
                      );
                  },
            icon: const Icon(Icons.manage_search_rounded),
            label: const Text('پاک کردن سابقه جستجو'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: busy
                ? null
                : () async {
                    if (!await studyConfirm(
                      context,
                      title: 'پاک کردن محتوای ذخیره شده سرور؟',
                      text:
                          'فقط نسخه آفلاین سرور حذف میشود؛ بانک وارد شده و اطلاعات شخصی باقی میمانند.',
                    ))
                      return;
                    if (!context.mounted) return;
                    final ok = await studyAction(context, () async {
                      if (!await ref
                          .read(preferencesProvider)
                          .remove(contentCacheKey)) {
                        throw StateError('حذف نسخه آفلاین انجام نشد.');
                      }
                    });
                    if (ok && context.mounted)
                      studyMessage(
                        context,
                        'نسخه آفلاین حذف شد. محتوای باز شده تا پایان این اجرا در حافظه باقی میماند.',
                      );
                  },
            icon: const Icon(Icons.cloud_off_outlined),
            label: const Text('پاک کردن نسخه آفلاین سرور'),
          ),
        ],
      ),
    );
  }
}
