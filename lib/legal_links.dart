import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'models.dart';
import 'providers.dart';
import 'quiz.dart';
import 'reader.dart';

/// Links are supplied by the content editor, never inferred from similar text.
List<Law> linkedDocuments(Content data, Law law) => data.laws
    .where(
      (other) =>
          other.id != law.id &&
          (law.relatedLawIds.contains(other.id) ||
              other.relatedLawIds.contains(law.id)),
    )
    .toList(growable: false);

List<Question> linkedQuestions(Content data, int lawId) => data.questions
    .where((q) => q.lawIds.contains(lawId))
    .toList(growable: false);

class LegalLinks extends ConsumerWidget {
  const LegalLinks({super.key, required this.law});
  final Law law;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(contentProvider).asData?.value;
    // A reader left open across a bank replacement must not link equal IDs
    // from different sources. The active reader uses objects from its bank.
    if (data == null || !data.laws.any((item) => identical(item, law))) {
      return const SizedBox.shrink();
    }
    final documents = linkedDocuments(data, law);
    final questions = linkedQuestions(data, law.id);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'مدارک و سوالات مرتبط',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const Text(
              'پیوندهای اعلام شده در بانک محتوا؛ نه تفسیر یا تطبیق خودکار.',
              style: TextStyle(fontSize: 12),
            ),
            if (documents.isEmpty && questions.isEmpty)
              const Text('برای این مدرک پیوندی در بانک ثبت نشده است.'),
            for (final other in documents)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.link_rounded),
                title: Text(other.title),
                subtitle: Text(other.kind.label),
                onTap: () {
                  ref.read(speechProvider).stop();
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          LegalReader(laws: data.laws, initialId: other.id),
                    ),
                  );
                },
              ),
            if (questions.isNotEmpty)
              OutlinedButton.icon(
                icon: const Icon(Icons.quiz_outlined),
                label: Text(
                  'تمرین ${fa(questions.length > 500 ? 500 : questions.length)} سوال مرتبط',
                ),
                onPressed: () {
                  ref.read(speechProvider).stop();
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => QuizScreen(
                        exam: Exam(
                          id: 'linked-${law.id}',
                          title: 'تمرین مرتبط: ${law.title}',
                          subtitle:
                              'سوالات پیوند داده شده توسط ارائه دهنده بانک',
                          subject: 'همه',
                          level: 'تمرین',
                          minutes: 30,
                          color: 'green',
                          icon: 'Landmark',
                        ),
                        data: data,
                        questionOverride: questions.take(500).toList(),
                      ),
                    ),
                  );
                },
              ),
            if (questions.isNotEmpty)
              const Text(
                'زمان تمرین سی دقیقه است. پاسخ صحیح و ارجاع مطابق کلید ارائه دهنده نمایش داده میشود.',
                style: TextStyle(fontSize: 12),
              ),
          ],
        ),
      ),
    );
  }
}
