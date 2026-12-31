import 'package:flutter/material.dart';

import 'store.dart';

/// Toạ độ mặc định (văn phòng) — nút "default" trên màn hình trả về giá trị này.
/// PIN campus "Ho Chi Minh 2" (Hoàng Việt) — office CÓ cấu hình geofence radius
/// trên tenant, nên clock OFFICE mới qua (Mitalab không có radius → bị 400).
const double kDefaultLat = 10.7974173;
const double kDefaultLng = 106.6599348;

/// Địa chỉ cố định hiện khi ở chế độ "Mặc định" (khỏi reverse-geocode lệch).
const String kDefaultAddress = 'Ho Chi Minh 2 — Hoàng Việt, Tân Bình';

/// Giới hạn số lần clock in+out mỗi ngày của BE (theo địa điểm). Dùng để suy ra
/// trạng thái "Đã clock hôm nay" TỪ DỮ LIỆU BE (đếm phiên hoàn tất), nên mọi
/// nền tảng (Android/Windows/widget) đồng nhất với web, không phụ thuộc cờ local.
const int kDailyClockLimit = 4;

/// Một địa điểm đã lưu để chọn nhanh ở nút "Mặc định" (tên + tenant + lat/long).
class SavedLocation {
  SavedLocation({
    required this.name,
    this.tenant = '',
    required this.lat,
    required this.lng,
  });
  String name;
  String tenant;
  double lat;
  double lng;

  Map<String, dynamic> toJson() =>
      {'name': name, 'tenant': tenant, 'lat': lat, 'lng': lng};

  static SavedLocation? fromJson(dynamic j) {
    if (j is! Map) return null;
    final lat = j['lat'], lng = j['lng'];
    if (lat is! num || lng is! num) return null;
    return SavedLocation(
      name: (j['name'] ?? '').toString(),
      tenant: (j['tenant'] ?? '').toString(),
      lat: lat.toDouble(),
      lng: lng.toDouble(),
    );
  }
}

/// Địa điểm DỰNG SẴN (không cho xoá) — 2 office thật lấy từ admin-api/campus.
/// HCM2 có radius (clock được); Mitalab không có radius (để test đối chiếu).
List<SavedLocation> kBuiltinLocations() => [
      SavedLocation(
          name: 'Ho Chi Minh 2 (Hoàng Việt)',
          lat: 10.7974173,
          lng: 106.6599348),
      SavedLocation(
          name: 'Mitalab, Ho Chi Minh (Cộng Hòa)',
          lat: 10.8029312,
          lng: 106.638081),
    ];

/// Địa điểm có khớp 1 built-in không (theo toạ độ) — built-in không cho xoá.
bool isBuiltinLocation(SavedLocation e) => kBuiltinLocations().any((b) =>
    (b.lat - e.lat).abs() < 1e-6 && (b.lng - e.lng).abs() < 1e-6);

/// Giờ-phút đơn giản (không gắn ngày).
class Hm {
  const Hm(this.hour, this.minute);
  final int hour;
  final int minute;

  int get asMinutes => hour * 60 + minute;

  TimeOfDay get tod => TimeOfDay(hour: hour, minute: minute);

  factory Hm.fromTod(TimeOfDay t) => Hm(t.hour, t.minute);

  String get label =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  Map<String, int> toJson() => {'h': hour, 'm': minute};

  factory Hm.fromJson(dynamic j, Hm fallback) {
    if (j is Map && j['h'] is int && j['m'] is int) {
      return Hm(j['h'] as int, j['m'] as int);
    }
    return fallback;
  }
}

/// Cấu hình auto / nhắc / khung giờ — chỉnh được trong Settings.
class AppSettings {
  static const _key = 'app_settings';

  // Khung giờ auto clock in / out (random trong khoảng này).
  Hm clockInStart = const Hm(9, 0);
  Hm clockInEnd = const Hm(9, 30);
  Hm clockOutStart = const Hm(17, 30);
  Hm clockOutEnd = const Hm(18, 0);

  // Nhắc (local notification) đúng giờ.
  bool notifyEnabled = false;
  Hm notifyInAt = const Hm(9, 0);
  Hm notifyOutAt = const Hm(17, 30);

  // Tự chấm công mỗi ngày (T2–T6).
  bool autoEnabled = false;

