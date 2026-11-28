import 'dart:convert';

String fa(Object value) =>
    value.toString().replaceAllMapped(RegExp(r'[0-9٠-٩]'), (match) {
      final code = match[0]!.codeUnitAt(0);
      return '۰۱۲۳۴۵۶۷۸۹'[code >= 0x0660 ? code - 0x0660 : code - 0x30];
    });

String persianText(String value) => fa(value).replaceAll('\u200c', ' ');

/// Keep Android TTS requests below the engine input limit, at word boundaries.
List<String> speechChunks(String text, {int maxLength = 1800}) {
  if (maxLength < 16) throw ArgumentError.value(maxLength, 'maxLength');
  final chunks = <String>[];
  var rest = text.trim();
  while (rest.isNotEmpty) {
    if (rest.length <= maxLength) {
      chunks.add(rest);
      break;
    }
    var end = rest.lastIndexOf(RegExp(r'[.!؟؛\n ]'), maxLength - 1);
    if (end < maxLength ~/ 2)
      end = maxLength;
    else
      end++;
    final previous = rest.codeUnitAt(end - 1);
    if (previous >= 0xD800 && previous <= 0xDBFF) end--;
    final chunk = rest.substring(0, end).trim();
    if (chunk.isNotEmpty) chunks.add(chunk);
    rest = rest.substring(end).trimLeft();
  }
  return chunks;
}

class Question {
  const Question({
    required this.id,
    required this.subject,
    required this.text,
    required this.options,
    required this.answer,
    required this.explanation,
  });
  final int id;
  final String subject, text, explanation;
  final List<String> options;
  final int answer;
  Map<String, dynamic> toJson() => {
    'id': id,
    'subject': subject,
    'text': text,
    'options': options,
    'answer': answer,
    'explanation': explanation,
  };
  factory Question.fromJson(Map<String, dynamic> json) {
    final options = List<String>.from(
      json['options'] as List,
    ).map(persianText).toList();
    final answer = json['answer'] as int;
    if (options.length != 4 || answer < 0 || answer > 3) {
      throw const FormatException(
        'هر سوال باید چهار گزینه و یک پاسخ معتبر داشته باشد.',
      );
    }
    return Question(
      id: json['id'] as int,
      subject: persianText(json['subject'] as String),
      text: persianText(json['text'] as String),
      options: options,
      answer: answer,
      explanation: persianText(json['explanation'] as String),
    );
  }
}

class Exam {
  const Exam({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.subject,
    required this.level,
    required this.minutes,
    required this.color,
    required this.icon,
  });
  final String id, title, subtitle, subject, level, color, icon;
  final int minutes;
  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'subtitle': subtitle,
    'subject': subject,
    'level': level,
    'minutes': minutes,
    'color': color,
    'icon': icon,
  };
  factory Exam.fromJson(Map<String, dynamic> json) {
    final minutes = json['minutes'] as int;
    if (minutes < 1 || minutes > 180)
      throw const FormatException('زمان آزمون نامعتبر است.');
    return Exam(
      id: json['id'] as String,
      title: persianText(json['title'] as String),
      subtitle: persianText(json['subtitle'] as String),
      subject: persianText(json['subject'] as String),
      level: persianText(json['level'] as String),
      minutes: minutes,
      color: json['color'] as String,
      icon: json['icon'] as String,
    );
  }
}

class Law {
  const Law({
    required this.id,
    required this.folder,
    required this.title,
    required this.text,
    required this.note,
  });
  final int id;
  final String folder, title, text, note;
  factory Law.fromJson(Map<String, dynamic> json) => Law(
    id: json['id'] as int,
    folder: persianText(json['folder'] as String),
    title: persianText(json['title'] as String),
    text: persianText(json['text'] as String),
    note: persianText(json['note'] as String),
  );
}

class LawBook {
  const LawBook({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.author,
    required this.folder,
    required this.color,
  });
  final String id, title, subtitle, author, folder, color;
  factory LawBook.fromJson(Map<String, dynamic> json) => LawBook(
    id: json['id'] as String,
    title: persianText(json['title'] as String),
    subtitle: persianText(json['subtitle'] as String),
    author: persianText(json['author'] as String),
    folder: persianText(json['folder'] as String),
    color: json['color'] as String,
  );
}

