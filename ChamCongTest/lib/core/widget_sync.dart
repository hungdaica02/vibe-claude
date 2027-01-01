import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:home_widget/home_widget.dart';

import 'bg_log.dart';
import 'blazeup_api.dart';
import 'settings.dart';

/// Tên AppWidgetProvider phía Android.
const String _kAndroidWidget = 'ClockWidgetProvider';

String _hhmm(DateTime? x) => x == null
    ? ''
    : '${x.hour.toString().padLeft(2, '0')}:${x.minute.toString().padLeft(2, '0')}';

String _todayStr() {
  final n = DateTime.now();
  return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
}

/// Có phải lỗi "đã chạm giới hạn clock trong ngày" không.
bool isDailyLimit(ClockResult r) {
  if (r.ok) return false;
  final msg = '${r.summary} ${r.rawBody}'.toLowerCase();
  return msg.contains('daily limit') ||
      msg.contains('clocked in and out') ||
      msg.contains('limit for your location');
}

/// Ghi trạng thái hôm nay xuống widget rồi yêu cầu Android vẽ lại.
/// BE cho clock nhiều lần/ngày (có giới hạn theo địa điểm) nên:
///  - đang trong ca            → nút Clock Out bật
///  - ngoài ca, còn lượt       → nút Clock In bật (+ Clock Out mờ)
///  - hết lượt trong ngày      → 1 nút xám "Đã clock hôm nay" (disable)
/// Kèm 3 label: giờ clock in, giờ clock out, tổng giờ làm hôm nay.
Future<void> syncClockWidget(
  TodayStatus? today, {
  bool busy = false,
}) async {
  try {
    final limitDate =
        await HomeWidget.getWidgetData<String>('clock_limit_date');
    // ƯU TIÊN DATA BE: có data hôm nay → chỉ xét BE (phiên hoàn tất ≥ giới hạn),
    // bỏ qua cờ local (tránh dính trạng thái tài khoản/ngày cũ). Chỉ khi CHƯA có
    // data BE (offline / chưa tải) mới tạm dùng cờ local.
    final limitReached = today != null
        ? today.completedToday >= kDailyClockLimit
        : limitDate == _todayStr();

    // Widget ngoài LUÔN dùng chế độ "Today": chỉ tính phiên mở bắt đầu hôm nay
    // (lọc phiên treo qua đêm). Bộ chọn chế độ be/closeAll chỉ áp cho app.
    final clockedIn = today?.clockedIn ?? false;
    // Mốc ngày của dữ liệu clock — để widget (Kotlin) tự biết dữ liệu đã cũ khi
    // sang ngày mới (app bị kill, không kịp sync) → vẽ lại trạng thái ngày mới.
    await HomeWidget.saveWidgetData<String>('clock_data_day', _todayStr());
    await HomeWidget.saveWidgetData<String>(
        'clock_status', clockedIn ? 'in' : 'none');
    await HomeWidget.saveWidgetData<bool>('clock_limit', limitReached);
    await HomeWidget.saveWidgetData<String>(
        'clock_in_time', _hhmm(today?.clockInAt));
    await HomeWidget.saveWidgetData<String>(
        'clock_out_time', _hhmm(today?.clockOutAt));
    // Tổng giờ làm HÔM NAY = từ giờ vào đầu tiên tới giờ ra cuối (nếu đã ra)
    // hoặc tới hiện tại (nếu đang trong ca). Tính theo giờ vào/ra của NGÀY HÔM
    // NAY (lịch sử) nên không bị cộng nhầm phiên mở từ hôm trước. Widget
    // (Kotlin) tự cộng phần đang chạy theo đồng hồ máy mỗi lần vẽ lại.
    int closedMin = 0;
    int openSince = 0;
    final inAt = today?.clockInAt; // giờ vào đầu tiên hôm nay
    final outAt = today?.clockOutAt; // giờ ra cuối hôm nay
    if (inAt != null) {
      if (clockedIn) {
        openSince = inAt.millisecondsSinceEpoch; // đang trong ca → chạy tiếp
      } else if (outAt != null && outAt.isAfter(inAt)) {
        closedMin = outAt.difference(inAt).inMinutes; // đã ra → cố định
      }
    }
    await HomeWidget.saveWidgetData<String>('clock_closed_min', '$closedMin');
    await HomeWidget.saveWidgetData<String>('clock_open_since', '$openSince');
    // Giá trị TỔNG do API trả (workedMinutes) để đối chiếu cạnh giá trị máy.
    await HomeWidget.saveWidgetData<String>(
        'clock_api_min', '${today?.workedMinutes ?? 0}');
    await HomeWidget.saveWidgetData<bool>('clock_busy', busy);
    await HomeWidget.updateWidget(androidName: _kAndroidWidget);
  } catch (e) {
    debugPrint('[widget] sync lỗi: $e');
  }
}

