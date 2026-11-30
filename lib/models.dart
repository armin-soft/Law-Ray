import 'dart:convert';
import 'score.dart';
export 'score.dart';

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
    this.citation = '',
    this.sourceUrl = '',
    this.lawIds = const [],
  });
  final List<int> lawIds;
  final int id;
  final String subject, text, explanation, citation, sourceUrl;
  final List<String> options;
  final int answer;
  Map<String, dynamic> toJson() => {
    'id': id,
    'subject': subject,
    'text': text,
    'options': options,
    'answer': answer,
    'explanation': explanation,
    'citation': citation,
    'sourceUrl': sourceUrl,
    'lawIds': lawIds,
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
      lawIds: List<int>.from(json['lawIds'] as List? ?? const []),
      id: json['id'] as int,
      subject: persianText(json['subject'] as String),
      text: persianText(json['text'] as String),
      options: options,
      answer: answer,
      explanation: persianText(json['explanation'] as String),
      citation: persianText(json['citation'] as String? ?? ''),
      sourceUrl: json['sourceUrl'] as String? ?? '',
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

enum LegalDocumentKind {
  statute('قوانین و مقررات'),
  judgment('آراء وحدت رویه'),
  advisory('نظریات مشورتی');

  const LegalDocumentKind(this.label);
  final String label;
  static LegalDocumentKind parse(Object? value) {
    if (value == null) return statute;
    return values.firstWhere(
      (kind) => kind.name == value,
      orElse: () => throw const FormatException('نوع مدرک حقوقی معتبر نیست.'),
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
    this.citation = '',
    this.sourceUrl = '',
    this.noteCitation = '',
    this.noteSourceUrl = '',
    this.kind = LegalDocumentKind.statute,
    this.year,
    this.number = '',
    this.relatedLawIds = const [],
  });
  final int id;
  final String folder,
      title,
      text,
      note,
      citation,
      sourceUrl,
      noteCitation,
      noteSourceUrl;
  final LegalDocumentKind kind;
  final int? year;
  final String number;
  final List<int> relatedLawIds;
  factory Law.fromJson(Map<String, dynamic> json) => Law(
    noteCitation: persianText(json['noteCitation'] as String? ?? ''),
    noteSourceUrl: json['noteSourceUrl'] as String? ?? '',
    kind: LegalDocumentKind.parse(json['kind']),
    year: json['year'] as int?,
    number: persianText(json['number'] as String? ?? ''),
    relatedLawIds: List<int>.from(json['relatedLawIds'] as List? ?? const []),
    id: json['id'] as int,
    folder: persianText(json['folder'] as String),
    title: persianText(json['title'] as String),
    text: persianText(json['text'] as String),
    note: persianText(json['note'] as String),
    citation: persianText(json['citation'] as String? ?? ''),
    sourceUrl: json['sourceUrl'] as String? ?? '',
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

class ContentMetadata {
  const ContentMetadata({
    required this.id,
    required this.title,
    required this.publisher,
    required this.asOf,
    required this.sourceDescription,
    required this.rights,
  });
  final String id, title, publisher, asOf, sourceDescription, rights;
  factory ContentMetadata.fromJson(Map<String, dynamic> json) {
    if (json['schemaVersion'] != 2 || json['kind'] != 'provided')
      throw const FormatException(
        'بانک محتوا باید نسخه دوم و از نوع محتوای وارد شده باشد.',
      );
    final metadata = ContentMetadata(
      id: json['id'] as String,
      title: persianText(json['title'] as String),
      publisher: persianText(json['publisher'] as String),
      asOf: json['asOf'] as String,
      sourceDescription: persianText(json['sourceDescription'] as String),
      rights: persianText(json['rights'] as String),
    );
    final date = DateTime.tryParse(metadata.asOf);
    if (!RegExp(r'^[a-zA-Z0-9._-]{1,80}$').hasMatch(metadata.id) ||
        date == null ||
        date.year < 1900 ||
        date.year > 2200 ||
        metadata.asOf !=
            '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}')
      throw const FormatException('شناسه یا تاریخ بانک معتبر نیست.');
    for (final field in [
      metadata.title,
      metadata.publisher,
      metadata.sourceDescription,
      metadata.rights,
    ]) {
      if (field.trim().isEmpty || field.length > 2000)
        throw const FormatException('مشخصات منبع و مجوز محتوا باید کامل باشد.');
    }
    return metadata;
  }
}

class Content {
  const Content({
    required this.questions,
    required this.exams,
    required this.laws,
    required this.books,
    this.isRemote = false,
    this.isCached = false,
    this.metadata,
    this.isImported = false,
  });
  final List<Question> questions;
  final List<Exam> exams;
  final List<Law> laws;
  final List<LawBook> books;
  final bool isRemote, isCached, isImported;
  final ContentMetadata? metadata;
  factory Content.decode(
    String source, {
    bool isRemote = false,
    bool isCached = false,
    bool isImported = false,
    bool requireProvenance = false,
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
      isImported: isImported,
      metadata: j['metadata'] == null
          ? null
          : ContentMetadata.fromJson(j['metadata'] as Map<String, dynamic>),
    );
    if (content.questions.isEmpty && content.laws.isEmpty) {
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
    final lawIds = content.laws.map((law) => law.id).toSet();
    for (final ids in [
      ...content.questions.map((q) => q.lawIds),
      ...content.laws.map((law) => law.relatedLawIds),
    ]) {
      if (ids.length > 100 ||
          ids.toSet().length != ids.length ||
          ids.any((id) => !lawIds.contains(id))) {
        throw const FormatException('پیوند مدرک یا سوال به ماده معتبر نیست.');
      }
    }
    for (final law in content.laws) {
      if ((law.year != null && (law.year! < 1200 || law.year! > 1600)) ||
          law.number.length > 80 ||
          law.relatedLawIds.contains(law.id)) {
        throw const FormatException('سال، شماره یا پیوند مدرک معتبر نیست.');
      }
    }
    for (final exam in content.exams) {
      if (content.forExam(exam).isEmpty)
        throw const FormatException('آزمون بدون سوال.');
    }
    for (final book in content.books) {
      if (!content.laws.any((law) => law.folder == book.folder))
        throw const FormatException('مجموعه بدون ماده قابل مطالعه است.');
    }
    if (requireProvenance) content.ensureUsable();
    return content;
  }
  void ensureUsable() {
    if (metadata == null)
      throw const FormatException(
        'بانک قابل استفاده باید مشخصات منبع، تاریخ و مجوز داشته باشد.',
      );
    if (questions.length > 10000 ||
        laws.length > 20000 ||
        exams.length > 1000 ||
        books.length > 1000)
      throw const FormatException('بانک محتوا بیش از حد بزرگ است.');
    for (final citation in [
      ...questions.map((q) => q.citation),
      ...laws.map((l) => l.citation),
    ]) {
      if (citation.trim().isEmpty || citation.length > 2000)
        throw const FormatException(
          'هر سوال و ماده باید ارجاع منبع داشته باشد.',
        );
    }
    for (final url in [
      ...questions.map((q) => q.sourceUrl),
      ...laws.map((l) => l.sourceUrl),
      ...laws.map((l) => l.noteSourceUrl),
    ]) {
      if (url.isEmpty) continue;
      final uri = Uri.tryParse(url);
      if (uri == null ||
          uri.scheme != 'https' ||
          uri.host.isEmpty ||
          uri.userInfo.isNotEmpty)
        throw const FormatException('نشانی منبع باید HTTPS باشد.');
    }
    for (final question in questions) {
      if (question.text.trim().isEmpty ||
          question.text.length > 20000 ||
          question.subject.trim().isEmpty ||
          question.options.any((o) => o.trim().isEmpty || o.length > 10000) ||
          question.options.toSet().length != 4 ||
          question.explanation.length > 20000)
        throw const FormatException('متن یا گزینه های سوال معتبر نیست.');
    }
    for (final exam in exams) {
      if (forExam(exam).length > 500 ||
          exam.id.trim().isEmpty ||
          exam.title.trim().isEmpty ||
          exam.title.length > 160)
        throw const FormatException(
          'آزمون باید عنوان معتبر و حداکثر پانصد سوال داشته باشد.',
        );
    }
    for (final book in books) {
      if (!RegExp(r'^[a-zA-Z0-9._-]{1,80}$').hasMatch(book.id) ||
          book.title.trim().isEmpty ||
          book.author.trim().isEmpty)
        throw const FormatException('مشخصات مجموعه متنی کامل نیست.');
    }
    for (final law in laws) {
      if (law.title.trim().isEmpty ||
          law.folder.trim().isEmpty ||
          law.text.trim().isEmpty ||
          law.text.length > 100000 ||
          law.note.length > 100000 ||
          law.noteCitation.length > 2000)
        throw const FormatException('ماده یا پوشه قانون معتبر نیست.');
    }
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
  Score get score {
    if (total != questions.length || total < 0)
      throw const FormatException('تعداد سوالات کارنامه معتبر نیست.');
    final indexed = {for (final q in questions) q.id: q};
    if (indexed.length != total ||
        answers.map((a) => a.questionId).toSet().length != answers.length ||
        answers.length > total)
      throw const FormatException('سوال یا پاسخ تکراری است.');
    var correct = 0;
    for (final answer in answers) {
      final question = indexed[answer.questionId];
      if (question == null || answer.selected < 0 || answer.selected > 3)
        throw const FormatException('پاسخ متعلق به این کارنامه نیست.');
      if (answer.selected == question.answer) correct++;
    }
    return Score(
      correct: correct,
      wrong: answers.length - correct,
      unanswered: total - answers.length,
    );
  }

  int get correct => score.correct;
  int get percent => score.roundedPercent;
  String get percentText => score.percentText;
  Map<String, dynamic> toJson() => {
    'sessionId': sessionId,
    'examId': examId,
    'title': title,
    'total': total,
    'answers': answers.map((a) => a.toJson()).toList(),
    'date': date.toIso8601String(),
    'questions': questions.map((q) => q.toJson()).toList(),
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
