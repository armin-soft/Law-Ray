import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:partove_ghanoun/calendar_export.dart';
import 'package:partove_ghanoun/study_models.dart';

void main() {
  String unfold(String text) => text.replaceAll('\r\n ', '');
  final now = DateTime.utc(2026, 11, 28, 12, 34, 56);
  test(
    'all-day events use Gregorian dates, UTC stamps, CRLF and exclusive ends',
    () {
      final text = studyCalendar(const [
        StudyTask(id: 'one', title: 'مطالعه', day: '2026-12-31'),
      ], now: now);
      expect(text, startsWith('BEGIN:VCALENDAR\r\nVERSION:2.0\r\n'));
      expect(text, endsWith('END:VCALENDAR\r\n'));
      expect(text, contains('DTSTAMP:20261128T123456Z\r\n'));
      expect(text, contains('DTSTART;VALUE=DATE:20261231\r\n'));
      expect(text, contains('DTEND;VALUE=DATE:20270101\r\n'));
      expect(text.replaceAll('\r\n', ''), isNot(contains('\n')));
      expect(text, contains('CLASS:PRIVATE\r\n'));
      expect(text, contains('TRANSP:TRANSPARENT\r\n'));
      expect(text, isNot(contains('BEGIN:VALARM')));
    },
  );
  test(
    'escapes property injection, backslashes, separators and carriage returns',
    () {
      final text = unfold(
        studyCalendar(const [
          StudyTask(
            id: 'safe-id',
            title: 'مرور, فصل; یک\\دو\r\nBEGIN:VEVENT',
            day: '2026-11-28',
          ),
        ], now: now),
      );
      expect(text, contains(r'SUMMARY:مرور\, فصل\; یک\\دو\nBEGIN:VEVENT'));
      expect(
        RegExp(r'^BEGIN:VEVENT\r?$', multiLine: true).allMatches(text).length,
        1,
      );
    },
  );
  test(
    'folding respects 75 UTF-8 octets without splitting Persian or emoji',
    () {
      final original = 'SUMMARY:${List.filled(100, 'قانون 📚').join()}';
      final folded = foldCalendarLine(original);
      for (final line in folded.split('\r\n')) {
        expect(utf8.encode(line).length, lessThanOrEqualTo(75));
      }
      expect(unfold(folded), original);
      expect(utf8.decode(utf8.encode(folded)), folded);
    },
  );
  test(
    'same task has stable UID across exports but different tasks do not',
    () {
      const tasks = [
        StudyTask(id: 'الف', title: 'اول', day: '2026-11-28'),
        StudyTask(id: 'ب', title: 'دوم', day: '2026-11-29'),
      ];
      List<String> uids(String text) => unfold(
        text,
      ).split('\r\n').where((l) => l.startsWith('UID:')).toList();
      final first = uids(studyCalendar(tasks, now: now));
      final next = uids(
        studyCalendar(tasks, now: now.add(const Duration(days: 1))),
      );
      expect(first, next);
      expect(first.toSet().length, 2);
    },
  );
  test('leap days use next calendar day, not a fixed 24-hour event', () {
    final text = studyCalendar(const [
      StudyTask(id: 'leap', title: 'مرور', day: '2028-02-29'),
    ], now: now);
    expect(text, contains('DTEND;VALUE=DATE:20280301'));
  });
  test('empty, invalid and duplicate task exports are rejected', () {
    expect(() => studyCalendar([], now: now), throwsFormatException);
    const task = StudyTask(id: 'duplicate', title: 'مرور', day: '2026-11-28');
    expect(() => studyCalendar([task, task], now: now), throwsFormatException);
    expect(
      () => studyCalendar(const [
        StudyTask(id: 'bad', title: '', day: '2026-11-28'),
      ], now: now),
      throwsFormatException,
    );
  });
}
