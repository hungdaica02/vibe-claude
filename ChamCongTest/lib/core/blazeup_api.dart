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

/// Một phiên clock in/out trong 1 bản ghi chấm công.
class ClockSession {
  ClockSession({this.clockIn, this.clockOut});
  final DateTime? clockIn;
  final DateTime? clockOut;
}

/// Một bản ghi chấm công THÔ từ BE (HISTORY) — không gộp ngày, giữ nguyên
/// các trường BE trả để đối chiếu với tính toán local.
class AttendanceRecord {
  AttendanceRecord({
    required this.date,
    this.dayOfWeek,
    required this.sessions,
    this.beWorkedMinutes,
    this.overtimeMinutes,
    this.status,
    this.isInProgress = false,
    this.workplace,
    this.type,
  });

  final DateTime date; // ngày (local, 00:00)
  final String? dayOfWeek;
  final List<ClockSession> sessions;
  final int? beWorkedMinutes; // workedMinutes BE trả
  final int? overtimeMinutes;
  final String? status;
  final bool isInProgress; // phiên đang mở (chưa clock out)
  final String? workplace;
  final String? type;

  /// Tổng phút tính theo LOCAL từ sessions: mỗi phiên = out - in; phiên đang
  /// mở thì tính tới hiện tại (giống cách BE tính elapsed cho in-progress).
  int get localWorkedMinutes {
    var mins = 0;
    for (final s in sessions) {
      final ci = s.clockIn;
      if (ci == null) continue;
      final co = s.clockOut ?? (isInProgress ? DateTime.now() : null);
      if (co != null && co.isAfter(ci)) mins += co.difference(ci).inMinutes;
    }
    return mins;
  }

  /// BE khớp local (lệch ≤ 1 phút cho sai số làm tròn)?
  bool get matches {
    final be = beWorkedMinutes;
    if (be == null) return sessions.isEmpty;
    return (be - localWorkedMinutes).abs() <= 1;
  }
}

/// Tình trạng hôm nay (để bật/mờ nút).
class TodayStatus {
  TodayStatus({
    required this.clockedIn,
    required this.clockedToday,
    this.rawClockedIn = false,
    this.completedToday = 0,
    this.clockInAt,
    this.clockOutAt,
    this.workedMinutes,
  });

  /// Đang trong ca mở BẮT ĐẦU HÔM NAY (đã lọc phiên treo qua đêm).
  final bool clockedIn;

  /// currentSession.status == CLOCKED_IN NGUYÊN BẢN từ BE (còn phiên mở bất kỳ,
  /// kể cả treo qua đêm). Dùng cho chế độ nút "theo BE".
  final bool rawClockedIn;

