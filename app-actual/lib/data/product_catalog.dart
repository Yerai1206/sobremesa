import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// Shares in-flight catalogue requests. Only successful public product records
/// enter the bounded cache. Errors stay retryable on the next visit.
class ProductCatalog {
  ProductCatalog(
    this.fetch, {
    this.timeout = const Duration(seconds: 3),
    this.capacity = 32,
  }) : assert(capacity > 0);
  final Future<http.Response> Function(Uri) fetch;
  final Duration timeout;
  final int capacity;
  final _cache = <Uri, ({DateTime checked, Map<String, dynamic> data})>{};
  final _pending = <Uri, Future<Map<String, dynamic>>>{};
  Future<Map<String, dynamic>> read(Uri uri) {
    final cached = _cache.remove(uri);
    if (cached != null) {
      _cache[uri] = cached;
      if (DateTime.now().difference(cached.checked) < const Duration(hours: 12))
        return Future.value(cached.data);
    }
    return _pending.putIfAbsent(
      uri,
      () => _load(uri, cached?.data).whenComplete(() {
        _pending.remove(uri);
      }),
    );
  }

  Future<Map<String, dynamic>> _load(
    Uri uri,
    Map<String, dynamic>? previous,
  ) async {
    try {
      final res = await fetch(uri).timeout(timeout);
      if (res.statusCode != 200)
        throw const FormatException('Ficha no disponible');
      final data =
          jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      if (res.bodyBytes.length <= 256 * 1024) {
        _cache[uri] = (checked: DateTime.now(), data: data);
        while (_cache.length > capacity) {
          _cache.remove(_cache.keys.first);
        }
      }
      return data;
    } catch (_) {
      if (previous != null) return previous;
      rethrow;
    }
  }
}
