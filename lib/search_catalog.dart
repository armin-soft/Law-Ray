import 'models.dart';
import 'study_models.dart';

enum SearchKind { law, exam, collection, note }

/// A local, deterministic index. No network, generated answers or AI ranking.
class SearchDocument {
  SearchDocument({
    required this.kind,
    required this.id,
    required this.title,
    required this.subtitle,
    required this.body,
    this.citation = '',
    String searchExtra = '',
  }) : normalizedTitle = normalizePersian(title),
       normalizedText = normalizePersian(
         '$title $subtitle $body $citation $searchExtra',
       );
  final SearchKind kind;
  final String id,
      title,
      subtitle,
      body,
      citation,
      normalizedTitle,
      normalizedText;
  String get key => '${kind.name}:$id';
  String get excerpt {
    final text = body.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (text.length <= 180) return text;
    var end = text.lastIndexOf(' ', 180);
    if (end < 90) end = 180;
    final previous = text.codeUnitAt(end - 1);
    if (previous >= 0xD800 && previous <= 0xDBFF) end--;
    return '${text.substring(0, end)}…';
  }
}

class SearchCatalog {
  SearchCatalog(Content data, List<StudyNote> notes)
    : documents = List.unmodifiable([
        for (final law in data.laws)
          SearchDocument(
            kind: SearchKind.law,
            id: '${law.id}',
            title: law.title,
            subtitle: law.folder,
            body: law.text,
            searchExtra:
                '${law.note} ${law.noteCitation} ${law.kind.label} ${law.number} ${law.year == null ? '' : fa(law.year!)}',
            citation: law.citation,
          ),
        for (final exam in data.exams)
          SearchDocument(
            kind: SearchKind.exam,
            id: exam.id,
            title: exam.title,
            subtitle: exam.subject,
            body: exam.subtitle,
          ),
        for (final book in data.books)
          SearchDocument(
            kind: SearchKind.collection,
            id: book.id,
            title: book.title,
            subtitle: book.author,
            body: book.subtitle,
          ),
        for (final note in notes)
          SearchDocument(
            kind: SearchKind.note,
            id: note.id,
            title: note.title,
            subtitle: 'یادداشت شخصی',
            body: note.body,
          ),
      ]);
  final List<SearchDocument> documents;
  List<SearchDocument> find(String query) {
    final normalized = normalizePersian(query);
    if (normalized.isEmpty) return const [];
    final terms = normalized.split(' ');
    final scored = <({SearchDocument document, int score})>[];
    for (final doc in documents) {
      if (!terms.every(doc.normalizedText.contains)) continue;
      final score =
          (doc.normalizedTitle == normalized ? 100 : 0) +
          (doc.normalizedTitle.startsWith(normalized) ? 40 : 0) +
          terms.where(doc.normalizedTitle.contains).length * 10;
      scored.add((document: doc, score: score));
    }
    scored.sort((a, b) {
      final score = b.score.compareTo(a.score);
      if (score != 0) return score;
      final title = a.document.normalizedTitle.compareTo(
        b.document.normalizedTitle,
      );
      return title != 0 ? title : a.document.key.compareTo(b.document.key);
    });
    return scored.map((item) => item.document).toList(growable: false);
  }
}
