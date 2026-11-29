import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:partove_ghanoun/models.dart';
import 'package:partove_ghanoun/search_catalog.dart';
import 'package:partove_ghanoun/study_models.dart';

void main() {
  final data = Content.decode(
    File('test/fixtures/content.json').readAsStringSync(),
  );
  StudyNote note(String id, String title, String body) =>
      StudyNote(id: id, title: title, body: body, updatedAt: DateTime(2026));
  test('local notes are searchable without a content bank', () {
    final index = SearchCatalog(
      const Content(questions: [], exams: [], laws: [], books: []),
      [note('one', 'تعهد ۱۲۳', 'كِتاب قرارداد')],
    );
    expect(index.find('123 كتاب').single.id, 'one');
    expect(index.find('تعهد ١٢٣').single.kind, SearchKind.note);
  });
  test('all terms must exist and empty queries invent no results', () {
    final index = SearchCatalog(data, []);
    expect(index.find(''), isEmpty);
    expect(index.find('   '), isEmpty);
    expect(index.find('واژه ناموجود کاملا'), isEmpty);
  });
  test('exact title precedes body-only matches, with stable tie breaking', () {
    final empty = const Content(questions: [], exams: [], laws: [], books: []);
    final notes = [
      note('b', 'عنوان دیگر', 'قرارداد'),
      note('a', 'قرارداد', 'متن'),
    ];
    final one = SearchCatalog(empty, notes);
    final two = SearchCatalog(empty, notes.reversed.toList());
    expect(one.find('قرارداد').first.id, 'a');
    expect(
      one.find('قرارداد').map((d) => d.key),
      two.find('قرارداد').map((d) => d.key),
    );
  });
  test(
    'law source citations are indexed and IDs from different types remain distinct',
    () {
      final law = const Law(
        id: 1,
        folder: 'پوشه تست',
        title: 'عنوان تست',
        text: 'متن تست',
        note: 'توضیح پنهان',
        citation: 'ارجاع مخصوص',
      );
      final index = SearchCatalog(
        Content(questions: [], exams: [], laws: [law], books: []),
        [note('1', 'عنوان تست', 'متن')],
      );
      expect(index.find('ارجاع مخصوص').single.citation, 'ارجاع مخصوص');
      expect(index.find('عنوان تست').map((d) => d.key).toSet(), hasLength(2));
      expect(
        index.find('توضیح پنهان').single.excerpt,
        isNot(contains('توضیح پنهان')),
      );
    },
  );
  test('excerpts are bounded and do not split surrogate pairs', () {
    final doc = SearchDocument(
      kind: SearchKind.note,
      id: 'n',
      title: 'عنوان',
      subtitle: '',
      body: List.filled(40, 'مطالعه 😀').join(' '),
    );
    expect(doc.excerpt.length, lessThanOrEqualTo(181));
    expect(doc.excerpt.endsWith('…'), isTrue);
    expect(doc.excerpt, isNot(contains('\uFFFD')));
  });
  test('a rebuilt catalog removes deleted notes', () {
    final empty = const Content(questions: [], exams: [], laws: [], books: []);
    expect(
      SearchCatalog(empty, [note('n', 'یادداشت', 'متن')]).find('یادداشت'),
      hasLength(1),
    );
    expect(SearchCatalog(empty, []).find('یادداشت'), isEmpty);
  });
}
