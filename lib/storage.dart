import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

final preferencesProvider = Provider<SharedPreferences>(
  (ref) => throw StateError('Preferences must be initialized before runApp.'),
);

const activeExamKey = 'active_exam_v1';

const importedContentKey = 'imported_content_v2';
const pendingContentImportKey = 'content_import_pending_v1';
