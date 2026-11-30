import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'content_repository.dart';
import 'exam_draft.dart';
import 'models.dart';
import 'storage.dart';
import 'study_models.dart';
import 'study_provider.dart' show applyBackup;

/// Source declarations are recorded, never treated as legal authentication.
Content decodeProvidedContent(String text) {
  if (utf8.encode(text).length > ContentRepository.maxBytes)
    throw const FormatException('حجم بانک بیش از دو مگابایت است.');
  return Content.decode(text, isImported: true, requireProvenance: true);
}

BackupData contentReplacementBackup(
  BackupData previous,
  Content incoming, {
  String? previousBankId,
}) {
  final changed = previousBankId != incoming.metadata!.id;
  final ids = incoming.laws.map((l) => l.id).toSet();
  final json = previous.study.toJson();
  json['lastLawId'] = changed || !ids.contains(previous.study.lastLawId)
      ? null
      : previous.study.lastLawId;
  json['reviews'] = changed
      ? []
      : previous.study.reviews.values
            .where((r) => ids.contains(r.lawId))
            .map((r) => r.toJson())
            .toList();
  json['notes'] = previous.study.notes.map((note) {
    final map = note.toJson();
    if (changed || !ids.contains(note.lawId)) map['lawId'] = null;
    return map;
  }).toList();
  return BackupData(
    study: StudyState.fromJson(json),
    saved: changed ? {} : previous.saved.intersection(ids),
    read: changed ? {} : previous.read.intersection(ids),
    history: previous.history,
    audio: previous.audio,
    large: previous.large,
    contrast: previous.contrast,
  );
}

Future<void> importProvidedContent(
  SharedPreferences prefs,
  String text,
  BackupData snapshot,
) async {
  final content = decodeProvidedContent(text);
  final active = prefs.getString(activeExamKey);
  if (active != null) {
    var recoverable = false;
    try {
      ExamDraft.decode(active);
      recoverable = true;
    } on Object {
      // A corrupt record is not a resumable exam. The import journal removes it
      // only after the incoming bank and personal snapshot have been validated.
    }
    if (recoverable)
      throw StateError('ابتدا آزمون ناتمام را به پایان برسانید.');
  }
  String? oldId;
  try {
    final old = prefs.getString(importedContentKey);
    if (old != null) oldId = decodeProvidedContent(old).metadata!.id;
  } on Object {
    /* A corrupt bank is replaced, not trusted. */
  }
  final backup = contentReplacementBackup(
    snapshot,
    content,
    previousBankId: oldId,
  );
  final journal = jsonEncode({
    'version': 1,
    'content': text,
    'personal': backup.encode(),
  });
  if (!await prefs.setString(pendingContentImportKey, journal))
    throw StateError('ثبت ورود محتوا انجام نشد.');
  await recoverPendingContentImport(prefs);
}

Future<void> recoverPendingContentImport(SharedPreferences prefs) async {
  final pending = prefs.getString(pendingContentImportKey);
  if (pending == null) return;
  final value = jsonDecode(pending) as Map<String, dynamic>;
  if (value['version'] != 1)
    throw const FormatException('نسخه ورود محتوا معتبر نیست.');
  final text = value['content'] as String;
  decodeProvidedContent(text);
  final backup = BackupData.decode(value['personal'] as String);
  await applyBackup(prefs, backup);
  if (!await prefs.setString(importedContentKey, text))
    throw StateError('ذخیره بانک محتوا کامل نشد.');
  if (!await prefs.remove(pendingContentImportKey))
    throw StateError('ثبت نهایی ورود محتوا کامل نشد.');
}
