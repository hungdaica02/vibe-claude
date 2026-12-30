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

/// Rút chuỗi an toàn: trả về null nếu không phải string không rỗng.
String? str(dynamic v) {
  if (v is String && v.trim().isNotEmpty) return v.trim();
  return null;
}

dynamic decodeBody(http.Response res) {
  try {
    return jsonDecode(utf8.decode(res.bodyBytes));
  } catch (_) {
    return null;
  }
}

/// Trả body khi 2xx, ngược lại ném [ApiException] kèm câu báo lỗi của server.
dynamic decodeOrThrow(http.Response res, {String service = ''}) {
  final body = decodeBody(res);
  if (res.statusCode >= 200 && res.statusCode < 300) return body;
  var msg = '${service.isEmpty ? '' : '$service: '}HTTP ${res.statusCode}';
  try {
    if (body is Map) {
      final data = body['data'];
      if (data is List && data.isNotEmpty && data.first is Map) {
        final m = (data.first as Map)['defaultMessage'] ??
            (data.first as Map)['message'];
        if (m != null) msg = '$msg — $m';
      } else if (body['message'] != null) {
        msg = '$msg — ${body['message']}';
      }
    }
  } catch (_) {}
  throw ApiException(msg, statusCode: res.statusCode);
}

/// Lấy object `data` trong envelope `{ data, message }`.
Map<String, dynamic>? envelopeObject(dynamic json) {
  final data = json is Map ? json['data'] : null;
  return data is Map ? Map<String, dynamic>.from(data) : null;
}
