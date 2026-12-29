import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Ghi lỗi GitHub xuống file trong thư mục riêng của app (xoá app là mất file).
/// Chỉ ghi khi có lỗi. Không ghi token.
///
/// Android: /sdcard/Android/data/com.hdc.task_merge/files/github_errors.log
class ErrorLog {
  ErrorLog._();

  static const fileName = 'github_errors.log';

  /// Quá cỡ này thì file cũ đổi thành `.1` (giữ tối đa 2 file).
  static int maxBytes = 1024 * 1024;

  /// Test đặt thư mục riêng.
  static Directory? directory;

  static Future<void> _queue = Future.value();

  /// Xong khi mọi dòng đang chờ đã ghi xuống file.
  static Future<void> get idle => _queue;

  static Future<File> file() async {
    final dir = directory ??= Platform.isAndroid
        ? (await getExternalStorageDirectory() ??
              await getApplicationSupportDirectory())
        : await getApplicationSupportDirectory();
    return File('${dir.path}${Platform.pathSeparator}$fileName');
  }

  /// GitHub trả lỗi: ghi nguyên văn nội dung và các header về hạn mức.
  static Future<void> response(String method, Uri url, http.Response res) {
    final headers = {
      for (final e in res.headers.entries)
        if (e.key.startsWith('x-ratelimit-') ||
            e.key == 'retry-after' ||
            e.key == 'x-github-request-id' ||
            e.key == 'date')
          e.key: e.value,
    };
    final body = utf8.decode(res.bodyBytes, allowMalformed: true);
    return _write(
      '$method $url → HTTP ${res.statusCode}\n'
      '  headers: ${jsonEncode(headers)}\n'
      '  body: ${body.length > 2000 ? '${body.substring(0, 2000)}…' : body}',
    );
  }

  /// Không nhận được trả lời (mất mạng, quá giờ…).
  static Future<void> failure(String method, Uri url, Object error) =>
      _write('$method $url → $error');

  static Future<void> _write(String text) {
    final line = '${DateTime.now().toIso8601String()} $text\n';
    // Xếp hàng để nhiều lỗi cùng lúc không ghi chồng lên nhau.
    return _queue = _queue.then((_) async {
      try {
        final f = await file();
        if (await f.exists() && await f.length() > maxBytes) {
          final old = File('${f.path}.1');
          if (await old.exists()) await old.delete();
          await f.rename(old.path);
        }
        await f.writeAsString(line, mode: FileMode.append, flush: true);
      } catch (_) {} // ghi log hỏng không được làm hỏng app
    });
  }
}
