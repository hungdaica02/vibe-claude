import 'package:flutter/material.dart';

import 'store.dart';

/// Toạ độ mặc định (văn phòng) — nút "default" trên màn hình trả về giá trị này.
/// Mitalab Tower, đường Cộng Hòa (Tân Bình).
const double kDefaultLat = 10.8027956;
const double kDefaultLng = 106.6383091;

/// Địa chỉ cố định hiện khi ở chế độ "Mặc định" (khỏi reverse-geocode lệch).
const String kDefaultAddress = 'Mitalab Tower, Cộng Hòa, Tân Bình';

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
  }

  Future<void> load() async {
    final m = await Store.readJson(_key);
    if (m.isNotEmpty) _apply(m);
  }

  Future<void> save() => Store.writeJson(_key, toJson());
}
