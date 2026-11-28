import 'dart:convert';
import 'study_models.dart';
import 'models.dart';

String _calendarText(String value) => value
    .replaceAll('\\', r'\\')
    .replaceAll('\r\n', '\n')
    .replaceAll('\r', '\n')
    .replaceAll('\n', r'\n')
    .replaceAll(';', r'\;')
    .replaceAll(',', r'\,')
    .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]'), '');
String _date(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}${value.month.toString().padLeft(2, '0')}${value.day.toString().padLeft(2, '0')}';
String _stamp(DateTime value) {
  final utc = value.toUtc();
  return '${_date(utc)}T${utc.hour.toString().padLeft(2, '0')}${utc.minute.toString().padLeft(2, '0')}${utc.second.toString().padLeft(2, '0')}Z';
}

/// RFC 5545 limits physical lines to 75 octets, not 75 Unicode characters.
String foldCalendarLine(String line) {
  final lines = <String>[];
  var current = StringBuffer();
  var length = 0;
  for (final rune in line.runes) {
    final character = String.fromCharCode(rune);
    final bytes = utf8.encode(character).length;
    if (length + bytes > 75) {
      lines.add(current.toString());
      current = StringBuffer(' ');
      length = 1;
    }
    current.write(character);
    length += bytes;
  }
  lines.add(current.toString());
  return lines.join('\r\n');
}

String studyCalendar(Iterable<StudyTask> tasks, {required DateTime now}) {
  final items = tasks.toList();
  if (items.isEmpty)
    throw const FormatException('برنامه ای برای خروجی وجود ندارد.');
  final ids = <String>{};
  final lines = <String>[
    'BEGIN:VCALENDAR',
    'VERSION:2.0',
    'PRODID:-//Partove Ghanoun//Study Planner//FA',
    'CALSCALE:GREGORIAN',
  ];
  for (final task in items) {
    StudyTask.fromJson(task.toJson());
    if (!ids.add(task.id))
      throw const FormatException('شناسه برنامه تکراری است.');
    final day = DateTime.parse(task.day);
    final uid = base64Url.encode(utf8.encode(task.id)).replaceAll('=', '');
    lines.addAll([
      'BEGIN:VEVENT',
      'UID:$uid@partove-ghanoun.invalid',
      'DTSTAMP:${_stamp(now)}',
      'DTSTART;VALUE=DATE:${_date(day)}',
      'DTEND;VALUE=DATE:${_date(calendarDay(day, 1))}',
      'SUMMARY:${_calendarText(persianText(task.title))}',
      'DESCRIPTION:${_calendarText('برنامه مطالعه در پرتوی قانون؛ زمان پیشنهادی: ${fa(task.minutes)} دقیقه. تنظیم یادآور در برنامه تقویم انجام میشود.')}',
      'CLASS:PRIVATE',
      'TRANSP:TRANSPARENT',
      'STATUS:CONFIRMED',
      'END:VEVENT',
    ]);
  }
  lines.add('END:VCALENDAR');
  return '${lines.map(foldCalendarLine).join('\r\n')}\r\n';
}