class Content {
  const Content({
    required this.questions,
    required this.exams,
    required this.laws,
    required this.books,
    this.isRemote = false,
    this.isCached = false,
  });
  final List<Question> questions;
  final List<Exam> exams;
  final List<Law> laws;
  final List<LawBook> books;
  final bool isRemote, isCached;
  factory Content.decode(
    String source, {
    bool isRemote = false,
    bool isCached = false,
  }) {
    final j = jsonDecode(source) as Map<String, dynamic>;
    final content = Content(
      questions: (j['questions'] as List)
          .map((e) => Question.fromJson(e as Map<String, dynamic>))
          .toList(),
      exams: (j['exams'] as List)
          .map((e) => Exam.fromJson(e as Map<String, dynamic>))
          .toList(),
      laws: (j['laws'] as List)
          .map((e) => Law.fromJson(e as Map<String, dynamic>))
          .toList(),
      books: (j['books'] as List)
          .map((e) => LawBook.fromJson(e as Map<String, dynamic>))
          .toList(),
      isRemote: isRemote,
      isCached: isCached,
    );
    if (content.questions.isEmpty ||
        content.exams.isEmpty ||
        content.laws.isEmpty ||
        content.books.isEmpty) {
      throw const FormatException('محتوا نباید خالی باشد.');
    }
    for (final ids in [
      content.questions.map((q) => q.id),
      content.laws.map((l) => l.id),
      content.exams.map((e) => e.id),
      content.books.map((b) => b.id),
    ]) {
      if (ids.toSet().length != ids.length)
        throw const FormatException('شناسه تکراری در محتوا.');
    }
    for (final exam in content.exams) {
      if (content.forExam(exam).isEmpty)
        throw const FormatException('آزمون بدون سوال.');
    }
    return content;
  }
  List<Question> forExam(Exam exam) => exam.subject == 'همه'
      ? questions
      : exam.subject == 'مرور'
      ? questions.take(5).toList()
      : questions.where((q) => q.subject == exam.subject).toList();
}

class Answer {
  const Answer({
    required this.questionId,
    required this.selected,
    required this.correct,
  });
  final int questionId, selected;
  final bool correct;
  Map<String, dynamic> toJson() => {
    'questionId': questionId,
    'selected': selected,
    'correct': correct,
  };
  factory Answer.fromJson(Map<String, dynamic> j) => Answer(
    questionId: j['questionId'] as int,
    selected: j['selected'] as int,
    correct: j['correct'] as bool,
  );
}

class ExamResult {
  const ExamResult({
    required this.examId,
    required this.title,
    required this.total,
    required this.answers,
    required this.date,
    required this.questions,
    this.sessionId,
  });
  final String? sessionId;
  final String examId, title;
  final int total;
  final List<Answer> answers;
  // Snapshot the questions so a remote content update cannot alter old answer keys.
  final List<Question> questions;
  final DateTime date;
  int get correct => answers.where((a) => a.correct).length;
  int get percent => total == 0 ? 0 : (correct / total * 100).round();
  Map<String, dynamic> toJson() => {
    'sessionId': sessionId,
    'examId': examId,
    'title': title,
    'total': total,
    'answers': answers.map((a) => a.toJson()).toList(),
    'date': date.toIso8601String(),
    'questions': questions
        .map(
          (q) => {
            'id': q.id,
            'subject': q.subject,
            'text': q.text,
            'options': q.options,
            'answer': q.answer,
            'explanation': q.explanation,
          },
        )
        .toList(),
  };
  factory ExamResult.fromJson(Map<String, dynamic> j) {
    final result = ExamResult(
      sessionId: j['sessionId'] as String?,
      examId: j['examId'] as String,
      title: persianText(j['title'] as String),
      total: j['total'] as int,
      answers: (j['answers'] as List)
          .map((a) => Answer.fromJson(a as Map<String, dynamic>))
          .toList(),
      date: DateTime.parse(j['date'] as String),
      questions: (j['questions'] as List)
          .map((q) => Question.fromJson(q as Map<String, dynamic>))
          .toList(),
    );
    if (result.sessionId != null &&
            !RegExp(r'^[a-f0-9]{32}$').hasMatch(result.sessionId!) ||
        result.total < 1 ||
        result.total > 500 ||
        result.total != result.questions.length ||
        result.title.length > 160 ||
        result.answers.length > result.total ||
        result.questions.map((q) => q.id).toSet().length != result.total ||
        result.answers.map((a) => a.questionId).toSet().length !=
            result.answers.length) {
      throw const FormatException('کارنامه نامعتبر است.');
    }
    for (final answer in result.answers) {
      final q = result.questions
          .where((q) => q.id == answer.questionId)
          .firstOrNull;
      if (q == null ||
          answer.selected < 0 ||
          answer.selected > 3 ||
          answer.correct != (answer.selected == q.answer)) {
        throw const FormatException('کلید پاسخ نامعتبر است.');
      }
    }
    return result;
  }
}
