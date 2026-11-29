import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'models.dart';
import 'providers.dart';

const studyGreen = Color(0xFF245F4B);
const studyGold = Color(0xFFC5A66C);
String persianDate(DateTime date, {bool short = false}) {
  final j = Jalali.fromDateTime(date);
  if (short) return fa('${j.month}/${j.day}');
  const months = [
    'فروردین',
    'اردیبهشت',
    'خرداد',
    'تیر',
    'مرداد',
    'شهریور',
    'مهر',
    'آبان',
    'آذر',
    'دی',
    'بهمن',
    'اسفند',
  ];
  return '${fa(j.day)} ${months[j.month - 1]} ${fa(j.year)}';
}

void studyMessage(BuildContext context, String message) {
  if (context.mounted)
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
}

Future<bool> studyAction(
  BuildContext context,
  Future<void> Function() operation,
) async {
  try {
    await operation();
    return true;
  } on Object {
    if (context.mounted)
      studyMessage(
        context,
        'ذخیره یا اجرای عملیات انجام نشد. دوباره تلاش کنید.',
      );
    return false;
  }
}

Future<void> speakStudy(
  BuildContext context,
  WidgetRef ref,
  String text,
) async {
  final ok = await ref.read(speechProvider).speak(text);
  if (!ok && context.mounted)
    studyMessage(
      context,
      'صدای فارسی در دستگاه در دسترس نیست. از تنظیمات گفتار یا صفحه خوان استفاده کنید.',
    );
}

void studyUndo(
  BuildContext context,
  String message,
  Future<void> Function() restore,
) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(message),
      duration: const Duration(seconds: 10),
      action: SnackBarAction(
        label: 'واگرد',
        onPressed: () async {
          try {
            await restore();
            if (context.mounted)
              studyMessage(context, 'مورد حذف شده بازگردانده شد.');
          } on Object {
            if (context.mounted)
              studyUndo(
                context,
                'ذخیره بازگردانی انجام نشد. دوباره تلاش کنید.',
                restore,
              );
          }
        },
      ),
    ),
  );
}

Future<bool> studyConfirm(
  BuildContext context, {
  required String title,
  required String text,
  String confirm = 'تایید',
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        scrollable: true,
        title: Text(title),
        content: SingleChildScrollView(
          child: Text(text, style: const TextStyle(height: 2)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(confirm),
          ),
        ],
      ),
    ) ??
    false;

class StudyScaffold extends StatelessWidget {
  const StudyScaffold({
    super.key,
    required this.title,
    required this.child,
    this.actions,
    this.floatingActionButton,
  });
  final String title;
  final Widget child;
  final List<Widget>? actions;
  final Widget? floatingActionButton;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(title, style: const TextStyle(fontSize: 19)),
      actions: actions,
    ),
    floatingActionButton: floatingActionButton,
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 95),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 850),
            child: child,
          ),
        ),
      ),
    ),
  );
}

class StudyPanel extends StatelessWidget {
  const StudyPanel({super.key, required this.child, this.color});
  final Widget child;
  final Color? color;
  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    color: color,
    child: Padding(padding: const EdgeInsets.all(20), child: child),
  );
}

class StudyEmpty extends StatelessWidget {
  const StudyEmpty({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
  });
  final IconData icon;
  final String title, message;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 45, horizontal: 15),
    child: Column(
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: Color(0xFFECF2E5),
          ),
          child: Icon(icon, color: studyGreen, size: 35),
        ),
        const SizedBox(height: 20),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 12,
            height: 2.2,
            color: Color(0xFF75836C),
          ),
        ),
      ],
    ),
  );
}

void openStudyPage(BuildContext context, Widget page) =>
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
