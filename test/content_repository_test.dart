import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:partove_ghanoun/content_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final source = File('test/fixtures/content.json').readAsStringSync();
  const endpoint = 'https://content.example.test/laws.json';
  late SharedPreferences prefs;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });
  ContentRepository repository(
    http.Client client, {
    String url = endpoint,
    Duration timeout = const Duration(seconds: 1),
  }) {
    final repo = ContentRepository(
      preferences: prefs,
      client: client,
      endpoint: url,
      loadBundled: () async => source,
      timeout: timeout,
    );
    addTearDown(repo.close);
    return repo;
  }

  test('valid remote content is cached and marked online', () async {
    final data = await repository(
      MockClient(
        (_) async => http.Response(
          source,
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      ),
    ).load();
    expect(data.isRemote, isTrue);
    expect(data.isCached, isFalse);
    expect(prefs.containsKey(contentCacheKey), isTrue);
  });
  test('offline uses only validated cache for the same endpoint', () async {
    await prefs.setString(
      contentCacheKey,
      jsonEncode({'endpoint': endpoint, 'body': source}),
    );
    final data = await repository(
      MockClient((_) async => throw const SocketException('offline')),
    ).load();
    expect(data.isCached, isTrue);
    expect(data.isRemote, isFalse);
    final foreign = await repository(
      MockClient((_) async => throw const SocketException('offline')),
      url: 'https://other.example.test/content.json',
    ).load();
    expect(foreign.isCached, isFalse);
  });
  test(
    'invalid remote content and corrupted cache fall back to bundled sample',
    () async {
      await prefs.setString(contentCacheKey, 'broken');
      final data = await repository(
        MockClient((_) async => http.Response('{}', 200)),
      ).load();
      expect(data.isRemote, isFalse);
      expect(data.isCached, isFalse);
      expect(data.laws.length, 12);
    },
  );
  test('non HTTPS configuration fails before any network request', () async {
    var called = false;
    final repo = repository(
      MockClient((_) async {
        called = true;
        return http.Response.bytes(
          utf8.encode(source),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
      url: 'http://unsafe.example.test',
    );
    await expectLater(repo.load(), throwsFormatException);
    expect(called, isFalse);
  });
  test('HTTPS redirect cannot downgrade transport to HTTP', () async {
    var requests = 0;
    final data = await repository(
      MockClient((_) async {
        requests++;
        return http.Response(
          '',
          302,
          headers: {'location': 'http://unsafe.example.test'},
        );
      }),
    ).load();
    expect(requests, 1);
    expect(data.isRemote, isFalse);
  });
  test('oversized server payload is never cached', () async {
    final data = await repository(
      MockClient(
        (_) async => http.Response('x' * (ContentRepository.maxBytes + 1), 200),
      ),
    ).load();
    expect(data.isRemote, isFalse);
    expect(prefs.containsKey(contentCacheKey), isFalse);
  });
  test(
    'a bounded timeout returns bundled content instead of hanging',
    () async {
      final data = await repository(
        MockClient((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          return http.Response.bytes(
            utf8.encode(source),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
        timeout: const Duration(milliseconds: 1),
      ).load();
      expect(data.isRemote, isFalse);
    },
  );
}
