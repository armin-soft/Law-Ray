import 'dart:convert';
import 'dart:math';
import 'models.dart';

/// Search normalization is intentionally separate from display text.
String normalizePersian(String text) {
  var value = text
      .toLowerCase()
      .replaceAll('ي', 'ی')
      .replaceAll('ى', 'ی')
      .replaceAll('ك', 'ک')
      .replaceAll('\u200c', ' ')
      .replaceAll('ـ', '');
  for (var i = 0; i < 10; i++) {
    value = value
        .replaceAll('۰۱۲۳۴۵۶۷۸۹'[i], '$i')
        .replaceAll('٠١٢٣٤٥٦٧٨٩'[i], '$i');
  }
  return value
      .replaceAll(RegExp(r'[\u064B-\u065F\u0670]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

bool matchesSearch(String value, String query) {
  final source = normalizePersian(value);
  return normalizePersian(query).split(' ').every(source.contains);
}

String dayKey(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
DateTime dayOnly(DateTime date) => DateTime(date.year, date.month, date.day);
DateTime calendarDay(DateTime date, int offset) =>
    DateTime(date.year, date.month, date.day + offset);

class StudyNote {
  const StudyNote({
    required this.id,
    required this.title,
    required this.body,
    required this.updatedAt,
    this.lawId,
  });
  final String id, title, body;
  final DateTime updatedAt;
  final int? lawId;
  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'body': body,
    'updatedAt': updatedAt.toIso8601String(),
    'lawId': lawId,
  };
  factory StudyNote.fromJson(Map<String, dynamic> j) {
    final note = StudyNote(
      id: j['id'] as String,
      title: persianText(j['title'] as String),
      body: persianText(j['body'] as String),
      updatedAt: DateTime.parse(j['updatedAt'] as String),
      lawId: j['lawId'] as int?,
    );
    if (note.id.isEmpty || note.title.length > 160 || note.body.length > 20000)
      throw const FormatException('یادداشت نامعتبر است.');
    return note;
  }
}

class StudyTask {
  const StudyTask({
    required this.id,
    required this.title,
    required this.day,
    this.minutes = 25,
    this.done = false,
  });
  final String id, title, day;
  final int minutes;
  final bool done;
  StudyTask toggle() =>
      StudyTask(id: id, title: title, day: day, minutes: minutes, done: !done);
  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'day': day,
    'minutes': minutes,
    'done': done,
  };
  factory StudyTask.fromJson(Map<String, dynamic> j) {
    final task = StudyTask(
      id: j['id'] as String,
      title: persianText(j['title'] as String),
      day: j['day'] as String,
      minutes: j['minutes'] as int,
      done: j['done'] as bool,
    );
    if (task.id.isEmpty ||
        task.title.trim().isEmpty ||
        task.title.length > 160 ||
        task.minutes < 5 ||
        task.minutes > 180 ||
        DateTime.parse(task.day).year < 1900 ||
        DateTime.parse(task.day).year > 2200 ||
        dayKey(DateTime.parse(task.day)) != task.day)
      throw const FormatException('برنامه مطالعه نامعتبر است.');
    return task;
  }
}

class ReviewProgress {
  const ReviewProgress({
    required this.lawId,
    required this.due,
    this.interval = 0,
    this.repetitions = 0,
  });
  final int lawId, interval, repetitions;
  final DateTime due;

  /// A transparent Leitner-style interval schedule, not an AI prediction.
  ReviewProgress grade(bool remembered, DateTime now) {
    final next = remembered
        ? (interval == 0
              ? 1
              : interval == 1
              ? 3
              : min(interval * 2, 60))
        : 1;
    return ReviewProgress(
      lawId: lawId,
      due: calendarDay(now, next),
      interval: next,
      repetitions: remembered ? repetitions + 1 : 0,
    );
  }

  Map<String, dynamic> toJson() => {
    'lawId': lawId,
    'due': due.toIso8601String(),
    'interval': interval,
    'repetitions': repetitions,
  };
  factory ReviewProgress.fromJson(Map<String, dynamic> j) {
    final progress = ReviewProgress(
      lawId: j['lawId'] as int,
      due: DateTime.parse(j['due'] as String),
      interval: j['interval'] as int,
      repetitions: j['repetitions'] as int,
    );
    if (progress.interval < 0 ||
        progress.interval > 60 ||
        progress.repetitions < 0)
      throw const FormatException('مرور نامعتبر است.');
    return progress;
  }
}

class FocusLog {
  const FocusLog({required this.id, required this.date, required this.minutes});
  final String id;
  final DateTime date;
  final int minutes;
  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'minutes': minutes,
  };
  factory FocusLog.fromJson(Map<String, dynamic> j) {
    final log = FocusLog(
      id: j['id'] as String,
      date: DateTime.parse(j['date'] as String),
      minutes: j['minutes'] as int,
    );
    if (log.id.isEmpty || log.minutes < 1 || log.minutes > 180)
      throw const FormatException('جلسه تمرکز نامعتبر است.');
    return log;
  }
}

class StudyState {
  const StudyState({
    this.name = '',
    this.dailyGoal = 25,
    this.notes = const [],
    this.tasks = const [],
    this.reviews = const {},
    this.focusLogs = const [],
    this.searches = const [],
    this.activity = const {},
    this.readerSize = 18,
    this.readerTone = 'paper',
    this.lastLawId,
    this.haptics = true,
    this.speechRate = .45,
    this.rewardedExamSessions = const [],
  });
  final String name, readerTone;
  final int dailyGoal;
  final List<StudyNote> notes;
  final List<StudyTask> tasks;
  final Map<int, ReviewProgress> reviews;
  final List<FocusLog> focusLogs;
  final List<String> searches, rewardedExamSessions;
  final Map<String, int> activity;
  final double readerSize, speechRate;
  final int? lastLawId;
  final bool haptics;
  StudyState copyWith({
    String? name,
    int? dailyGoal,
    List<StudyNote>? notes,
    List<StudyTask>? tasks,
    Map<int, ReviewProgress>? reviews,
    List<FocusLog>? focusLogs,
    List<String>? searches,
    Map<String, int>? activity,
    double? readerSize,
    String? readerTone,
    int? lastLawId,
    bool? haptics,
    double? speechRate,
    List<String>? rewardedExamSessions,
  }) => StudyState(
    name: name ?? this.name,
    dailyGoal: dailyGoal ?? this.dailyGoal,
    notes: notes ?? this.notes,
    tasks: tasks ?? this.tasks,
    reviews: reviews ?? this.reviews,
    focusLogs: focusLogs ?? this.focusLogs,
    searches: searches ?? this.searches,
    activity: activity ?? this.activity,
    readerSize: readerSize ?? this.readerSize,
    readerTone: readerTone ?? this.readerTone,
    lastLawId: lastLawId ?? this.lastLawId,
    haptics: haptics ?? this.haptics,
    speechRate: speechRate ?? this.speechRate,
    rewardedExamSessions: rewardedExamSessions ?? this.rewardedExamSessions,
  );
  int focusedMinutes(DateTime day) => focusLogs
      .where((l) => dayKey(l.date) == dayKey(day))
      .fold(0, (s, l) => s + l.minutes);
  int streak(DateTime now) {
    var day = dayOnly(now);
    var count = 0;
    if ((activity[dayKey(day)] ?? 0) <= 0) day = calendarDay(day, -1);
    while ((activity[dayKey(day)] ?? 0) > 0) {
      count++;
      day = calendarDay(day, -1);
    }
    return count;
  }

  int get points => activity.values.fold(0, (a, b) => a + b);
  Map<String, dynamic> toJson() => {
    'name': name,
    'dailyGoal': dailyGoal,
    'notes': notes.map((e) => e.toJson()).toList(),
    'tasks': tasks.map((e) => e.toJson()).toList(),
    'reviews': reviews.values.map((e) => e.toJson()).toList(),
    'focusLogs': focusLogs.map((e) => e.toJson()).toList(),
    'searches': searches,
    'activity': activity,
    'readerSize': readerSize,
    'readerTone': readerTone,
    'lastLawId': lastLawId,
    'haptics': haptics,
    'speechRate': speechRate,
    'rewardedExamSessions': rewardedExamSessions,
  };
  factory StudyState.fromJson(Map<String, dynamic> j) {
    final reviews = (j['reviews'] as List)
        .map((e) => ReviewProgress.fromJson(e as Map<String, dynamic>))
        .toList();
    if (reviews.map((e) => e.lawId).toSet().length != reviews.length)
      throw const FormatException('شناسه مرور تکراری است.');
    final state = StudyState(
      name: persianText(j['name'] as String),
      dailyGoal: j['dailyGoal'] as int,
      notes: (j['notes'] as List)
          .map((e) => StudyNote.fromJson(e as Map<String, dynamic>))
          .toList(),
      tasks: (j['tasks'] as List)
          .map((e) => StudyTask.fromJson(e as Map<String, dynamic>))
          .toList(),
      reviews: {for (final review in reviews) review.lawId: review},
      focusLogs: (j['focusLogs'] as List)
          .map((e) => FocusLog.fromJson(e as Map<String, dynamic>))
          .toList(),
      searches: List<String>.from(j['searches'] as List),
      activity: Map<String, int>.from(j['activity'] as Map),
      readerSize: (j['readerSize'] as num).toDouble(),
      readerTone: j['readerTone'] as String,
      lastLawId: j['lastLawId'] as int?,
      haptics: j['haptics'] as bool,
      speechRate: (j['speechRate'] as num).toDouble(),
      rewardedExamSessions: List<String>.from(
        j['rewardedExamSessions'] as List? ?? const [],
      ),
    );
    if (state.rewardedExamSessions.length > 64 ||
        state.rewardedExamSessions.toSet().length !=
            state.rewardedExamSessions.length ||
        state.rewardedExamSessions.any(
          (id) => !RegExp(r'^[a-f0-9]{32}$').hasMatch(id),
        ) ||
        state.name.length > 60 ||
        state.dailyGoal < 5 ||
        state.dailyGoal > 180 ||
        !state.readerSize.isFinite ||
        state.readerSize < 14 ||
        state.readerSize > 30 ||
        !['paper', 'sepia', 'night'].contains(state.readerTone) ||
        !state.speechRate.isFinite ||
        state.speechRate < .2 ||
        state.speechRate > .7 ||
        state.notes.length > 1000 ||
        state.tasks.length > 1000 ||
        state.focusLogs.length > 1000 ||
        state.reviews.length > 10000 ||
        state.searches.length > 10 ||
        state.activity.length > 3660 ||
        state.activity.entries.any(
          (e) =>
              dayKey(DateTime.parse(e.key)) != e.key ||
              e.value < 0 ||
              e.value > 1000000,
        ) ||
        state.notes.map((e) => e.id).toSet().length != state.notes.length ||
        state.tasks.map((e) => e.id).toSet().length != state.tasks.length ||
        state.focusLogs.map((e) => e.id).toSet().length !=
            state.focusLogs.length) {
      throw const FormatException('ساختار اطلاعات مطالعه معتبر نیست.');
    }
    return state;
  }
}

List<Question> mistakeQuestions(
  List<ExamResult> history, {
  List<Question>? currentQuestions,
}) {
  final currentKeys = currentQuestions
      ?.map((q) => jsonEncode(q.toJson()))
      .toSet();
  final latest = <int, Question?>{};
  final ordered = [...history]..sort((a, b) => b.date.compareTo(a.date));
  for (final record in ordered) {
    for (final q in record.questions) {
      if (currentKeys != null && !currentKeys.contains(jsonEncode(q.toJson())))
        continue;
      if (latest.containsKey(q.id)) continue;
      final answer = record.answers
          .where((a) => a.questionId == q.id)
          .firstOrNull;
      latest[q.id] = answer?.selected == q.answer ? null : q;
    }
  }
  return latest.values.whereType<Question>().toList();
}

class SubjectPerformance {
  const SubjectPerformance(this.subject, this.correct, this.attempts);
  final String subject;
  final int correct, attempts;
  int get percent =>
      attempts == 0 ? 0 : (correct * 200 + attempts) ~/ (2 * attempts);
  String get percentText => ratioPercentText(correct, attempts);
  double get fraction => attempts == 0 ? 0 : correct / attempts;
}

List<SubjectPerformance> subjectPerformance(List<ExamResult> history) {
  final totals = <String, List<int>>{};
  for (final record in history) {
    for (final q in record.questions) {
      final t = totals.putIfAbsent(q.subject, () => [0, 0]);
      t[1]++;
      if (record.answers.any(
        (a) => a.questionId == q.id && a.selected == q.answer,
      ))
        t[0]++;
    }
  }
  return totals.entries
      .map((e) => SubjectPerformance(e.key, e.value[0], e.value[1]))
      .toList()
    ..sort(
      (a, b) => (a.correct * b.attempts).compareTo(b.correct * a.attempts),
    );
}

class BackupData {
  const BackupData({
    required this.study,
    required this.saved,
    required this.read,
    required this.history,
    this.audio = false,
    this.large = false,
    this.contrast = false,
  });
  final StudyState study;
  final Set<int> saved, read;
  final List<ExamResult> history;
  final bool audio, large, contrast;
  String encode() {
    final text = const JsonEncoder.withIndent('  ').convert({
      'app': 'partove_ghanoun',
      'version': 1,
      'study': study.toJson(),
      'saved': saved.toList(),
      'read': read.toList(),
      'history': history.map((e) => e.toJson()).toList(),
      'audio': audio,
      'large': large,
      'contrast': contrast,
    });
    if (utf8.encode(text).length > 5 * 1024 * 1024)
      throw const FormatException('حجم پشتیبان بیش از پنج مگابایت است.');
    return text;
  }

  factory BackupData.decode(String text) {
    if (utf8.encode(text).length > 5 * 1024 * 1024)
      throw const FormatException('حجم پشتیبان بیش از حد مجاز است.');
    final j = jsonDecode(text) as Map<String, dynamic>;
    if (j['app'] != 'partove_ghanoun' || j['version'] != 1)
      throw const FormatException('فایل پشتیبان این برنامه نیست.');
    final result = BackupData(
      study: StudyState.fromJson(j['study'] as Map<String, dynamic>),
      saved: List<int>.from(j['saved'] as List).toSet(),
      read: List<int>.from(j['read'] as List).toSet(),
      history: (j['history'] as List)
          .map((e) => ExamResult.fromJson(e as Map<String, dynamic>))
          .toList(),
      audio: j['audio'] as bool,
      large: j['large'] as bool,
      contrast: j['contrast'] as bool,
    );
    if (result.history.length > 30 ||
        result.saved.length > 10000 ||
        result.read.length > 10000)
      throw const FormatException('پشتیبان نامعتبر است.');
    return result;
  }
}
