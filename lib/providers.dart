import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'models.dart';
import 'content_repository.dart';
export 'content_repository.dart' show contentCacheKey;
import 'storage.dart';
import 'study_provider.dart';
export 'storage.dart' show preferencesProvider;

class PreferencesState {
  const PreferencesState({
    this.audio = false,
    this.large = false,
    this.contrast = false,
    this.saved = const {},
    this.read = const {},
    this.history = const [],
  });
  final bool audio, large, contrast;
  final Set<int> saved, read;
  final List<ExamResult> history;
}

class PreferencesController extends Notifier<PreferencesState> {
  Future<void> _pending = Future.value();
  Future<void> flush() => _pending;
  SharedPreferences get _prefs => ref.read(preferencesProvider);
  @override
  PreferencesState build() {
    List<ExamResult> history = [];
    try {
      final records = jsonDecode(_prefs.getString('history') ?? '[]') as List;
      for (final record in records) {
        try {
          history.add(ExamResult.fromJson(record as Map<String, dynamic>));
        } on Object {
          // One damaged result must not hide the other validated answer keys.
        }
        if (history.length == 30) break;
      }
    } on Object {
      /* Keep the app usable if an older local record is corrupt. */
    }
    // Optional settings may have a stale type after migration or corruption.
    // Read each independently so one bad value cannot prevent app startup.
    bool flag(String key) => _prefs.get(key) == true;
    Set<int> ids(String key) {
      final value = _prefs.get(key);
      if (value is! List) return {};
      return value
          .whereType<String>()
          .map(int.tryParse)
          .whereType<int>()
          .toSet();
    }

    return PreferencesState(
      audio: flag('audio'),
      large: flag('large'),
      contrast: flag('contrast'),
      saved: ids('saved'),
      read: ids('read'),
      history: history,
    );
  }

  Future<void> update({
    bool? audio,
    bool? large,
    bool? contrast,
    Set<int>? saved,
    Set<int>? read,
    List<ExamResult>? history,
  }) async {
    state = PreferencesState(
      audio: audio ?? state.audio,
      large: large ?? state.large,
      contrast: contrast ?? state.contrast,
      saved: saved ?? state.saved,
      read: read ?? state.read,
      history: history ?? state.history,
    );
    final snapshot = state;
    final prefs = _prefs;
    final operation = _pending.then((_) async {
      final results = await Future.wait([
        prefs.setBool('audio', snapshot.audio),
        prefs.setBool('large', snapshot.large),
        prefs.setBool('contrast', snapshot.contrast),
        prefs.setStringList(
          'saved',
          snapshot.saved.map((e) => e.toString()).toList(),
        ),
        prefs.setStringList(
          'read',
          snapshot.read.map((e) => e.toString()).toList(),
        ),
        prefs.setString(
          'history',
          jsonEncode(snapshot.history.map((e) => e.toJson()).toList()),
        ),
      ]);
      if (results.contains(false)) throw StateError('ذخیره اطلاعات انجام نشد.');
    });
    _pending = operation.then((_) {}, onError: (Object _, StackTrace __) {});
    await operation;
  }

  Future<void> toggleSaved(int id) {
    final saved = {...state.saved};
    if (!saved.remove(id)) saved.add(id);
    return update(saved: saved);
  }

  Future<void> markRead(int id) => update(read: {...state.read, id});
  Future<void> addResult(ExamResult result) {
    if (result.sessionId != null &&
        state.history.any((r) => r.sessionId == result.sessionId)) {
      return update(
        history: state.history,
      ); // Retry persistence too, not only in-memory deduplication.
    }
    return update(history: [result, ...state.history].take(30).toList());
  }
}

final preferencesControllerProvider =
    NotifierProvider<PreferencesController, PreferencesState>(
      PreferencesController.new,
    );

final contentProvider = FutureProvider<Content>((ref) {
  const endpoint = String.fromEnvironment('CONTENT_URL');
  final repository = ContentRepository(
    preferences: ref.read(preferencesProvider),
    endpoint: endpoint,
  );
  ref.onDispose(repository.close);
  return repository.load();
});

class SpeechService {
  SpeechService({this.rate = .45});
  final double rate;
  final FlutterTts _tts = FlutterTts();
  int _generation = 0;
  Future<bool> speak(String text) async {
    final generation = ++_generation;
    try {
      await _tts.stop();
      if (generation != _generation) return true;
      var language = 'fa-IR';
      var available = await _tts.isLanguageAvailable(language);
      if (available != true && available != 1) {
        language = 'fa';
        available = await _tts.isLanguageAvailable(language);
      }
      if (available != true && available != 1) return false;
      await _tts.setLanguage(language);
      await _tts.setSpeechRate(rate);
      await _tts.awaitSpeakCompletion(true);
      for (final chunk in speechChunks(text)) {
        if (generation != _generation) return true;
        final result = await _tts.speak(chunk);
        if (generation != _generation) return true;
        if (result != 1) return false;
      }
      return true;
    } on Object {
      return generation != _generation;
    }
  }

  Future<void> stop() async {
    _generation++;
    try {
      await _tts.stop();
    } on Object {
      /* A missing engine must never break navigation. */
    }
  }
}

final speechProvider = Provider<SpeechService>((ref) {
  final service = SpeechService(
    rate: ref.watch(studyProvider.select((s) => s.speechRate)),
  );
  ref.onDispose(service.stop);
  return service;
});