/// Chỉ bật/tắt cờ "đang xử lý" trên widget.
Future<void> _setWidgetBusy(bool busy) async {
  try {
    await HomeWidget.saveWidgetData<bool>('clock_busy', busy);
    await HomeWidget.updateWidget(androidName: _kAndroidWidget);
  } catch (_) {}
}

/// Đánh dấu đã hết lượt clock trong ngày (hôm nay) — cho cả widget và app.
Future<void> markClockLimitReached([AppSettings? s]) async {
  try {
    await HomeWidget.saveWidgetData<String>('clock_limit_date', _todayStr());
  } catch (_) {}
  if (s != null) {
    s.clockLimitDate = _todayStr();
    try {
      await s.save();
    } catch (_) {}
  }
}

/// yyyy-MM-dd hôm nay (dùng để so với clockLimitDate đã lưu).
String todayKey() => _todayStr();

/// Xoá sạch dữ liệu widget khi ĐĂNG XUẤT (tránh widget hiển thị giờ/trạng thái
/// của tài khoản trước). Reset nút về "Clock In", nhãn giờ trống, bỏ cờ hết lượt.
Future<void> resetClockWidget() async {
  try {
    await HomeWidget.saveWidgetData<String>('clock_status', 'none');
    await HomeWidget.saveWidgetData<bool>('clock_limit', false);
    await HomeWidget.saveWidgetData<String>('clock_limit_date', '');
    await HomeWidget.saveWidgetData<String>('clock_in_time', '');
    await HomeWidget.saveWidgetData<String>('clock_out_time', '');
    await HomeWidget.saveWidgetData<String>('clock_closed_min', '0');
    await HomeWidget.saveWidgetData<String>('clock_open_since', '0');
    await HomeWidget.saveWidgetData<String>('clock_api_min', '0');
    await HomeWidget.saveWidgetData<bool>('clock_busy', false);
    await HomeWidget.saveWidgetData<String>('cal_all', '{}');
    await HomeWidget.updateWidget(androidName: _kAndroidWidget);
  } catch (_) {}
}

