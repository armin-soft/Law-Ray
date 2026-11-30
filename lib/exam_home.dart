import 'package:flutter/material.dart';
import 'design_system.dart';
import 'main.dart' show ExamsPage, openExam;
import 'models.dart';
import 'study_screens.dart' show CustomExamScreen;

/// The product's primary action is the timed quiz, not the personal timer.
class ExamHome extends StatelessWidget {
  const ExamHome({super.key, required this.data, required this.onManage});
  final Content data;
  final VoidCallback onManage;
  @override
  Widget build(BuildContext context) {
    final available = data.questions.isNotEmpty;
    return WorkspaceHero(
      eyebrow: 'آزمون حقوقی • پاسخ فوری',
      title: 'بخوانید. پاسخ بدهید. پیشرفت کنید.',
      description: available
          ? '${fa(data.questions.length)} سوال در بانک فعلی؛ آزمون زماندار، نمایش فوری پاسخ صحیح و کارنامه با کلید نهایی.'
          : 'آزمون زماندار با پاسخ فوری و کارنامه. برای شروع، بانک سوال دارای منبع وارد کنید؛ سوال ساختگی نمایش داده نمیشود.',
      actions: [
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: StudioColors.gold,
            foregroundColor: StudioColors.navy,
          ),
          icon: Icon(
            available ? Icons.play_arrow_rounded : Icons.file_open_outlined,
          ),
          label: Text(available ? 'شروع آزمون' : 'افزودن بانک سوال'),
          onPressed: !available
              ? onManage
              : () {
                  if (data.exams.isNotEmpty) {
                    openExam(context, data.exams.first, data);
                  } else {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => CustomExamScreen(data: data),
                      ),
                    );
                  }
                },
        ),
        TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: Colors.white),
          icon: const Icon(Icons.format_list_bulleted_rounded),
          label: const Text('انتخاب و ساخت آزمون'),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => Scaffold(
                appBar: AppBar(title: const Text('آزمون ها')),
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(18),
                  child: ExamsPage(data: data),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
