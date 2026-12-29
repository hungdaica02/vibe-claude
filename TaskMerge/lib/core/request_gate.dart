import 'dart:async';
import 'dart:collection';

import 'package:http/http.dart' as http;

/// Hàng đợi chung cho mọi lượt gọi GitHub: tối đa [maxConcurrent] lượt cùng
/// lúc, xong lượt nào thì lượt kế tiếp vào thay. Gọi dồn dập hơn sẽ bị GitHub
/// chặn ("secondary rate limit") dù còn nhiều lượt/giờ.
class RequestGate {
  RequestGate._();

  static const maxConcurrent = 20;
  static const maxRetries = 5;

  /// Tổng thời gian một lượt gọi được tự chờ, quá thì báo lỗi.
  static const maxWaitSeconds = 90;

  /// Độ dài "1 giây" khi chờ (test rút ngắn).
  static Duration second = const Duration(seconds: 1);

  static int _running = 0;
  static final _queue = Queue<Completer<void>>();
  static DateTime? _pausedUntil;

  /// Chạy [call]; GitHub bảo chờ (`retry-after`) thì cả hàng đợi dừng lại,
  /// hết giờ chờ tự gọi lại đúng lượt đó. Lượt bị chặn chưa được GitHub xử lý
  /// nên gọi lại không tạo trùng.
  static Future<http.Response> run(
    Future<http.Response> Function() call,
  ) async {
    if (_running >= maxConcurrent) {
      final turn = Completer<void>();
      _queue.add(turn);
      await turn.future; // nhận lại chỗ của lượt vừa xong
    } else {
      _running++;
    }
    try {
      var waited = 0;
      for (var retry = 0; ; retry++) {
        await _untilResumed();
        final res = await call();
        final asked = _retryAfter(res);
        if (asked == null || retry >= maxRetries) return res;
        // Bị chặn liên tiếp thì chờ lâu dần: 1, 2, 4, 8, 16 giây.
        final backoff = 1 << retry;
        final wait = asked > backoff ? asked : backoff;
        waited += wait;
        if (waited > maxWaitSeconds) return res;
        final until = DateTime.now().add(second * wait);
        if (_pausedUntil == null || until.isAfter(_pausedUntil!)) {
          _pausedUntil = until;
        }
      }
    } finally {
      if (_queue.isNotEmpty) {
        _queue.removeFirst().complete();
      } else {
        _running--;
      }
    }
  }

  static Future<void> _untilResumed() async {
    while (_pausedUntil != null) {
      final left = _pausedUntil!.difference(DateTime.now());
      if (left <= Duration.zero) {
        _pausedUntil = null;
        return;
      }
      await Future<void>.delayed(left);
    }
  }

  /// Số giây GitHub bảo chờ; null khi không bị chặn, hoặc đã hết hẳn lượt/giờ
  /// (chờ vài giây không giải quyết được).
  static int? _retryAfter(http.Response res) {
    if (res.statusCode != 403 && res.statusCode != 429) return null;
    if (res.headers['x-ratelimit-remaining'] == '0') return null;
    return int.tryParse(res.headers['retry-after'] ?? '');
  }
}
