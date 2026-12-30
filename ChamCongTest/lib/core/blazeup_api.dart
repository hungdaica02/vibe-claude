import 'dart:convert';
import 'dart:io' show File, Platform;

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import 'http_util.dart';
import 'store.dart';

/// Host mặc định = production, giống app thật. Đổi khi build bằng
/// --dart-define=BLAZEUP_HOST=api.stg.blazeup.ai để test trên staging.
const String kBlazeupHost = String.fromEnvironment(
  'BLAZEUP_HOST',
  defaultValue: 'api.blazeup.ai',
);

/// Tenant trả về ở bước 1 (chỉ gửi email).
class TenantOption {
  TenantOption(this.id, this.name, this.verificationKey);
  final String id;
  final String name;
  final String? verificationKey;

  static List<TenantOption> listFrom(Map<String, dynamic> data) {
    final raw = data['tenants'] ??
        data['tenantList'] ??
        data['availableTenants'] ??
        data['companies'];
    if (raw is! List) return [];
    final out = <TenantOption>[];
    for (final e in raw.whereType<Map>()) {
      final id = str(e['id'] ?? e['_id'] ?? e['tenantId'] ?? e['tenant_id']);
      final name = str(
        e['name'] ??
            e['companyName'] ??
            e['company_name'] ??
            e['title'] ??
            e['tenantName'],
      );
      if (id == null || name == null) continue;
      out.add(TenantOption(id, name, str(e['verificationKey'])));
    }
    return out;
  }
}

class Person {
  Person(this.id, this.name, {this.email, this.locationId});
  final String id;
  final String name;
  final String? email;

  /// campus/location của nhân viên (để báo trước GPS cần thiết).
  final String? locationId;
}

/// Kết quả gọi API clock — giữ nguyên status + body để QC đọc, kể cả khi lỗi.
class ClockResult {
  ClockResult(this.statusCode, this.rawBody, this.json);
  final int statusCode;
  final String rawBody;
  final dynamic json;

  bool get ok => statusCode >= 200 && statusCode < 300;

  /// message/openSession... rút từ body cho dễ nhìn.
  String get summary {
    try {
      if (json is Map) {
        final m = json['message'] ??
            (json['data'] is Map ? json['data']['message'] : null);
        if (m != null) return m.toString();
      }
    } catch (_) {}
    return rawBody.isEmpty ? '(không có nội dung)' : rawBody;
  }
}

/// Tài khoản bật 2FA: cần nhập mã để đăng nhập tiếp.
/// [emailFactor] = true nếu có RECOVERY_EMAIL (mã gửi qua email/gmail);
/// ngược lại thường là AUTHENTICATOR (mã từ app xác thực).
class TwoFactorRequired implements Exception {
  TwoFactorRequired(this.email, this.type, this.emailFactor);
  final String email;
  final String type; // RECOVERY_EMAIL | AUTHENTICATOR | ...
  final bool emailFactor;
}

/// Một ngày trong lịch sử chấm công.
class DayAttendance {
  DayAttendance({
    required this.date,
    required this.hasClockIn,
    required this.hasClockOut,
    required this.clockIn,
    required this.clockOut,
  });

  final DateTime date; // ngày (local, 00:00)
  final bool hasClockIn;
  final bool hasClockOut;
  final DateTime? clockIn;
  final DateTime? clockOut;

  bool get isWeekend =>
      date.weekday == DateTime.saturday || date.weekday == DateTime.sunday;

  /// Trạng thái hiển thị cho ngày làm việc.
  /// done | missingOut | missingIn | missingBoth
  String get status {
    if (hasClockIn && hasClockOut) return 'done';
    if (hasClockIn && !hasClockOut) return 'missingOut';
    if (!hasClockIn && hasClockOut) return 'missingIn';
    return 'missingBoth';
  }
}

/// Tình trạng hôm nay (để bật/mờ nút).
class TodayStatus {
  TodayStatus({
    required this.clockedIn,
    required this.clockedToday,
    this.clockInAt,
    this.clockOutAt,
    this.workedMinutes,
  });

  /// Đang trong ca (đã clock in, chưa clock out).
  final bool clockedIn;

  /// Hôm nay đã có ít nhất một lần clock in.
  final bool clockedToday;

  /// Giờ clock in (ca đang mở, hoặc lần vào đầu ngày).
  final DateTime? clockInAt;

  /// Giờ clock out gần nhất trong ngày.
  final DateTime? clockOutAt;

  /// Tổng số phút đã làm hôm nay (today.workedMinutes).
  final int? workedMinutes;
}

