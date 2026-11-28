import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:partove_ghanoun/providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('bookmarks, reading and accessibility preferences persist', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [preferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    final controller = container.read(preferencesControllerProvider.notifier);
    await controller.toggleSaved(10);
    await controller.markRead(10);
    await controller.update(audio: true, large: true, contrast: true);
    expect(container.read(preferencesControllerProvider).saved, contains(10));
    expect(prefs.getStringList('read'), ['10']);
    expect(prefs.getBool('audio'), isTrue);
    final restored = ProviderContainer(
      overrides: [preferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(restored.dispose);
    expect(restored.read(preferencesControllerProvider).saved, contains(10));
    expect(restored.read(preferencesControllerProvider).large, isTrue);
    await controller.toggleSaved(10);
    expect(container.read(preferencesControllerProvider).saved, isEmpty);
  });
}
