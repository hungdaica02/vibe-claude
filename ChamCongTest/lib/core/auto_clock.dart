import 'dart:math';

import 'package:flutter/foundation.dart';

import 'blazeup_api.dart';
import 'settings.dart';
import 'store.dart';

/// Tự chấm công: chạy khi app mở (foreground + catch-up khi vừa mở).
///
/// Giới hạn: trên máy bị kill nền mạnh (vd vivo) không clock được khi app
/// đóng — khi đó mở app sẽ bù (catch-up) ngay. Dùng trạng thái server
/// (todaySummary) để không chấm trùng.
class AutoClock {
  AutoClock._();
  static final AutoClock instance = AutoClock._();

  static const _key = 'auto_clock_state';
  final _rand = Random();

  String _dayKey = '';
  int _inTargetMin = 0;
  int _outTargetMin = 0;
  String _inDoneDay = '';
  String _outDoneDay = '';

  final List<String> log = [];
  bool _busy = false;

  Future<void> load() async {
    final m = await Store.readJson(_key);
    _dayKey = (m['dayKey'] as String?) ?? '';
    _inTargetMin = (m['inTargetMin'] as num?)?.toInt() ?? 0;
    _outTargetMin = (m['outTargetMin'] as num?)?.toInt() ?? 0;
    _inDoneDay = (m['inDoneDay'] as String?) ?? '';
    _outDoneDay = (m['outDoneDay'] as String?) ?? '';
  }

  Future<void> _save() => Store.writeJson(_key, {
        'dayKey': _dayKey,
        'inTargetMin': _inTargetMin,
        'outTargetMin': _outTargetMin,
        'inDoneDay': _inDoneDay,
        'outDoneDay': _outDoneDay,
      });

  /// Xoá sạch trạng thái auto-clock (dùng khi logout để không dính
  /// "đã auto-clock hôm nay" của tài khoản trước).
  Future<void> reset() async {
    _dayKey = '';
    _inTargetMin = 0;
    _outTargetMin = 0;
    _inDoneDay = '';
    _outDoneDay = '';
    log.clear();
    await Store.delete(_key);
  }

  String _keyOf(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  int _randIn(Hm a, Hm b) {
    final lo = a.asMinutes, hi = b.asMinutes;
    if (hi <= lo) return lo;
    return lo + _rand.nextInt(hi - lo + 1);
  }

  /// Random trong khung [a,b] nhưng tránh trùng [avoid] (giờ ngày hôm trước)
  /// để mỗi ngày một mốc khác nhau. Nếu khung chỉ 1 phút thì đành giữ nguyên.
  int _randDistinct(Hm a, Hm b, int avoid) {
    final lo = a.asMinutes, hi = b.asMinutes;
    if (hi <= lo) return lo;
    var v = _randIn(a, b);
    var tries = 0;
    while (v == avoid && tries < 8) {
      v = _randIn(a, b);
      tries++;
    }
    return v;
  }

  Future<void> _ensureDay(DateTime now, AppSettings s) async {
    final k = _keyOf(now);
    if (k == _dayKey) return;
    _dayKey = k;
    // Random mỗi ngày, tránh trùng mốc của ngày trước.
    _inTargetMin = _randDistinct(s.clockInStart, s.clockInEnd, _inTargetMin);
    _outTargetMin = _randDistinct(s.clockOutStart, s.clockOutEnd, _outTargetMin);
    await _save();
  }

  void _addLog(String m) {
    final now = DateTime.now();
    log.insert(0,
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')} $m');
    if (log.length > 30) log.removeLast();
  }

  /// [todayMode] = true: chạy cho hôm nay bất kể thứ (nút "Hôm nay").
  /// Trả về true nếu có thực hiện clock (để UI refresh).
  Future<bool> tick(
    BlazeupApi api,
    AppSettings s, {
    bool todayMode = false,
    void Function()? onChange,
  }) async {
    if (_busy) return false;
    if (!todayMode && !s.autoEnabled) return false;
    final now = DateTime.now();
    final isWeekday =
        now.weekday >= DateTime.monday && now.weekday <= DateTime.friday;
    if (!todayMode && !isWeekday) return false;
    // Nút Hôm nay vẫn chỉ cho ngày làm việc theo yêu cầu auto; nhưng vì là
    // hành động thủ công cho "hôm nay", cho phép mọi ngày.

    _busy = true;
    var changed = false;
    try {
      await _ensureDay(now, s);
      final nowMin = now.hour * 60 + now.minute;
      final dueIn = nowMin >= _inTargetMin && _inDoneDay != _dayKey;
      final dueOut = nowMin >= _outTargetMin && _outDoneDay != _dayKey;
      if (!dueIn && !dueOut) return false;

      TodayStatus? st;
      try {
        st = await api.todaySummary();
      } catch (e) {
        _addLog('auto: lỗi đọc tình trạng: $e');
        return false;
      }

      if (dueIn) {
        if (st.clockedToday) {
          _inDoneDay = _dayKey;
          await _save();
        } else {
          final r = await api.clock(
            action: 'IN',
            lat: s.lat,
            lng: s.lng,
            workplace: s.workplace,
            type: s.type,
          );
          if (r.ok) {
            _inDoneDay = _dayKey;
            await _save();
            _addLog('auto clock IN ✓');
            changed = true;
            st = await api.todaySummary();
          } else {
            _addLog('auto clock IN ✗ ${r.statusCode}: ${r.summary}');
          }
        }
      }

      if (dueOut) {
        if (!st.clockedIn) {
          // Không trong ca → coi như đã out (hoặc chưa in). Đánh dấu xong.
          if (st.clockedToday) {
            _outDoneDay = _dayKey;
            await _save();
          }
        } else {
          final r = await api.clock(
            action: 'OUT',
            lat: s.lat,
            lng: s.lng,
            workplace: s.workplace,
            type: s.type,
          );
          if (r.ok) {
            _outDoneDay = _dayKey;
            await _save();
            _addLog('auto clock OUT ✓');
            changed = true;
          } else {
            _addLog('auto clock OUT ✗ ${r.statusCode}: ${r.summary}');
          }
        }
      }
    } catch (e) {
      debugPrint('[auto] $e');
    } finally {
      _busy = false;
      if (changed) onChange?.call();
    }
    return changed;
  }
}
