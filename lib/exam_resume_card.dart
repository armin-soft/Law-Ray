import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'exam_session_provider.dart';
import 'models.dart';
import 'quiz.dart';
import 'study_ui.dart';

class ExamResumeCard extends ConsumerWidget {
  const ExamResumeCard({super.key, required this.data});
  final Content data;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(activeExamProvider);
    if (draft == null) return const SizedBox.shrink();
    final ended =
        draft.finishingAt != null ||
        draft.allAnswered ||
        draft.remaining(ref.read(examNowProvider)()) == 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: StudyPanel(
        color: const Color(0xFFF5EFDF),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Icon(Icons.restore_rounded, color: studyGreen),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'آزمون ناتمام شما محفوظ است',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              draft.exam.title,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 9),
            Text(
              '${fa(draft.answers.length)} پاسخ از ${fa(draft.questions.length)} سوال ذخیره شده است. ${ended ? 'برای ثبت نهایی و نمایش کارنامه وارد شوید.' : 'با ادامه، زمان از مهلت اصلی محاسبه میشود؛ خروج از برنامه زمان را متوقف نکرده است.'}',
              style: const TextStyle(fontSize: 12, height: 2.2),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () => openStudyPage(
                context,
                QuizScreen(exam: draft.exam, data: data, resumeDraft: draft),
              ),
              icon: Icon(
                ended
                    ? Icons.assignment_turned_in_outlined
                    : Icons.play_arrow_rounded,
              ),
              label: Text(ended ? 'ثبت و نمایش کارنامه' : 'ادامه آزمون ناتمام'),
            ),
          ],
        ),
      ),
    );
  }
}
