import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'models.dart';
import 'providers.dart';
import 'study_ui.dart';

/// Commentary is not legislation. Text and attribution are supplied separately.
/// No book is used as an automatic fallback when the editor omitted a note.
class LawCommentary extends ConsumerWidget {
  const LawCommentary({
    super.key,
    required this.law,
    this.color,
    this.fontSize = 14,
  });
  final Law law;
  final Color? color;
  final double fontSize;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final style = TextStyle(color: color, fontSize: fontSize, height: 2);
    if (law.note.trim().isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(
          'برای این ماده هنوز تفسیر مستند وارد نشده است. نبود تفسیر به معنی نبود اختلاف نظر حقوقی نیست.',
          style: style,
        ),
      );
    }
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        key: ValueKey('commentary-${law.id}'),
        tilePadding: EdgeInsets.zero,
        iconColor: color,
        collapsedIconColor: color,
        title: Text(
          'تفسیر و توضیح ماده',
          style: style.copyWith(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          'جدا از متن قانون؛ برای مشاهده باز کنید',
          style: style.copyWith(fontSize: 12),
        ),
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: SelectableText(law.note, style: style),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              law.noteCitation.isEmpty
                  ? 'منبع تفسیر ثبت نشده است؛ این متن را به استاد یا کتاب خاصی نسبت ندهید.'
                  : 'منبع تفسیر: ${law.noteCitation}',
              style: style.copyWith(fontSize: 12),
            ),
          ),
          if (law.noteSourceUrl.isNotEmpty)
            SelectableText(
              law.noteSourceUrl,
              textDirection: TextDirection.ltr,
              style: style.copyWith(fontSize: 12),
            ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              TextButton.icon(
                icon: const Icon(Icons.volume_up_outlined),
                label: const Text('خواندن تفسیر و منبع'),
                onPressed: () => speakStudy(
                  context,
                  ref,
                  'تفسیر و توضیح ماده. ${law.note}. ${law.noteCitation.isEmpty ? 'منبع تفسیر ثبت نشده است.' : 'منبع تفسیر. ${law.noteCitation}'}',
                ),
              ),
              TextButton.icon(
                icon: const Icon(Icons.stop_circle_outlined),
                label: const Text('توقف خواندن'),
                onPressed: () => ref.read(speechProvider).stop(),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Text(
              'این بخش توضیح آموزشی ارائه دهنده بانک است، نه متن مصوب قانون. منبع، نسخه کتاب و اصلاحات بعدی باید بررسی شوند.',
              style: style.copyWith(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}