/// Phiên BlazeUp: đăng nhập email/mật khẩu (giống app), lưu mật khẩu để token
/// hết hạn (401) thì tự đăng nhập lại. Không có logout.
class BlazeupApi {
  static const _key = 'blazeup_session';

  String email = '';
  String _password = '';
  String tenantId = '';
  String tenantName = '';
  String accessToken = '';
  Person? me;

  // Thông tin đăng nhập đang chờ nhập mã 2FA.
  String _pendingEmail = '';
  String _pendingPassword = '';
  TenantOption? _pendingTenant;
  String _pendingType = 'RECOVERY_EMAIL'; // loại MFA sẽ xác thực

  bool get isLoggedIn => accessToken.isNotEmpty;
  bool get hasSavedCredentials => email.isNotEmpty && _password.isNotEmpty;

  String get _platform => Platform.isIOS || Platform.isMacOS ? 'IOS' : 'ANDROID';

  Uri _uri(String path, [Map<String, String>? q]) =>
      Uri.https(kBlazeupHost, path, q);

  Map<String, String> _headers({bool auth = true}) => {
        'Content-Type': 'application/json; charset=UTF-8',
        'x-platform': _platform,
        if (auth) 'authorization': 'Bearer $accessToken',
      };

  // ---------------- Đăng nhập ----------------

  /// Bước 1: chỉ gửi email → danh sách tenant kèm verificationKey mới.
  Future<List<TenantOption>> fetchTenants(String email) async {
    final res = await http
        .post(
          _uri('/auth-api/sign-in/credentials'),
          headers: _headers(auth: false),
          body: jsonEncode({'email': email.trim()}),
        )
        .timeout(requestTimeout);
    debugPrint('[login] tenants HTTP ${res.statusCode}');
    final json = decodeOrThrow(res, service: 'Lấy tenant');
    final data = json is Map ? json['data'] : null;
    if (data is! Map) return [];
    return TenantOption.listFrom(Map<String, dynamic>.from(data));
  }

  /// Bước 2: email + mật khẩu + tenant → token. Trả danh sách nếu BE bắt chọn
  /// lại tenant, null khi vào xong.
  Future<List<TenantOption>?> login({
    required String email,
    required String password,
    TenantOption? tenant,
    String? code, // mã 2FA (email) nếu có
  }) async {
    final res = await http
        .post(
          _uri('/auth-api/sign-in/credentials'),
          headers: _headers(auth: false),
          body: jsonEncode({
            'rememberMe': true,
            'email': email.trim(),
            'password': password,
            if (tenant != null) 'tenant': tenant.id,
            if ((tenant?.verificationKey ?? '').isNotEmpty)
              'verificationKey': tenant!.verificationKey,
            if (code != null && code.trim().isNotEmpty) ...{
              'code': code.trim(),
              'type': _pendingType,
            },
          }),
        )
        .timeout(requestTimeout);
    debugPrint('[login] HTTP ${res.statusCode}');
    final json = decodeOrThrow(res, service: 'Đăng nhập');
    final data = json is Map ? json['data'] : null;
    if (data is! Map) throw ApiException('Phản hồi đăng nhập không hợp lệ');
    final map = Map<String, dynamic>.from(data);
    final token = str(map['accessToken']);
    if (token == null) {
      final tenants = TenantOption.listFrom(map);
      if (tenants.isNotEmpty) return tenants;
      // Bật 2FA: lưu lại thông tin, đọc loại MFA, báo UI mở ô nhập mã.
      if (map['requiredTwoFactor'] != null && (code == null || code.isEmpty)) {
        _pendingEmail = email.trim();
        _pendingPassword = password;
        _pendingTenant = tenant;
        final types = <String>[];
        final rtf = map['requiredTwoFactor'];
        if (rtf is List) {
          for (final f in rtf) {
            if (f is Map && f['type'] != null) types.add(f['type'].toString());
          }
        }
        // Ưu tiên AUTHENTICATOR (mã từ app xác thực, không cần gửi email).
        if (types.contains('AUTHENTICATOR')) {
          _pendingType = 'AUTHENTICATOR';
        } else if (types.contains('RECOVERY_EMAIL')) {
          _pendingType = 'RECOVERY_EMAIL';
        } else {
          _pendingType = types.isNotEmpty ? types.first : 'AUTHENTICATOR';
        }
        final emailFactor = _pendingType == 'RECOVERY_EMAIL';
        throw TwoFactorRequired(email.trim(), _pendingType, emailFactor);
      }
      if (map['isFirstLogin'] == true) {
        throw ApiException('Lần đăng nhập đầu: đổi mật khẩu trên app BlazeUp trước');
      }
      throw ApiException('Không nhận được token');
    }
    accessToken = token;
    this.email = email.trim();
    _password = password;
    tenantId = str(map['tenant']) ?? tenant?.id ?? tenantId;
    if (tenant != null) tenantName = tenant.name;
    await loadMe();
    await _save();
    return null;
  }