  // Params dùng cho auto/hôm nay.
  String workplace = 'OFFICE';
  String type = 'KIOSK';
  double lat = kDefaultLat;
  double lng = kDefaultLng;

  // Ảnh chân dung đã chọn — giữ qua các ngày đến khi bấm X.
  Map<String, dynamic>? imageFileKey;
  String? imageName;
  String? imageLocalPath;

  // Ngày (yyyy-MM-dd) đã hết lượt clock (BE trả giới hạn) — khóa nút hôm đó.
  String clockLimitDate = '';

  // Chế độ nút Clock (chọn trong trang Attendance) — để test các cách xử lý
  // khi BE có nhiều phiên mở song song:
  //  - 'be'       : nút theo đúng currentSession BE (còn phiên mở → Clock Out).
  //  - 'today'    : nút theo phiên MỞ bắt đầu hôm nay (lọc phiên treo qua đêm).
  //  - 'closeAll' : Clock Out lặp tới khi BE hết phiên mở (dọn sạch 1 lần bấm).
  String clockButtonMode = 'today';

  // Địa điểm NGƯỜI DÙNG tự thêm (built-in luôn hiện sẵn, không lưu ở đây).
  List<SavedLocation> savedLocations = [];

  Map<String, dynamic> toJson() => {
        'clockInStart': clockInStart.toJson(),
        'clockInEnd': clockInEnd.toJson(),
        'clockOutStart': clockOutStart.toJson(),
        'clockOutEnd': clockOutEnd.toJson(),
        'notifyEnabled': notifyEnabled,
        'notifyInAt': notifyInAt.toJson(),
        'notifyOutAt': notifyOutAt.toJson(),
        'autoEnabled': autoEnabled,
        'workplace': workplace,
        'type': type,
        'lat': lat,
        'lng': lng,
        'imageFileKey': imageFileKey,
        'imageName': imageName,
        'imageLocalPath': imageLocalPath,
        'clockLimitDate': clockLimitDate,
        'clockButtonMode': clockButtonMode,
        'savedLocations': savedLocations.map((e) => e.toJson()).toList(),
      };

  void _apply(Map<String, dynamic> m) {
    clockInStart = Hm.fromJson(m['clockInStart'], clockInStart);
    clockInEnd = Hm.fromJson(m['clockInEnd'], clockInEnd);
    clockOutStart = Hm.fromJson(m['clockOutStart'], clockOutStart);
    clockOutEnd = Hm.fromJson(m['clockOutEnd'], clockOutEnd);
    notifyEnabled = m['notifyEnabled'] == true;
    notifyInAt = Hm.fromJson(m['notifyInAt'], notifyInAt);
    notifyOutAt = Hm.fromJson(m['notifyOutAt'], notifyOutAt);
    autoEnabled = m['autoEnabled'] == true;
    workplace = (m['workplace'] as String?) ?? workplace;
    type = (m['type'] as String?) ?? type;
    if (m['lat'] is num) lat = (m['lat'] as num).toDouble();
    if (m['lng'] is num) lng = (m['lng'] as num).toDouble();
    imageFileKey = (m['imageFileKey'] as Map?)?.cast<String, dynamic>();
    imageName = m['imageName'] as String?;
    imageLocalPath = m['imageLocalPath'] as String?;
    clockLimitDate = (m['clockLimitDate'] as String?) ?? '';
    final mode = m['clockButtonMode'] as String?;
    if (mode == 'be' || mode == 'today' || mode == 'closeAll') {
      clockButtonMode = mode!;
    }
    final locs = m['savedLocations'];
    if (locs is List) {
      final parsed =
          locs.map(SavedLocation.fromJson).whereType<SavedLocation>().toList();
      // Built-in luôn hiện sẵn → bỏ khỏi danh sách tự-thêm nếu trùng (tránh
      // nhân đôi / tránh "xoá được built-in" do bản cũ từng lưu chúng vào đây).
      savedLocations = parsed.where((e) => !isBuiltinLocation(e)).toList();
    }
  }

  Future<void> load() async {
    final m = await Store.readJson(_key);
    if (m.isNotEmpty) _apply(m);
  }

  Future<void> save() => Store.writeJson(_key, toJson());
}