String _dkey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Ký tự trạng thái từ 1 bản ghi thực tế (không xét cuối tuần/tương lai —
/// phần đó Kotlin tự quyết khi vẽ lưới).
String _statusCharRaw(DayAttendance d) {
  switch (d.status) {
    case 'done':
      return 'D';
    case 'missingOut':
      return 'O';
    case 'missingIn':
      return 'I';
    default:
      return 'B';
  }
}

/// Đồng bộ dữ liệu lịch xuống widget: chỉ lưu MỘT map rộng (ngày→trạng thái)
/// + ngày hôm nay. Kotlin tự tính lưới tuần/tháng, chọn ngày, điều hướng
/// offline (không spawn isolate Dart mỗi lần bấm → không treo).
/// Vẫn dùng chung API `history` như trang Lịch sử trong app (1:1).
Future<void> syncCalendarData(BlazeupApi api) async {
  try {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    // Vùng đủ rộng để điều hướng vài tháng mà không cần gọi lại BE mỗi lần.
    final from = today.subtract(const Duration(days: 100));
    final to = today.add(const Duration(days: 40));
    final list = await api.history(from, to);
    final map = <String, dynamic>{};
    for (final d in list) {
      map[_dkey(d.date)] = {
        's': _statusCharRaw(d),
        'ci': d.clockIn != null ? _hhmm(d.clockIn) : '',
        'co': d.clockOut != null ? _hhmm(d.clockOut) : '',
      };
    }
    await HomeWidget.saveWidgetData<String>('cal_all', jsonEncode(map));
    await HomeWidget.saveWidgetData<String>('cal_today', _dkey(today));
    await HomeWidget.updateWidget(androidName: _kAndroidWidget);
  } catch (e) {
    debugPrint('[widget] cal lỗi: $e');
  }
}

/// Callback chạy ở isolate nền khi bấm nút trên widget.
/// URI dạng: chamcong://clock?action=IN|OUT
@pragma('vm:entry-point')
Future<void> clockWidgetBackground(Uri? uri) async {
  if (uri == null) return;

  // Chọn ngày / điều hướng tuần-tháng / nút Hôm nay nay xử lý hẳn trong
  // Kotlin (offline, không spawn isolate) nên không còn ở đây.

  // Làm mới trạng thái + lịch widget từ BE (không mở app).
  // Dùng khi widget vừa được thêm hoặc theo alarm định kỳ.
  if (uri.host == 'refresh') {
    try {
      final api = BlazeupApi();
      await api.restore();
      if (!api.isLoggedIn) {
        // Nhả cờ loading của nút refresh rồi vẽ lại để ↻ trở lại.
        await HomeWidget.saveWidgetData<bool>('refresh_busy', false);
        await HomeWidget.updateWidget(androidName: _kAndroidWidget);
        return;
      }
      TodayStatus? today;
      try {
        today = await api.todayStatusFull();
      } catch (_) {}
      // Nhả cờ loading trước khi vẽ lại (syncClockWidget sẽ updateWidget).
      await HomeWidget.saveWidgetData<bool>('refresh_busy', false);
      await syncClockWidget(today, busy: false);
      await syncCalendarData(api);
    } catch (e) {
      debugPrint('[widget] refresh lỗi: $e');
      try {
        await HomeWidget.saveWidgetData<bool>('refresh_busy', false);
        await HomeWidget.updateWidget(androidName: _kAndroidWidget);
      } catch (_) {}
    }
    return;
  }

  final action = uri.queryParameters['action'];
  if (action != 'IN' && action != 'OUT') return;

  await _setWidgetBusy(true);
  try {
    final api = BlazeupApi();
    await api.restore();
    if (!api.isLoggedIn) return; // finally sẽ nhả busy

    final s = AppSettings();
    await s.load();

    // Widget ngoài LUÔN gọi 1 lần clock (chế độ Today), không làm closeAll.
    final r = await api.clock(
      action: action!,
      lat: s.lat,
      lng: s.lng,
      workplace: s.workplace,
      type: s.type,
      imageFileKey: s.imageFileKey,
    );
    if (isDailyLimit(r)) await markClockLimitReached(s);

    // NGAY khi clock trả về: cập nhật trạng thái optimistic + nhả busy + vẽ lại
    // LUÔN. Isolate nền (vivo) có thể bị kill ngay sau đó, nên phải phản ánh
    // kết quả + bỏ "Đang gửi" ở bước này, KHÔNG chờ todayStatusFull phía sau.
    if (r.ok) {
      await HomeWidget.saveWidgetData<String>('clock_data_day', _todayStr());
      await HomeWidget.saveWidgetData<String>(
          'clock_status', action == 'IN' ? 'in' : 'none');
    }
    await HomeWidget.saveWidgetData<bool>('clock_busy', false);
    await HomeWidget.updateWidget(androidName: _kAndroidWidget);

    // bgLog (ghi file) để sau cùng — path_provider trên isolate nền có thể chậm,
    // không để nó chặn việc nhả busy ở trên.
    await bgLog(
        'WIDGET nút $action → API clock: ok=${r.ok} code=${r.statusCode} "${r.summary}"');

    // Best-effort: lấy trạng thái thật + lịch (isolate còn sống thì cập nhật nốt).
    TodayStatus? today;
    try {
      today = await api.todayStatusFull();
    } catch (_) {}
    await syncClockWidget(today, busy: false);
    await syncCalendarData(api); // cập nhật lịch tuần/tháng trên widget
  } catch (e) {
    debugPrint('[widget] clock nền lỗi: $e');
  } finally {
    // Dù thành công / lỗi / return sớm — LUÔN nhả cờ "đang gửi".
    await _setWidgetBusy(false);
  }
}