  /// Gửi mã xác thực về email (RECOVERY_EMAIL) cho tài khoản đang chờ 2FA.
  Future<void> requestEmailOtp() async {
    final mail = _pendingEmail.isNotEmpty ? _pendingEmail : email;
    final res = await http
        .post(
          _uri('/auth-api/two-factors/public/otp'),
          headers: _headers(auth: false),
          body: jsonEncode({'email': mail}),
        )
        .timeout(requestTimeout);
    debugPrint('[otp] HTTP ${res.statusCode}');
    decodeOrThrow(res, service: 'Gửi mã');
  }

  /// Nhập mã 2FA email để hoàn tất đăng nhập.
  Future<void> completeTwoFactor(String code) async {
    if (_pendingEmail.isEmpty) throw ApiException('Không có phiên 2FA đang chờ');
    final more = await login(
      email: _pendingEmail,
      password: _pendingPassword,
      tenant: _pendingTenant,
      code: code,
    );
    if (more != null) throw ApiException('BE vẫn yêu cầu chọn tenant');
    _pendingEmail = '';
    _pendingPassword = '';
    _pendingTenant = null;
  }

  /// Đăng nhập lại bằng mật khẩu đã lưu, vào đúng tenant cũ.
  Future<void> quickLogin() async {
    if (!hasSavedCredentials) throw ApiException('Chưa lưu mật khẩu');
    final tenants = await fetchTenants(email);
    final t = tenants.where((t) => t.id == tenantId).firstOrNull ??
        (tenants.length == 1 ? tenants.first : null);
    if (t == null) throw ApiException('Không tìm thấy tenant đã lưu');
    final more = await login(email: email, password: _password, tenant: t);
    if (more != null) throw ApiException('BE vẫn yêu cầu chọn tenant');
  }

  Future<void> loadMe() async {
    final res = await http
        .get(_uri('/auth-api/current-user'), headers: _headers())
        .timeout(requestTimeout);
    final json = decodeOrThrow(res, service: 'current-user');
    final data = envelopeObject(json);
    final emp = data?['employee'];
    if (emp is Map) {
      final general = emp['generalInfo'];
      final personal = emp['personalInfo'];
      final name = str(personal is Map ? personal['legalFullName'] : null) ??
          str(general is Map
              ? [general['firstName'], general['lastName']]
                  .where((e) => e != null)
                  .join(' ')
              : null) ??
          email;
      final id = str(emp['_id']);
      final loc = str(emp['location'] ?? emp['campus'] ?? emp['campusId']);
      if (id != null) me = Person(id, name, email: email, locationId: loc);
    }
  }

  /// Mở app: có token thì dùng, hỏng thì tự đăng nhập lại bằng mật khẩu đã lưu.
  Future<void> restore() async {
    final m = await Store.readJson(_key);
    email = str(m['email']) ?? '';
    _password = str(m['password']) ?? '';
    tenantId = str(m['tenantId']) ?? '';
    tenantName = str(m['tenantName']) ?? '';
    accessToken = str(m['accessToken']) ?? '';
    if (!isLoggedIn && !hasSavedCredentials) return;
    try {
      if (isLoggedIn) {
        await loadMe();
      } else {
        await quickLogin();
      }
    } catch (_) {
      // token hỏng mà còn mật khẩu → thử đăng nhập lại; vẫn lỗi thì để trống.
      try {
        await quickLogin();
      } catch (_) {
        accessToken = '';
      }
    }
  }

  Future<void> _save() => Store.writeJson(_key, {
        'email': email,
        'password': _password,
        'tenantId': tenantId,
        'tenantName': tenantName,
        'accessToken': accessToken,
      });

  // ---------------- Chấm công (time-api) ----------------

