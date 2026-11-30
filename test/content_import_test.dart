import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:partove_ghanoun/content_import.dart';
import 'package:partove_ghanoun/content_repository.dart';
import 'package:partove_ghanoun/storage.dart';
import 'package:partove_ghanoun/exam_draft.dart';
import 'package:partove_ghanoun/models.dart';
import 'package:partove_ghanoun/study_models.dart';

// Deliberately artificial strings for validator tests. Never shipped as assets.
Map<String, dynamic> bank() => {
  'metadata': {
    'schemaVersion': 2,
    'kind': 'provided',
    'id': 'test-only',
    'title': 'بانک تست نرم افزار',
    'publisher': 'تست',
    'asOf': '2026-11-28',
    'sourceDescription': 'محتوای مصنوعی فقط برای تست',
    'rights': 'فقط تست',
  },
  'questions': [],
  'exams': [],
  'books': [],
  'laws': [
    {
      'id': 1,
      'folder': 'پوشه تست',
      'title': 'مورد تست',
      'text': 'متن تست نرم افزار و نه قانون',
      'note': '',
      'citation': 'ارجاع تست',
      'sourceUrl': 'https://example.test/source',
    },
  ],
};
BackupData snapshot() => BackupData(
  study: StudyState(
    notes: [
      StudyNote(
        id: 'note',
        title: 'یادداشت',
        body: 'متن شخصی',
        updatedAt: DateTime(2026),
        lawId: 1,
      ),
    ],
    reviews: {1: ReviewProgress(lawId: 1, due: DateTime(2026))},
    lastLawId: 1,
  ),
  saved: {1},
  read: {1},
  history: [],
);
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });
  test('legacy demo is never accepted as production content', () {
    expect(
      () => decodeProvidedContent(
        File('test/fixtures/content.json').readAsStringSync(),
      ),
      throwsFormatException,
    );
  });
  test('laws-only and questions-only banks are usable', () {
    expect(decodeProvidedContent(jsonEncode(bank())).laws, hasLength(1));
    final value = bank();
    value['laws'] = [];
    value['questions'] = [
      {
        'id': 1,
        'subject': 'درس',
        'text': 'سوال تست',
        'options': ['الف', 'ب', 'ج', 'د'],
        'answer': 0,
        'explanation': '',
        'citation': 'فقط تست',
      },
    ];
    expect(decodeProvidedContent(jsonEncode(value)).questions, hasLength(1));
  });
  test(
    'date normalization, missing citations and insecure sources rejected',
    () {
      final value = bank();
      (value['metadata'] as Map)['asOf'] = '2026-02-30';
      expect(
        () => decodeProvidedContent(jsonEncode(value)),
        throwsFormatException,
      );
      final missing = bank();
      (missing['laws'] as List).first['citation'] = '';
      expect(
        () => decodeProvidedContent(jsonEncode(missing)),
        throwsFormatException,
      );
      final insecure = bank();
      (insecure['laws'] as List).first['sourceUrl'] = 'http://example.test';
      expect(
        () => decodeProvidedContent(jsonEncode(insecure)),
        throwsFormatException,
      );
    },
  );
  test('file byte limit is enforced before decoding', () {
    expect(
      () => decodeProvidedContent(
        List.filled(ContentRepository.maxBytes, 'م').join(),
      ),
      throwsFormatException,
    );
  });
  test('bank replacement preserves personal text but detaches references', () {
    final replacement = contentReplacementBackup(
      snapshot(),
      decodeProvidedContent(jsonEncode(bank())),
      previousBankId: 'different',
    );
    expect(replacement.saved, isEmpty);
    expect(replacement.read, isEmpty);
    expect(replacement.study.reviews, isEmpty);
    expect(replacement.study.lastLawId, isNull);
    expect(replacement.study.notes.single.body, 'متن شخصی');
    expect(replacement.study.notes.single.lawId, isNull);
  });
  test('same bank retains references to existing laws', () {
    final replacement = contentReplacementBackup(
      snapshot(),
      decodeProvidedContent(jsonEncode(bank())),
      previousBankId: 'test-only',
    );
    expect(replacement.saved, {1});
    expect(replacement.study.notes.single.lawId, 1);
    expect(replacement.study.lastLawId, 1);
  });
  test('import persists validated content and clears journal', () async {
    await importProvidedContent(prefs, jsonEncode(bank()), snapshot());
    expect(prefs.containsKey(importedContentKey), isTrue);
    expect(prefs.containsKey(pendingContentImportKey), isFalse);
    expect(prefs.getStringList('saved'), isEmpty);
    final repo = ContentRepository(preferences: prefs, endpoint: '');
    addTearDown(repo.close);
    expect((await repo.load()).isImported, isTrue);
  });
  test(
    'corrupt exam record cannot permanently block a validated bank import',
    () async {
      await prefs.setString(activeExamKey, '{broken');
      await importProvidedContent(prefs, jsonEncode(bank()), snapshot());
      expect(prefs.containsKey(activeExamKey), isFalse);
      expect(prefs.getString(importedContentKey), jsonEncode(bank()));
    },
  );
  test('invalid incoming bank leaves corrupt exam record untouched', () async {
    await prefs.setString(activeExamKey, '{broken');
    await expectLater(
      importProvidedContent(prefs, '{}', snapshot()),
      throwsA(anything),
    );
    expect(prefs.getString(activeExamKey), '{broken');
  });
  test('pending import is replayable after process interruption', () async {
    final content = jsonEncode(bank());
    final personal = contentReplacementBackup(
      snapshot(),
      decodeProvidedContent(content),
    );
    await prefs.setString(
      pendingContentImportKey,
      jsonEncode({
        'version': 1,
        'content': content,
        'personal': personal.encode(),
      }),
    );
    await recoverPendingContentImport(prefs);
    await recoverPendingContentImport(prefs);
    expect(prefs.getString(importedContentKey), content);
    expect(prefs.containsKey(pendingContentImportKey), isFalse);
  });
  test(
    'active exam prevents bank replacement without losing its state',
    () async {
      final fixture = Content.decode(
        File('test/fixtures/content.json').readAsStringSync(),
      );
      final now = DateTime.utc(2026, 11, 28);
      final active = ExamDraft(
        sessionId: 'a' * 32,
        exam: fixture.exams.first,
        questions: fixture.forExam(fixture.exams.first),
        startedAt: now,
        deadline: now.add(Duration(minutes: fixture.exams.first.minutes)),
      ).encode();
      await prefs.setString(activeExamKey, active);
      await expectLater(
        importProvidedContent(prefs, jsonEncode(bank()), snapshot()),
        throwsStateError,
      );
      expect(prefs.getString(activeExamKey), active);
      expect(prefs.containsKey(importedContentKey), isFalse);
    },
  );
  test('invalid import does not touch personal data', () async {
    await prefs.setStringList('saved', ['1']);
    await expectLater(
      importProvidedContent(prefs, '{}', snapshot()),
      throwsA(isA<Object>()),
    );
    expect(prefs.getStringList('saved'), ['1']);
    expect(prefs.containsKey(pendingContentImportKey), isFalse);
  });
}