  /// Số phiên HOÀN TẤT (có cả clock in & out) trong NGÀY HÔM NAY — suy từ
  /// HISTORY của BE. Dùng để biết đã chạm giới hạn clock/ngày (độc lập với cờ
  /// local, nên mọi nền tảng — Android/Windows/widget — đồng nhất với web).
  final int completedToday;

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
  // Refresh token + sessionId lấy từ body đăng nhập (mobile nhận trong body).
  // Cho phép gia hạn access token mà KHÔNG cần nhập lại mã 2FA → giữ đăng nhập.
  String _refreshToken = '';
  String _sessionId = '';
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
    // Lưu refresh token + sessionId để tự gia hạn, không phải nhập 2FA lại.
    _refreshToken = str(map['refreshToken']) ?? _refreshToken;
    _sessionId = str(map['sessionId']) ?? _sessionId;
    tenantId = str(map['tenant']) ?? tenant?.id ?? tenantId;
    if (tenant != null) tenantName = tenant.name;
    await loadMe();
    await _save();
    return null;
  }

  /// Gia hạn access token bằng refresh token đã lưu — KHÔNG cần nhập mã 2FA.
  /// BE xoay vòng refresh token mỗi lần gọi nên phải lưu lại giá trị mới.
  /// Trả về true nếu gia hạn thành công.
  Future<bool> refreshAccessToken() async {
    if (_refreshToken.isEmpty) return false;
    try {
      final res = await http
          .post(
            _uri('/auth-api/refresh-access-token'),
            headers: _headers(auth: false),
            body: jsonEncode({
              'refreshToken': _refreshToken,
              if (_sessionId.isNotEmpty) 'sessionId': _sessionId,
            }),
          )
          .timeout(requestTimeout);
      debugPrint('[refresh] HTTP ${res.statusCode}');
      if (res.statusCode < 200 || res.statusCode >= 300) return false;
      final json = jsonDecode(res.body);
      final data = json is Map ? json['data'] : null;
      if (data is! Map) return false;
      final map = Map<String, dynamic>.from(data);
      final at = str(map['accessToken']);
      if (at == null || at.isEmpty) return false;
      accessToken = at;
      // Xoay vòng: lưu refresh token + sessionId mới nếu BE trả về.
      _refreshToken = str(map['refreshToken']) ?? _refreshToken;
      _sessionId = str(map['sessionId']) ?? _sessionId;
      if (str(map['tenant']) != null) tenantId = str(map['tenant'])!;
      await _save();
      return true;
    } catch (e) {
      debugPrint('[refresh] lỗi: $e');
      return false;
    }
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
    _refreshToken = str(m['refreshToken']) ?? '';
    _sessionId = str(m['sessionId']) ?? '';
    final hasRefresh = _refreshToken.isNotEmpty;
    if (!isLoggedIn && !hasRefresh && !hasSavedCredentials) return;
    try {
      if (isLoggedIn) {
        await loadMe();
      } else if (hasRefresh && await refreshAccessToken()) {
        await loadMe();
      } else {
        await quickLogin();
      }
    } catch (_) {
      // Token hỏng: thử gia hạn bằng refresh token (không cần 2FA); nếu vẫn
      // hỏng mới đăng nhập lại bằng mật khẩu; cuối cùng mới để trống.
      try {
        if (await refreshAccessToken()) {
          await loadMe();
        } else {
          await quickLogin();
        }
      } catch (_) {
        accessToken = '';
      }
    }
  }

  /// Đăng xuất: xoá phiên + thông tin đăng nhập khỏi bộ nhớ máy (cả token lẫn
  /// mật khẩu) để lần sau phải đăng nhập lại. Dùng chung Android/Windows/macOS.
  Future<void> logout() async {
    accessToken = '';
    email = '';
    _password = '';
    tenantId = '';
    tenantName = '';
    _refreshToken = '';
    _sessionId = '';
    me = null;
    _pendingEmail = '';
    _pendingPassword = '';
    _pendingTenant = null;
    await Store.delete(_key);
  }

  Future<void> _save() => Store.writeJson(_key, {
        'email': email,
        'password': _password,
        'tenantId': tenantId,
        'tenantName': tenantName,
        'accessToken': accessToken,
        'refreshToken': _refreshToken,
        'sessionId': _sessionId,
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
    if (res.statusCode == 401) {
      // Ưu tiên gia hạn bằng refresh token (không cần 2FA); nếu không được mới
      // đăng nhập lại bằng mật khẩu đã lưu.
      var renewed = await refreshAccessToken();
      if (!renewed && hasSavedCredentials) {
        try {
          await quickLogin();
          renewed = true;
        } catch (_) {}
      }
      if (renewed) res = await send();
    }
    debugPrint('[clock $action] HTTP ${res.statusCode} ${res.body}');
    return ClockResult(res.statusCode, utf8.decode(res.bodyBytes), decodeBody(res));
  }

  /// Clock OUT LẶP cho tới khi BE hết phiên mở (currentSession != CLOCKED_IN).
  /// Dùng cho chế độ 'closeAll' khi BE có nhiều phiên mở song song. Trả về kết
  /// quả lần OUT đầu tiên (để hiển thị) + số phiên đã đóng. Có trần lặp để an
  /// toàn. Lần OUT nào trả lỗi (không phải 2xx) → dừng.
  Future<({ClockResult first, int closed})> clockOutAll({
    double? lat,
    double? lng,
    String? workplace,
    String? type,
    Map<String, dynamic>? imageFileKey,
    int maxLoops = 30,
  }) async {
    ClockResult? first;
    var closed = 0;
    for (var i = 0; i < maxLoops; i++) {
      final r = await clock(
        action: 'OUT',
        lat: lat,
        lng: lng,
        workplace: workplace,
        type: type,
        imageFileKey: imageFileKey,
      );
      first ??= r;
      if (!r.ok) break; // hết phiên mở (BE trả lỗi) hoặc lỗi khác → dừng
      closed++;
      // Còn phiên mở nữa không?
      try {
        final st = await todaySummaryRaw();
        final cs = st['currentSession'];
        final status = (cs is Map ? cs['status'] : null)?.toString();
        if (status != 'CLOCKED_IN') break;
      } catch (_) {
        break;
      }
    }
    return (first: first!, closed: closed);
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
    if (res.statusCode == 401) {
      // Ưu tiên gia hạn bằng refresh token (không cần 2FA); nếu không được mới
      // đăng nhập lại bằng mật khẩu đã lưu.
      var renewed = await refreshAccessToken();
      if (!renewed && hasSavedCredentials) {
        try {
          await quickLogin();
          renewed = true;
        } catch (_) {}
      }
      if (renewed) res = await send();
    }
    final json = decodeOrThrow(res, service: 'Tình trạng hôm nay');
    final data = envelopeObject(json);
    final cur = data?['currentSession'];
    final status = cur is Map ? str(cur['status']) : null;
    final rawClockedIn = status == 'CLOCKED_IN';
    DateTime? openStartedAt;
    if (rawClockedIn && cur is Map) {
      final started = str(cur['startedAt'] ?? cur['clockInTime'] ?? cur['clockIn']);
      if (started != null) openStartedAt = DateTime.tryParse(started)?.toLocal();
    }
    // "Đang trong ca" cho UI chỉ tính khi ca ĐANG MỞ bắt đầu HÔM NAY. Phiên mở
    // từ hôm trước (qua đêm chưa đóng) làm BE vẫn báo CLOCKED_IN → sẽ khiến nút
    // kẹt ở "Clock Out" dù hôm nay đã ra. Lọc theo ngày của ca mở để tránh.
    final now0 = DateTime.now();
    final clockedIn = rawClockedIn &&
        openStartedAt != null &&
        openStartedAt.year == now0.year &&
        openStartedAt.month == now0.month &&
        openStartedAt.day == now0.day;
    final clockInAt = clockedIn ? openStartedAt : null;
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
        rawClockedIn: rawClockedIn,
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
    var completedToday = 0;
    try {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      // Dùng HISTORY THÔ để vừa lấy giờ vào/ra, vừa đếm phiên hoàn tất hôm nay.
      final recs =
          await historyRaw(today, today.add(const Duration(days: 1)));
      DateTime? firstIn, lastOut;
      for (final r in recs) {
        if (r.date.year != today.year ||
            r.date.month != today.month ||
            r.date.day != today.day) {
          continue;
        }
        for (final s in r.sessions) {
          final ci = s.clockIn;
          final co = s.clockOut;
          if (ci != null && (firstIn == null || ci.isBefore(firstIn))) {
            firstIn = ci;
          }
          if (co != null && (lastOut == null || co.isAfter(lastOut))) {
            lastOut = co;
          }
          // Phiên hoàn tất = có cả in & out.
          if (ci != null && co != null) completedToday++;
        }
      }
      if (firstIn != null) inAt = firstIn;
      if (lastOut != null) outAt = lastOut;
    } catch (_) {}
    return TodayStatus(
      clockedIn: sum.clockedIn,
      clockedToday: sum.clockedToday,
      rawClockedIn: sum.rawClockedIn,
      completedToday: completedToday,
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
    if (res.statusCode == 401) {
      // Ưu tiên gia hạn bằng refresh token (không cần 2FA); nếu không được mới
      // đăng nhập lại bằng mật khẩu đã lưu.
      var renewed = await refreshAccessToken();
      if (!renewed && hasSavedCredentials) {
        try {
          await quickLogin();
          renewed = true;
        } catch (_) {}
      }
      if (renewed) res = await send();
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

  /// Lịch sử THÔ: 1 bản ghi / 1 record BE (không gộp ngày), giữ nguyên
  /// workedMinutes/isInProgress/status BE trả — để đối chiếu với local.
  /// Dùng chung endpoint HISTORY như trang Lịch sử.
  Future<List<AttendanceRecord>> historyRaw(DateTime from, DateTime to) async {
    String d(DateTime x) =>
        '${x.year.toString().padLeft(4, '0')}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';
    Future<http.Response> send() => http
        .get(
            _uri('/time-api/attendances', {
              'type': 'HISTORY',
              'fromDate': d(from),
              'toDate': d(to),
              'limit': '200',
              'sort': 'desc',
            }),
            headers: _headers())
        .timeout(requestTimeout);
    var res = await send();
    if (res.statusCode == 401) {
      // Ưu tiên gia hạn bằng refresh token (không cần 2FA); nếu không được mới
      // đăng nhập lại bằng mật khẩu đã lưu.
      var renewed = await refreshAccessToken();
      if (!renewed && hasSavedCredentials) {
        try {
          await quickLogin();
          renewed = true;
        } catch (_) {}
      }
      if (renewed) res = await send();
    }
    final json = decodeOrThrow(res, service: 'Lịch sử (thô)');
    final data = envelopeObject(json);
    final rows = data?['rows'];
    final out = <AttendanceRecord>[];
    if (rows is List) {
      for (final r in rows.whereType<Map>()) {
        final dateStr = str(r['date']);
        if (dateStr == null) continue;
        final day = DateTime.tryParse(dateStr);
        if (day == null) continue;
        final sessions = <ClockSession>[];
        final ss = r['sessions'];
        if (ss is List) {
          for (final s in ss.whereType<Map>()) {
            final ci = str(s['clockIn']);
            final co = str(s['clockOut']);
            sessions.add(ClockSession(
              clockIn: ci != null ? DateTime.tryParse(ci)?.toLocal() : null,
              clockOut: co != null ? DateTime.tryParse(co)?.toLocal() : null,
            ));
          }
        }
        final wm = r['workedMinutes'];
        final om = r['overtimeMinutes'];
        out.add(AttendanceRecord(
          date: DateTime(day.year, day.month, day.day),
          dayOfWeek: str(r['dayOfWeek']),
          sessions: sessions,
          beWorkedMinutes: wm is num ? wm.toInt() : null,
          overtimeMinutes: om is num ? om.toInt() : null,
          status: str(r['status']),
          isInProgress: r['isInProgress'] == true,
          workplace: str(r['workplace']),
          type: str(r['type']),
        ));
      }
    }
    return out; // giữ nguyên thứ tự BE trả (desc theo ngày)
  }

  /// TODAY_SUMMARY THÔ: trả nguyên map data (currentSession/today/week) để
  /// hiện chẩn đoán (startedAt, status, workedMinutes...) trên trang Attendance.
  Future<Map<String, dynamic>> todaySummaryRaw() async {
    Future<http.Response> send() => http
        .get(_uri('/time-api/attendances', {'type': 'TODAY_SUMMARY'}),
            headers: _headers())
        .timeout(requestTimeout);
    var res = await send();
    if (res.statusCode == 401) {
      // Ưu tiên gia hạn bằng refresh token (không cần 2FA); nếu không được mới
      // đăng nhập lại bằng mật khẩu đã lưu.
      var renewed = await refreshAccessToken();
      if (!renewed && hasSavedCredentials) {
        try {
          await quickLogin();
          renewed = true;
        } catch (_) {}
      }
      if (renewed) res = await send();
    }
    final json = decodeOrThrow(res, service: 'Tình trạng hôm nay (thô)');
    final data = envelopeObject(json);
    return data == null
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(data);
  }
}
