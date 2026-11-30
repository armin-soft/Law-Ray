import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:partove_ghanoun/content_repository.dart';
import 'package:partove_ghanoun/storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fixture =
      jsonDecode(File('test/fixtures/content.json').readAsStringSync())
          as Map<String, dynamic>;
  // Synthetic validator inputs stay exclusively in tests; never app assets.
  fixture['metadata'] = {
    'schemaVersion': 2,
    'kind': 'provided',
    'id': 'test-only',
    'title': 'فقط تست',
    'publisher': 'تست',
    'asOf': '2026-11-28',
    'sourceDescription': 'فقط تست ساختاری',
    'rights': 'فقط تست',
  };
  for (final item in [
    ...fixture['questions'] as List,
    ...fixture['laws'] as List,
  ]) {
    item['citation'] = 'ارجاع تست';
  }
  final source = jsonEncode(fixture);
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
      timeout: timeout,
    );
    addTearDown(repo.close);
    return repo;
  }

  test('valid remote content is cached with provenance', () async {
    final data = await repository(
      MockClient((_) async => http.Response.bytes(utf8.encode(source), 200)),
    ).load();
    expect(data.isRemote, isTrue);
    expect(data.metadata!.id, 'test-only');
    expect(prefs.containsKey(contentCacheKey), isTrue);
  });
  test('offline uses only validated cache for the exact endpoint', () async {
    await prefs.setString(
      contentCacheKey,
      jsonEncode({'endpoint': endpoint, 'body': source}),
    );
    final data = await repository(
      MockClient((_) async => throw const SocketException('offline')),
    ).load();
    expect(data.isCached, isTrue);
    await expectLater(
      repository(
        MockClient((_) async => throw const SocketException('offline')),
        url: 'https://other.example.test/content.json',
      ).load(),
      throwsFormatException,
    );
  });
  test(
    'invalid remote and corrupt cache fail closed with no sample fallback',
    () async {
      await prefs.setString(contentCacheKey, 'broken');
      await expectLater(
        repository(MockClient((_) async => http.Response('{}', 200))).load(),
        throwsFormatException,
      );
    },
  );
  test('missing configured source never manufactures a bank', () async {
    var called = false;
    await expectLater(
      repository(
        MockClient((_) async {
          called = true;
          return http.Response.bytes(utf8.encode(source), 200);
        }),
        url: '',
      ).load(),
      throwsFormatException,
    );
    expect(called, isFalse);
  });
  test('source-less legacy fixture is rejected even over HTTPS', () async {
    final legacy = File('test/fixtures/content.json').readAsStringSync();
    await expectLater(
      repository(
        MockClient((_) async => http.Response.bytes(utf8.encode(legacy), 200)),
      ).load(),
      throwsFormatException,
    );
    expect(prefs.containsKey(contentCacheKey), isFalse);
  });
  test(
    'malformed UTF8 is rejected rather than replacing legal characters',
    () async {
      await expectLater(
        repository(
          MockClient((_) async => http.Response.bytes([0xff], 200)),
        ).load(),
        throwsFormatException,
      );
      expect(prefs.containsKey(contentCacheKey), isFalse);
    },
  );
  test('non HTTPS configuration fails before any network request', () async {
    var called = false;
    await expectLater(
      repository(
        MockClient((_) async {
          called = true;
          return http.Response.bytes(utf8.encode(source), 200);
        }),
        url: 'http://unsafe.example.test',
      ).load(),
      throwsFormatException,
    );
    expect(called, isFalse);
  });
  test('HTTPS redirect cannot downgrade transport', () async {
    var requests = 0;
    await expectLater(
      repository(
        MockClient((_) async {
          requests++;
          return http.Response(
            '',
            302,
            headers: {'location': 'http://unsafe.example.test'},
          );
        }),
      ).load(),
      throwsFormatException,
    );
    expect(requests, 1);
  });
  test('oversized server payload is never cached', () async {
    await expectLater(
      repository(
        MockClient(
          (_) async =>
              http.Response('x' * (ContentRepository.maxBytes + 1), 200),
        ),
      ).load(),
      throwsFormatException,
    );
    expect(prefs.containsKey(contentCacheKey), isFalse);
  });
  test(
    'oversized imported and cached banks cannot bypass the byte limit',
    () async {
      final oversized = 'x' * (ContentRepository.maxBytes + 1);
      await prefs.setString(importedContentKey, oversized);
      await expectLater(
        repository(
          MockClient(
            (_) async => http.Response.bytes(utf8.encode(source), 200),
          ),
        ).load(),
        throwsFormatException,
      );
      await prefs.remove(importedContentKey);
      await prefs.setString(
        contentCacheKey,
        jsonEncode({'endpoint': endpoint, 'body': oversized}),
      );
      await expectLater(
        repository(
          MockClient((_) async => throw const SocketException('offline')),
        ).load(),
        throwsFormatException,
      );
    },
  );
  test(
    'bounded timeout fails closed rather than hanging or inventing data',
    () async {
      await expectLater(
        repository(
          MockClient((_) async {
            await Future<void>.delayed(const Duration(milliseconds: 20));
            return http.Response.bytes(utf8.encode(source), 200);
          }),
          timeout: const Duration(milliseconds: 1),
        ).load(),
        throwsFormatException,
      );
    },
  );
  test('redirect loops terminate and missing location fails closed', () async {
    var requests = 0;
    await expectLater(
      repository(
        MockClient((_) async {
          requests++;
          return http.Response('', 302, headers: {'location': endpoint});
        }),
      ).load(),
      throwsFormatException,
    );
    expect(requests, lessThanOrEqualTo(4));
    await expectLater(
      repository(MockClient((_) async => http.Response('', 302))).load(),
      throwsFormatException,
    );
  });
  test(
    'valid cache survives a server rejection without being overwritten',
    () async {
      await prefs.setString(
        contentCacheKey,
        jsonEncode({'endpoint': endpoint, 'body': source}),
      );
      final data = await repository(
        MockClient((_) async => http.Response('no', 503)),
      ).load();
      expect(data.isCached, isTrue);
      expect(
        (jsonDecode(prefs.getString(contentCacheKey)!) as Map)['body'],
        source,
      );
    },
  );
}
