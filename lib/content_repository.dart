import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'models.dart';
import 'storage.dart' show importedContentKey;

const contentCacheKey = 'content_cache_v1';

class ContentRepository {
  ContentRepository({
    required this.preferences,
    required this.endpoint,
    http.Client? client,
    this.timeout = const Duration(seconds: 10),
  }) : _client = client ?? http.Client();
  final SharedPreferences preferences;
  final String endpoint;
  final Duration timeout;
  final http.Client _client;
  static const maxBytes = 2 * 1024 * 1024;
  void close() => _client.close();
  bool _secure(Uri uri) =>
      uri.scheme == 'https' && uri.host.isNotEmpty && uri.userInfo.isEmpty;
  Content _decode(
    String text, {
    bool isImported = false,
    bool isRemote = false,
    bool isCached = false,
  }) {
    if (utf8.encode(text).length > maxBytes) {
      throw const FormatException('حجم بانک ذخیره شده بیش از حد مجاز است.');
    }
    return Content.decode(
      text,
      isImported: isImported,
      isRemote: isRemote,
      isCached: isCached,
      requireProvenance: true,
    );
  }

  Future<Content> load() async {
    final imported = preferences.getString(importedContentKey);
    if (imported != null) {
      return _decode(imported, isImported: true);
    }
    if (endpoint.isNotEmpty) {
      final uri = Uri.tryParse(endpoint);
      if (uri == null || !_secure(uri))
        throw const FormatException('نشانی محتوا باید امن و با HTTPS باشد.');
      try {
        final text = await _download(uri).timeout(
          timeout,
          onTimeout: () {
            _client.close();
            throw TimeoutException('دریافت محتوا بیش از حد طول کشید.');
          },
        );
        final content = _decode(text, isRemote: true);
        try {
          await preferences.setString(
            contentCacheKey,
            jsonEncode({'endpoint': endpoint, 'body': text}),
          );
        } on Object {
          /* Fresh validated data is still usable if optional caching fails. */
        }
        return content;
      } on Object {
        try {
          final cached = jsonDecode(
            preferences.getString(contentCacheKey) ?? 'null',
          );
          if (cached is Map && cached['endpoint'] == endpoint) {
            return _decode(cached['body'] as String, isCached: true);
          }
        } on Object {
          /* Invalid or foreign cached content is never displayed. */
        }
      }
    }
    throw const FormatException(
      'بانک معتبر در دسترس نیست. اتصال و منبع را بررسی کنید یا بانک دارای منبع وارد کنید.',
    );
  }

  Future<String> _download(Uri uri) async {
    var target = uri;
    for (var redirects = 0; redirects <= 3; redirects++) {
      final request = http.Request('GET', target)..followRedirects = false;
      request.headers['Accept'] = 'application/json';
      final response = await _client.send(request);
      if ([301, 302, 303, 307, 308].contains(response.statusCode)) {
        final location = response.headers['location'];
        await response.stream.take(0).drain<void>();
        if (location == null)
          throw const FormatException('نشانی مقصد معتبر نیست.');
        final next = target.resolve(location);
        if (!_secure(next))
          throw const FormatException('انتقال به اتصال ناامن مجاز نیست.');
        target = next;
        continue;
      }
      if (response.statusCode != 200) {
        await response.stream.take(0).drain<void>();
        throw const FormatException('دریافت محتوا انجام نشد.');
      }
      final body = BytesBuilder(copy: false);
      await for (final chunk in response.stream) {
        if (body.length + chunk.length > maxBytes)
          throw const FormatException('حجم محتوا بیش از حد مجاز است.');
        body.add(chunk);
      }
      return utf8.decode(body.takeBytes());
    }
    throw const FormatException('تعداد انتقال های سرویس بیش از حد مجاز است.');
  }
}
