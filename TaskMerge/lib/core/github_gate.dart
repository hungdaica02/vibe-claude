import 'dart:async';
import 'dart:collection';
import 'dart:io' show HttpDate;

import 'package:http/http.dart' as http;

import 'http_util.dart';

/// GitHub đang chặn: hết hạn mức giờ, hoặc gọi dồn dập ([secondary]).
class RateLimitException extends ApiException {
  RateLimitException(this.until, {this.secondary = false, super.statusCode})
    : super(_text(until, secondary));

  final DateTime until;

  /// Chặn do gọi dồn dập: không liên quan 5.000 lượt/giờ, chỉ cần chờ ít phút.
  final bool secondary;

  static String _text(DateTime until, bool secondary) {
    String two(int v) => v.toString().padLeft(2, '0');
    final at = '${two(until.hour)}:${two(until.minute)}';
    return secondary
        ? 'GitHub chặn tạm vì gọi quá dồn dập (rate limit phụ). Thử lại sau $at.'
        : 'Tài khoản GitHub đã hết lượt gọi API trong giờ này (rate limit). '
              'Hạn mức tính theo tài khoản, dùng chung mọi token và gh, nên đổi '
              'token không có tác dụng. Mở lại lúc $at.';
  }
}

/// Cổng chung cho mọi lượt gọi GitHub trong app:
/// - tối đa [maxParallel] lượt cùng lúc (gọi dồn dập bị GitHub chặn phụ);
/// - nhớ ETag: dữ liệu không đổi thì GitHub trả 304, không tính lượt;
/// - đang bị chặn thì không gọi nữa cho tới giờ mở lại.
class GithubGate {
  GithubGate({DateTime Function()? now}) : _now = now ?? DateTime.now;

  static final shared = GithubGate();

  static const maxParallel = 4;
  static const _maxCacheBytes = 24 * 1024 * 1024;

  final DateTime Function() _now;
  int _running = 0;
  final _waiting = Queue<Completer<void>>();
  final _cache = <String, http.Response>{}; // cũ → mới
  int _cacheBytes = 0;
  final _blocked = <String, RateLimitException>{};

  static String _resource(String path) => path == '/graphql'
      ? 'graphql'
      : path.startsWith('/search/')
      ? 'search'
      : 'core';

  Future<http.Response> run(
    http.Client client,
    http.Request req,
    String token,
  ) async {
    final path = req.url.path;
    final free = path == '/rate_limit'; // GitHub không tính lượt
    final cacheKey = '$token ${req.url}';
    if (_running >= maxParallel) {
      final c = Completer<void>();
      _waiting.add(c);
      await c.future; // nhận luôn chỗ của lượt vừa xong
    } else {
      _running++;
    }
    try {
      if (!free) _throwIfBlocked(token, _resource(path));
      final cached = req.method == 'GET' ? _cache[cacheKey] : null;
      if (cached != null)
        req.headers['If-None-Match'] = cached.headers['etag']!;
      final res = await client
          .send(req)
          .then(http.Response.fromStream)
          .timeout(requestTimeout);
      if (res.statusCode == 304 && cached != null) {
        _cache.remove(cacheKey);
        _cache[cacheKey] = cached;
        return cached;
      }
      if (!free) _checkLimit(res, token, _resource(path));
      if (req.method == 'GET' && res.statusCode == 200) _store(cacheKey, res);
      return res;
    } finally {
      if (_waiting.isNotEmpty) {
        _waiting.removeFirst().complete();
      } else {
        _running--;
      }
    }
  }

  void _throwIfBlocked(String token, String resource) {
    for (final key in ['$token *', '$token $resource']) {
      final b = _blocked[key];
      if (b == null) continue;
      if (_now().isBefore(b.until)) throw b;
      _blocked.remove(key);
    }
  }

  void _checkLimit(http.Response res, String token, String resource) {
    final limited =
        res.statusCode == 429 ||
        (res.statusCode == 403 &&
            res.body.toLowerCase().contains('rate limit'));
    // GraphQL báo hết hạn mức bằng HTTP 200 kèm lỗi RATE_LIMITED.
    final graphqlOut =
        resource == 'graphql' &&
        res.statusCode == 200 &&
        res.headers['x-ratelimit-remaining'] == '0' &&
        res.body.contains('RATE_LIMIT');
    if (!limited && !graphqlOut) return;

    final now = _now();
    final retryAfter = int.tryParse(res.headers['retry-after'] ?? '');
    final reset = int.tryParse(res.headers['x-ratelimit-reset'] ?? '');
    final primary =
        retryAfter == null &&
        reset != null &&
        res.headers['x-ratelimit-remaining'] == '0';
    var wait = Duration(seconds: retryAfter ?? 60);
    if (primary) {
      // Tính theo giờ của GitHub, phòng đồng hồ máy bị lệch.
      var server = now;
      try {
        server = HttpDate.parse(res.headers['date'] ?? '');
      } catch (_) {}
      wait = DateTime.fromMillisecondsSinceEpoch(
        reset * 1000,
      ).difference(server);
      if (wait.isNegative) wait = Duration.zero;
      wait += const Duration(seconds: 2);
    }
    final e = RateLimitException(
      now.add(wait),
      secondary: !primary,
      statusCode: res.statusCode,
    );
    _blocked[primary ? '$token $resource' : '$token *'] = e;
    throw e;
  }

  void _store(String key, http.Response res) {
    final old = _cache.remove(key);
    if (old != null) _cacheBytes -= old.bodyBytes.length;
    if (res.headers['etag'] == null ||
        res.bodyBytes.length > _maxCacheBytes ~/ 4) {
      return;
    }
    _cache[key] = res;
    _cacheBytes += res.bodyBytes.length;
    while (_cacheBytes > _maxCacheBytes) {
      _cacheBytes -= _cache.remove(_cache.keys.first)!.bodyBytes.length;
    }
  }
}
