import 'dart:convert';

import 'package:http/http.dart' as http;

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

const requestTimeout = Duration(seconds: 25);

dynamic decodeBody(http.Response res) {
  try {
    return jsonDecode(utf8.decode(res.bodyBytes));
  } catch (_) {
    return null;
  }
}

/// Trả body khi 2xx, ngược lại ném [ApiException] với câu báo lỗi của server.
dynamic decodeOrThrow(http.Response res, {String service = ''}) {
  final body = decodeBody(res);
  if (res.statusCode >= 200 && res.statusCode < 300) return body;
  var msg = '${service.isEmpty ? '' : '$service: '}HTTP ${res.statusCode}';
  try {
    if (body is Map) {
      final data = body['data'];
      if (data is List && data.isNotEmpty && data.first is Map) {
        final m =
            (data.first as Map)['defaultMessage'] ??
            (data.first as Map)['message'];
        if (m != null) msg = '$msg — $m';
      } else if (body['message'] != null) {
        msg = '$msg — ${body['message']}';
      }
      final errors = body['errors'];
      if (errors is List && errors.isNotEmpty && errors.first is Map) {
        final m = (errors.first as Map)['message'];
        if (m != null) msg = '$msg ($m)';
      }
    }
  } catch (_) {}
  throw ApiException('$msg${_limitNote(res)}', statusCode: res.statusCode);
}

/// Thời gian chờ do chính GitHub gửi kèm khi chặn; không gửi thì không đoán.
String _limitNote(http.Response res) {
  if (res.statusCode != 403 && res.statusCode != 429) return '';
  final wait = int.tryParse(res.headers['retry-after'] ?? '');
  if (wait != null) return '\nGitHub yêu cầu chờ $wait giây.';
  final reset = int.tryParse(res.headers['x-ratelimit-reset'] ?? '');
  if (res.headers['x-ratelimit-remaining'] == '0' && reset != null) {
    final at = DateTime.fromMillisecondsSinceEpoch(reset * 1000);
    String two(int v) => v.toString().padLeft(2, '0');
    return '\nĐã dùng hết ${res.headers['x-ratelimit-limit'] ?? ''} lượt/giờ, '
        'mở lại lúc ${two(at.hour)}:${two(at.minute)}.';
  }
  return '';
}

String? str(Object? v) {
  if (v == null) return null;
  final s = v.toString().trim();
  return s.isEmpty ? null : s;
}

/// `{data: [...]}`, `{data: {items: [...]}}`, `{items: [...]}` hoặc list trần.
List<Map<String, dynamic>> envelopeList(dynamic json) {
  dynamic raw;
  if (json is List) {
    raw = json;
  } else if (json is Map) {
    final data = json['data'];
    if (data is List) {
      raw = data;
    } else if (data is Map) {
      raw = data['items'] ?? data['data'];
    } else {
      raw = json['items'];
    }
  }
  if (raw is! List) return const [];
  return raw.whereType<Map>().map(Map<String, dynamic>.from).toList();
}

Map<String, dynamic>? envelopeObject(dynamic json) {
  if (json is! Map) return null;
  final data = json['data'];
  if (data is Map) return Map<String, dynamic>.from(data);
  return Map<String, dynamic>.from(json);
}
