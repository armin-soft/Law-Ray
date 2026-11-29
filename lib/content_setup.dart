import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'content_import.dart';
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
  const ContentSetupPanel({super.key, this.current});
  final Content? current;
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
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 850),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(
                Icons.library_add_outlined,
                size: 46,
                color: studyGreen,
              ),
              const SizedBox(height: 18),
              Text(
                metadata == null
                    ? 'بانک محتوای دارای منبع وارد نشده است'
                    : 'منبع و مدیریت محتوای شما',
                style: const TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.bold,
                  height: 1.8,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'برنامه بانک یا کتاب ساختگی نمایش نمیدهد. برای آزمون و مطالعه، بانک JSON دارای مشخصات ارائه دهنده، تاریخ، مجوز و ارجاع هر سوال و ماده را وارد کنید. اعتبار حقوقی و حق انتشار فایل باید جداگانه بررسی شود.',
                style: TextStyle(height: 2.1),
              ),
              if (metadata != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: StudyPanel(
                    child: SelectableText(
                      '${metadata.title}\nارائه دهنده: ${metadata.publisher}\nتاریخ اعلام شده: ${fa(metadata.asOf)}\nمنبع: ${metadata.sourceDescription}\nمجوز اعلام شده: ${metadata.rights}\n\nاین اطلاعات، اعلام ارائه دهنده هستند؛ تایید رسمی نیستند.',
                      style: const TextStyle(height: 2),
                    ),
                  ),
                ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: busy ? null : _import,
                icon: const Icon(Icons.file_open_outlined),
                label: Text(
                  busy ? 'در حال ورود محتوا...' : 'ورود فایل بانک محتوا',
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: busy ? null : () => ref.invalidate(contentProvider),
                child: const Text('تلاش دوباره برای دریافت محتوا'),
              ),
              const SizedBox(height: 20),
              const Text(
                'ابزارهای شخصی، مستقل از وجود بانک محتوا کار میکنند.',
                style: TextStyle(height: 2),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  ActionChip(
                    label: const Text('یادداشت های من'),
                    onPressed: busy
                        ? null
                        : () => openStudyPage(context, const NotebookScreen()),
                  ),
                  ActionChip(
                    label: const Text('برنامه مطالعه'),
                    onPressed: busy
                        ? null
                        : () => openStudyPage(context, const PlannerScreen()),
                  ),
                  ActionChip(
                    label: const Text('زمان سنج مطالعه'),
                    onPressed: busy
                        ? null
                        : () => openStudyPage(context, const FocusScreen()),
                  ),
                  ActionChip(
                    label: const Text('کارنامه های قبلی'),
                    onPressed: busy
                        ? null
                        : () => openStudyPage(
                            context,
                            const _LocalHistoryScreen(),
                          ),
                  ),
                  ActionChip(
                    label: const Text('پشتیبان گیری'),
                    onPressed: busy
                        ? null
                        : () => openStudyPage(context, const BackupScreen()),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const Text(
                'کارنامه های قدیمی تصویر سوالات زمان آزمون را نگه میدارند. اگر ارجاع منبع در آنها ثبت نشده باشد، رسمی یا تایید شده محسوب نمیشوند.',
                style: TextStyle(fontSize: 12, height: 2),
              ),
              const SizedBox(height: 20),
              const ExamResumeCard(
                data: Content(questions: [], exams: [], laws: [], books: []),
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