  /// POST /time-api/attendances/clock?action=IN|OUT
  /// Giống hệt app thật. Không ném lỗi: trả nguyên status + body để QC đọc,
  /// kể cả 400/409. 401 thì tự đăng nhập lại 1 lần rồi gọi lại.
  Future<ClockResult> clock({
    required String action, // 'IN' | 'OUT'
    double? lat,
    double? lng,
    double? accuracyMeters,
    String? workplace, // OFFICE | WFH | ONSITE | OTHER (bắt buộc khi IN)
    String? type, // KIOSK | MOBILE | WEB
    Map<String, dynamic>? imageFileKey,
    String? bleWarning,
    String? deviceWarning,
    String? comment,
  }) async {
    final uri = _uri('/time-api/attendances/clock', {'action': action});
    final hasGps = lat != null && lng != null;
    final body = <String, dynamic>{
      'gps': hasGps
          ? {
              'lat': lat,
              'lng': lng,
              'accuracyMeters': ?accuracyMeters,
            }
          : null,
      'imageFileKey': imageFileKey,
      'bleWarning': (bleWarning?.trim().isEmpty ?? true) ? null : bleWarning!.trim(),
      'deviceWarning':
          (deviceWarning?.trim().isEmpty ?? true) ? null : deviceWarning!.trim(),
      'workplace': workplace,
      'type': type,
      'comment': (comment?.trim().isEmpty ?? true) ? null : comment!.trim(),
    };
    final payload = jsonEncode(body);

    Future<http.Response> send() => http
        .post(uri, headers: _headers(), body: payload)
        .timeout(requestTimeout);

    var res = await send();
    if (res.statusCode == 401 && hasSavedCredentials) {
      await quickLogin();
      res = await send();
    }
    debugPrint('[clock $action] HTTP ${res.statusCode} ${res.body}');
    return ClockResult(res.statusCode, utf8.decode(res.bodyBytes), decodeBody(res));
  }

  /// Upload ảnh chân dung (gallery) lên Doc Central → trả imageFileKey
  /// {provider, key, filename} để gửi kèm clock. Lỗi thì ném ApiException.
  Future<Map<String, dynamic>> uploadImage(File file) async {
    Future<http.StreamedResponse> send() async {
      final req = http.MultipartRequest(
        'POST',
        _uri('/dc-api/storage/upload'),
      );
      req.headers['authorization'] = 'Bearer $accessToken';
      req.headers['x-platform'] = _platform;
      req.fields['module'] = 'ATTENDANCE';
      req.files.add(await http.MultipartFile.fromPath(
        'file',
        file.path,
        contentType: _imageMediaType(file.path),
      ));
      return req.send();
    }

    var streamed = await send();
    var res = await http.Response.fromStream(streamed);
    if (res.statusCode == 401 && hasSavedCredentials) {
      await quickLogin();
      streamed = await send();
      res = await http.Response.fromStream(streamed);
    }
    if (res.statusCode != 200 && res.statusCode != 201) {
      throw ApiException('Upload ảnh lỗi (HTTP ${res.statusCode})');
    }
    final json = jsonDecode(utf8.decode(res.bodyBytes));
    final d = (json is Map && json['data'] is Map) ? json['data'] : json;
    if (d is! Map || str(d['key']) == null || str(d['provider']) == null) {
      throw ApiException('Phản hồi upload không hợp lệ');
    }
    return {
      'provider': str(d['provider']),
      'key': str(d['key']),
      if (str(d['filename']) != null) 'filename': str(d['filename']),
    };
  }

  MediaType _imageMediaType(String path) {
    final ext = path.split('.').last.toLowerCase();
    switch (ext) {
      case 'png':
        return MediaType('image', 'png');
      case 'heic':
        return MediaType('image', 'heic');
      case 'webp':
        return MediaType('image', 'webp');
      default:
        return MediaType('image', 'jpeg');
    }
  }

