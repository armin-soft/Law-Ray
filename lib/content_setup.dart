import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'content_import.dart';
import 'design_system.dart';
import 'search.dart';
import 'legal_services.dart';
import 'exam_home.dart';
import 'content_repository.dart';
import 'exam_session_provider.dart';
import 'exam_resume_card.dart';
import 'models.dart';
import 'quiz.dart';
import 'providers.dart';
import 'study_models.dart';
import 'study_provider.dart';
import 'study_screens.dart';
import 'study_ui.dart';

class ContentSetupPanel extends ConsumerStatefulWidget {
  const ContentSetupPanel({super.key, this.current, this.manageOnly = false});
  final Content? current;
  final bool manageOnly;
  @override
  ConsumerState<ContentSetupPanel> createState() => _ContentSetupPanelState();
}

class _ContentSetupPanelState extends ConsumerState<ContentSetupPanel> {
  bool busy = false;
  Future<void> _import() async {
    if (busy) return;
    if (ref.read(activeExamProvider) != null) {
      studyMessage(context, 'ابتدا آزمون ناتمام را به پایان برسانید.');
      return;
    }
    setState(() => busy = true);
    try {
      final file = await openFile(
        acceptedTypeGroups: [
          const XTypeGroup(
            label: 'بانک محتوای دارای منبع',
            extensions: ['json'],
            mimeTypes: ['application/json', 'text/plain'],
          ),
        ],
      );
      if (file == null) return;
      if (await file.length() > ContentRepository.maxBytes)
        throw const FormatException('حجم بانک بیش از دو مگابایت است.');
      final text = await file.readAsString();
      final incoming = decodeProvidedContent(text);
      final m = incoming.metadata!;
      if (!mounted) return;
      final ok = await studyConfirm(
        context,
        title: 'ورود بانک محتوا؟',
        text:
            '${m.title}\nارائه دهنده: ${m.publisher}\nتاریخ اعلام شده: ${fa(m.asOf)}\n${fa(incoming.questions.length)} سوال، ${fa(incoming.laws.length)} ماده و ${fa(incoming.books.length)} مجموعه\nمنبع: ${m.sourceDescription}\nمجوز اعلام شده: ${m.rights}\n\nاین مشخصات توسط ارائه دهنده فایل اعلام شده اند و تایید رسمی یا حقوقی خودکار نیستند.\n\nبا تغییر شناسه بانک، نشان ها و مرور مواد بازنشانی و اتصال یادداشت ها به مواد جدا میشود؛ متن یادداشت، برنامه و کارنامه های قبلی باقی میمانند. پیش از جایگزینی، پشتیبان بگیرید.',
        confirm: 'ورود محتوا',
      );
      if (!mounted || !ok) return;
      final container = ProviderScope.containerOf(context, listen: false);
      final prefs = ref.read(preferencesProvider);
      await ref.read(studyProvider.notifier).flush();
      await ref.read(preferencesControllerProvider.notifier).flush();
      await ref.read(activeExamProvider.notifier).flush();
      if (!mounted) return;
      final settings = ref.read(preferencesControllerProvider);
      final snapshot = BackupData(
        study: ref.read(studyProvider),
        saved: settings.saved,
        read: settings.read,
        history: settings.history,
        audio: settings.audio,
        large: settings.large,
        contrast: settings.contrast,
      );
      await importProvidedContent(prefs, text, snapshot);
      container.invalidate(studyProvider);
      container.invalidate(preferencesControllerProvider);
      container.invalidate(activeExamProvider);
      container.invalidate(contentProvider);
      if (mounted)
        studyMessage(
          context,
          'بانک محتوا ذخیره شد. منبع هر مدرک را پیش از استناد بررسی کنید.',
        );
    } on Object catch (error) {
      if (mounted)
        studyMessage(
          context,
          error is FormatException
              ? '${error.message}'
              : 'ورود محتوا کامل نشد. فایل و پشتیبان خود را نگه دارید و دوباره تلاش کنید.',
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final metadata = widget.current?.metadata;
    final study = ref.watch(studyProvider);
    final settings = ref.watch(preferencesControllerProvider);
    final now = DateTime.now();
    final minutes = study.focusedMinutes(now);
    final focus = ref.watch(
      focusClockProvider.select(
        (clock) => (
          running: clock.running,
          paused: !clock.running && clock.id.isNotEmpty && !clock.completed,
        ),
      ),
    );
    final todayTasks = study.tasks.where((t) => t.day == dayKey(now));
    final completed = todayTasks.where((t) => t.done).length;
    final bank = Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF6F0E3),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.source_outlined,
                    color: Color(0xFF775A24),
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'محتوای مطالعه',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      height: 1.8,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              metadata == null
                  ? 'بانک محتوای دارای منبع وارد نشده است'
                  : 'منبع و مدیریت محتوای شما',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                height: 1.9,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'برای مطالعه قوانین و شرکت در آزمون، فایل بانک دارای منبع را وارد کنید. تا آن زمان تمام ابزارهای شخصی در دسترس شما هستند.',
              style: TextStyle(fontSize: 14, height: 2),
            ),
            if (metadata != null) ...[
              const SizedBox(height: 16),
              SelectableText(
                '${metadata.title}\nارائه دهنده: ${metadata.publisher}\nتاریخ اعلام شده: ${fa(metadata.asOf)}\nمنبع: ${metadata.sourceDescription}\nمجوز اعلام شده: ${metadata.rights}',
                style: const TextStyle(height: 2, fontSize: 14),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: busy ? null : _import,
              icon: const Icon(Icons.file_open_outlined),
              label: Text(
                busy ? 'در حال ورود محتوا...' : 'ورود فایل بانک محتوا',
              ),
            ),
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: busy ? null : () => ref.invalidate(contentProvider),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('تلاش دوباره برای دریافت محتوا'),
            ),
            const Divider(height: 32),
            const Text(
              'بانک یا کتاب ساختگی نمایش داده نمیشود. مشخصات فایل، اعلام ارائه دهنده است؛ اعتبار حقوقی، آخرین اصلاحات و حق انتشار باید جداگانه بررسی شوند.',
              style: TextStyle(fontSize: 13, height: 2),
            ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: 12),
              title: const Text(
                'راهنمای فایل و سوابق',
                style: TextStyle(fontSize: 14),
              ),
              children: const [
                Text(
                  '۱. فایل اسکن ابتدا باید به متن تبدیل و با صفحه اصلی تطبیق داده شود.\n۲. متن قانون و تفسیر آن جدا ثبت میشوند؛ تفسیر باید نام کتاب، نویسنده، چاپ و صفحه داشته باشد.\n۳. سوال، چهار گزینه، کلید و توضیح با ارجاع و حق استفاده روشن در بانک ثبت میشوند.\n۴. فایل JSON تا دو مگابایت از همین صفحه وارد میشود. PDF یا صوت، خودکار به سوال و تفسیر تبدیل نمیشود.\n\nپیش از جایگزینی پشتیبان بگیرید. کارنامه قبلی تصویر سوالات همان آزمون را نگه میدارد. مشخصات منبع اعلام ارائه دهنده است و تایید حقوقی خودکار نیست.',
                  style: TextStyle(fontSize: 13, height: 2),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    if (widget.manageOnly)
      return SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: bank,
          ),
        ),
      );
    final bankSummary = Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: const Color(0xFFF0EEE4),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE1DECF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(
            Icons.folder_open_rounded,
            color: StudioColors.jade,
            size: 30,
          ),
          const SizedBox(height: 16),
          Text(
            metadata == null
                ? 'بانک محتوای دارای منبع وارد نشده است'
                : metadata.title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              height: 1.9,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            metadata == null
                ? 'برای مطالعه قوانین و آزمون ها، فایل بانک خود را اضافه کنید.'
                : 'ارائه دهنده: ${metadata.publisher}\nتاریخ اعلام شده: ${fa(metadata.asOf)}',
            style: const TextStyle(
              fontSize: 13,
              height: 2,
              color: StudioColors.muted,
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: busy ? null : _import,
            icon: const Icon(Icons.add_rounded, size: 19),
            label: Text(busy ? 'در حال ورود...' : 'ورود محتوای مطالعه'),
          ),
          TextButton(
            onPressed: () => openStudyPage(
              context,
              Scaffold(
                appBar: AppBar(title: const Text('منبع و ورود محتوا')),
                body: ContentSetupPanel(
                  current: widget.current,
                  manageOnly: true,
                ),
              ),
            ),
            child: const Text('جزئیات منبع و راهنمای ورود'),
          ),
          const Divider(height: 24),
          const Text(
            'مشخصات فایل، اعلام ارائه دهنده است؛ تایید حقوقی یا تضمین آخرین اصلاحات نیست.',
            style: TextStyle(
              fontSize: 12,
              height: 2,
              color: StudioColors.muted,
            ),
          ),
        ],
      ),
    );
    final tools = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const WorkspaceHeading(
          'میز مطالعه شما',
          subtitle: 'ابزارهای روزمره، کنار هم.',
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  focus.running
                      ? 'جلسه تمرکز فعال'
                      : focus.paused
                      ? 'جلسه متوقف شده'
                      : 'زمان سنج شخصی مطالعه',
                ),
                TextButton.icon(
                  onPressed: busy
                      ? null
                      : () => openStudyPage(context, const FocusScreen()),
                  icon: const Icon(Icons.timelapse_rounded),
                  label: Text(
                    focus.running || focus.paused
                        ? 'ادامه جلسه تمرکز'
                        : 'شروع تمرکز',
                  ),
                ),
              ],
            ),
          ),
        ),
        WorkspaceGrid(
          maximum: 2,
          minimumWidth: 138,
          children: [
            WorkspaceToolCard(
              title: 'یادداشت های من',
              description: 'نکته ها و برداشت های خود را بنویسید و پیدا کنید.',
              detail: '${fa(study.notes.length)} یادداشت ذخیره شده',
              icon: Icons.edit_note_rounded,
              onTap: busy
                  ? null
                  : () => openStudyPage(context, const NotebookScreen()),
            ),
            WorkspaceToolCard(
              title: 'برنامه مطالعه',
              description: 'برای روزهای پیش رو، برنامه قابل انجام بسازید.',
              detail: todayTasks.isEmpty
                  ? 'امروز برنامه ای ثبت نشده'
                  : '${fa(completed)} از ${fa(todayTasks.length)} برنامه امروز انجام شده',
              icon: Icons.calendar_month_outlined,
              color: const Color(0xFF5965A1),
              onTap: busy
                  ? null
                  : () => openStudyPage(context, const PlannerScreen()),
            ),
            WorkspaceToolCard(
              title: 'زمان سنج مطالعه',
              description: 'با یک بازه تمرکز، مطالعه را همین حالا شروع کنید.',
              detail: '${fa(minutes)} دقیقه تمرکز کامل امروز',
              icon: Icons.timelapse_rounded,
              color: const Color(0xFF96612B),
              onTap: busy
                  ? null
                  : () => openStudyPage(context, const FocusScreen()),
            ),
            WorkspaceToolCard(
              title: 'کارنامه های قبلی',
              description: 'پاسخ ها و نتیجه آزمون های ذخیره شده را مرور کنید.',
              detail: '${fa(settings.history.length)} کارنامه در دستگاه',
              icon: Icons.insights_rounded,
              color: const Color(0xFF337A88),
              onTap: busy
                  ? null
                  : () => openStudyPage(context, const _LocalHistoryScreen()),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 12,
            ),
            leading: const Icon(Icons.backup_outlined),
            title: const Text(
              'پشتیبان گیری',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: const Text(
              'یک نسخه از اطلاعات شخصی خود نگه دارید.',
              style: TextStyle(height: 1.9),
            ),
            trailing: const Icon(Icons.chevron_left_rounded),
            onTap: busy
                ? null
                : () => openStudyPage(context, const BackupScreen()),
          ),
        ),
      ],
    );
    return SingleChildScrollView(
      key: const PageStorageKey('workspace-home'),
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 400 ? 16 : 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              WorkspaceIdentity(
                title: study.name.isEmpty
                    ? 'میز کار شما'
                    : '${study.name}، خوش آمدید',
                subtitle: persianDate(now),
                onProfile: () => editProfile(context, ref),
              ),
              SearchEntryBar(data: widget.current ?? emptySearchContent),
              ExamHome(
                data: widget.current ?? emptySearchContent,
                onManage: () => openStudyPage(
                  context,
                  Scaffold(
                    appBar: AppBar(title: const Text('منبع و ورود محتوا')),
                    body: ContentSetupPanel(
                      current: widget.current,
                      manageOnly: true,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              LegalServices(
                data: widget.current ?? emptySearchContent,
                onManage: () => openStudyPage(
                  context,
                  Scaffold(
                    appBar: AppBar(title: const Text('منبع و ورود محتوا')),
                    body: ContentSetupPanel(
                      current: widget.current,
                      manageOnly: true,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              WorkspaceMetricStrip(
                children: [
                  WorkspaceMetric(
                    value: fa(minutes),
                    label: 'دقیقه تمرکز امروز',
                    icon: Icons.timer_outlined,
                  ),
                  WorkspaceMetric(
                    value: fa(study.notes.length),
                    label: 'یادداشت شخصی',
                    icon: Icons.sticky_note_2_outlined,
                  ),
                  WorkspaceMetric(
                    value: fa(todayTasks.length - completed),
                    label: 'برنامه باقی مانده امروز',
                    icon: Icons.checklist_rounded,
                  ),
                ],
              ),
              const SizedBox(height: 28),
              const ExamResumeCard(
                data: Content(questions: [], exams: [], laws: [], books: []),
              ),
              LayoutBuilder(
                builder: (context, c) {
                  final split =
                      c.maxWidth >= 900 &&
                      MediaQuery.textScalerOf(context).scale(1) <= 1.4;
                  if (!split)
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        tools,
                        const SizedBox(height: 24),
                        bankSummary,
                      ],
                    );
                  return Row(
                    key: const ValueKey('workspace-two-pane'),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 2, child: tools),
                      const SizedBox(width: 24),
                      Expanded(child: bankSummary),
                    ],
                  );
                },
              ),
              const SizedBox(height: 28),
              const Text(
                'پرتوی قانون • فضای شخصی یادگیری حقوق',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, height: 2),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LocalHistoryScreen extends ConsumerWidget {
  const _LocalHistoryScreen();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(preferencesControllerProvider).history;
    final data =
        ref.watch(contentProvider).asData?.value ??
        const Content(questions: [], exams: [], laws: [], books: []);
    return StudyScaffold(
      title: 'کارنامه های قبلی',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'اینها سوابق محلی هستند. ارجاع ثبت نشده یا نبود بانک فعلی به معنی تایید حقوقی سوالات قبلی نیست. تلاش دوباره فقط با تطبیق سوالات در بانک فعلی فعال میشود.',
            style: TextStyle(height: 2),
          ),
          if (history.isEmpty)
            const StudyEmpty(
              icon: Icons.history,
              title: 'کارنامه ای ثبت نشده است.',
              message: 'پس از تکمیل آزمون، نتیجه اینجا نگهداری میشود.',
            ),
          for (final result in history)
            Card(
              child: ListTile(
                isThreeLine: true,
                title: Text(result.title),
                subtitle: Text(
                  '${fa(result.correct)} صحیح از ${fa(result.total)} سوال\n${fa(result.percentText)}٪',
                ),
                onTap: () => openStudyPage(
                  context,
                  ResultScreen(result: result, data: data),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