  /// Tình trạng hôm nay (currentSession + đã clock in chưa).
  Future<TodayStatus> todaySummary() async {
    Future<http.Response> send() => http
        .get(_uri('/time-api/attendances', {'type': 'TODAY_SUMMARY'}),
            headers: _headers())
        .timeout(requestTimeout);
    var res = await send();
    if (res.statusCode == 401 && hasSavedCredentials) {
      await quickLogin();
      res = await send();
    }
    final json = decodeOrThrow(res, service: 'Tình trạng hôm nay');
    final data = envelopeObject(json);
    final cur = data?['currentSession'];
    final status = cur is Map ? str(cur['status']) : null;
    final clockedIn = status == 'CLOCKED_IN';
    DateTime? clockInAt;
    if (clockedIn && cur is Map) {
      final started = str(cur['startedAt'] ?? cur['clockInTime'] ?? cur['clockIn']);
      if (started != null) clockInAt = DateTime.tryParse(started)?.toLocal();
    }
    // Giờ clock out gần nhất trong ngày (nếu có).
    DateTime? clockOutAt;
    final lastEnd = cur is Map ? str(cur['lastSessionEndedAt']) : null;
    if (lastEnd != null) clockOutAt = DateTime.tryParse(lastEnd)?.toLocal();
    // Tổng phút làm hôm nay.
    int? workedMinutes;
    final todayObj = data?['today'];
    if (todayObj is Map && todayObj['workedMinutes'] is num) {
      workedMinutes = (todayObj['workedMinutes'] as num).toInt();
    }
    // Đã clock in hôm nay: đang trong ca, hoặc phiên gần nhất kết thúc hôm nay.
    bool clockedToday = clockedIn;
    if (!clockedToday && clockOutAt != null) {
      final now = DateTime.now();
      if (clockOutAt.year == now.year &&
          clockOutAt.month == now.month &&
          clockOutAt.day == now.day) {
        clockedToday = true;
      }
    }
    return TodayStatus(
        clockedIn: clockedIn,
        clockedToday: clockedToday,
        clockInAt: clockInAt,
        clockOutAt: clockOutAt,
        workedMinutes: workedMinutes);
  }

  /// Trạng thái hôm nay đầy đủ: ghép TODAY_SUMMARY (trạng thái + tổng giờ)
  /// với HISTORY của ngày hôm nay (giờ vào/ra chính xác cho label widget).
  Future<TodayStatus> todayStatusFull() async {
    final sum = await todaySummary();
    DateTime? inAt = sum.clockInAt;
    DateTime? outAt = sum.clockOutAt;
    try {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final list = await history(today, today);
      if (list.isNotEmpty) {
        final d = list.first;
        if (d.clockIn != null) inAt = d.clockIn;
        if (d.clockOut != null) outAt = d.clockOut;
      }
    } catch (_) {}
    return TodayStatus(
      clockedIn: sum.clockedIn,
      clockedToday: sum.clockedToday,
      clockInAt: inAt,
      clockOutAt: outAt,
      workedMinutes: sum.workedMinutes,
    );
  }

  /// Lịch sử chấm công trong khoảng [from, to] (local date).
  Future<List<DayAttendance>> history(DateTime from, DateTime to) async {
    String d(DateTime x) =>
        '${x.year.toString().padLeft(4, '0')}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';
    Future<http.Response> send() => http
        .get(
            _uri('/time-api/attendances', {
              'type': 'HISTORY',
              'fromDate': d(from),
              'toDate': d(to),
              'limit': '100',
            }),
            headers: _headers())
        .timeout(requestTimeout);
    var res = await send();
    if (res.statusCode == 401 && hasSavedCredentials) {
      await quickLogin();
      res = await send();
    }
    final json = decodeOrThrow(res, service: 'Lịch sử');
    final data = envelopeObject(json);
    final rows = data?['rows'];
    // Gộp nhiều bản ghi cùng ngày (có thể có nhiều phiên trong ngày).
    final byDate = <String, DayAttendance>{};
    if (rows is List) {
      for (final r in rows.whereType<Map>()) {
        final dateStr = str(r['date']);
        if (dateStr == null) continue;
        final day = DateTime.tryParse(dateStr);
        if (day == null) continue;
        final key = dateStr.substring(0, 10);
        DateTime? firstIn;
        DateTime? lastOut;
        final sessions = r['sessions'];
        if (sessions is List) {
          for (final s in sessions.whereType<Map>()) {
            final ci = str(s['clockIn']);
            final co = str(s['clockOut']);
            if (ci != null) {
              final t = DateTime.tryParse(ci)?.toLocal();
              final cur = firstIn;
              if (t != null && (cur == null || t.isBefore(cur))) {
                firstIn = t;
              }
            }
            if (co != null) {
              final t = DateTime.tryParse(co)?.toLocal();
              final cur = lastOut;
              if (t != null && (cur == null || t.isAfter(cur))) {
                lastOut = t;
              }
            }
          }
        }
        final existing = byDate[key];
        final hasIn = firstIn != null || (existing?.hasClockIn ?? false);
        final hasOut = lastOut != null || (existing?.hasClockOut ?? false);
        byDate[key] = DayAttendance(
          date: DateTime(day.year, day.month, day.day),
          hasClockIn: hasIn,
          hasClockOut: hasOut,
          clockIn: firstIn ?? existing?.clockIn,
          clockOut: lastOut ?? existing?.clockOut,
        );
      }
    }
    final list = byDate.values.toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    return list;
  }
}
