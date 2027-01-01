import 'dart:async';

import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import '../core/app_state.dart';
import '../core/auto_clock.dart';
import '../core/blazeup_api.dart';
import '../core/settings.dart';
import '../core/widget_sync.dart';
import 'home_page.dart';

/// Bản desktop (Windows/macOS): mở app = cửa sổ NHỎ GỌN hiện giao diện
/// widget small, có nút [ ] chọn 4 view (nhỏ / tuần / tháng / đầy đủ-mobile).
/// Code/flow/API dùng CHUNG với bản mobile (BlazeupApi, AutoClock, settings).
enum DeskView { small, week, month, full }

// Chiều cao đã giảm để luôn vừa màn hình (title bar không bị đẩy khỏi màn,
// nhờ vậy kéo/thu nhỏ cửa sổ bình thường). Nội dung full cuộn được.
const Map<DeskView, Size> _sizes = {
  DeskView.small: Size(300, 230),
  DeskView.week: Size(400, 380),
  DeskView.month: Size(440, 560),
  DeskView.full: Size(460, 700),
};

const Map<DeskView, String> _viewLabel = {
  DeskView.small: 'Widget nhỏ',
  DeskView.week: 'Widget vừa – tuần',
  DeskView.month: 'Widget lớn – tháng',
  DeskView.full: 'Đầy đủ – mobile',
};

// Màu trạng thái (khớp widget Android).
const _cGreen = Color(0xFF2E9E4F); // đủ
const _cOrange = Color(0xFFF57C00); // thiếu out
const _cYellow = Color(0xFFF9A825); // thiếu in
const _cRed = Color(0xFFE53935); // thiếu cả 2
const _cGray = Color(0xFF90A4AE); // cuối tuần / tương lai
const _cOutside = Color(0xFFB0BEC5);
const _cTodayFill = Color(0xFFC8E6C9);
const _cTodayText = Color(0xFF1B5E20);
const _cSelBorder = Color(0xFF0D47A1);

class DesktopShell extends StatefulWidget {
  const DesktopShell({super.key, required this.state});
  final AppState state;

  @override
  State<DesktopShell> createState() => _DesktopShellState();
}

class _DesktopShellState extends State<DesktopShell> with WindowListener {
  BlazeupApi get api => widget.state.blazeup;
  AppSettings get s => widget.state.settings;

  DeskView _view = DeskView.small;
  TodayStatus? _today;
  final Map<String, DayAttendance> _cal = {};
  late DateTime _selected = _todayDate();
  bool _busy = false;

  late Timer _ticker;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    // Mở app = widget nhỏ.
    WidgetsBinding.instance.addPostFrameCallback((_) => _applyView(DeskView.small));
    _refresh();
    _runAuto();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      final now = DateTime.now();
      final minuteChanged = now.minute != _now.minute || now.hour != _now.hour;
      setState(() => _now = now);
      if (minuteChanged) _runAuto();
    });
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    _ticker.cancel();
    super.dispose();
  }

  @override
  void onWindowFocus() => _refresh(); // quay lại cửa sổ → làm mới (như resume).

  DateTime _todayDate() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  String _dkey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _applyView(DeskView v) async {
    setState(() => _view = v);
    try {
      await windowManager.setSize(_sizes[v]!);
      await windowManager.setTitle('Chấm Công — ${_viewLabel[v]}');
      await windowManager.center();
    } catch (_) {}
  }

  Future<void> _runAuto() async {
    final changed = await AutoClock.instance.tick(api, s, onChange: () {});
    if (changed && mounted) _refresh();
  }

  Future<void> _refresh() async {
    try {
      debugPrint('[desktop] refresh: loggedIn=${api.isLoggedIn} '
          'hasCreds=${api.hasSavedCredentials}');
      final st = await api.todayStatusFull();
      final today = _todayDate();
      final list = await api.history(
          today.subtract(const Duration(days: 100)),
          today.add(const Duration(days: 40)));
      debugPrint('[desktop] refresh OK: completedToday=${st.completedToday} '
          'clockedIn=${st.clockedIn} calDays=${list.length}');
      if (!mounted) return;
      setState(() {
        _today = st;
        _cal
          ..clear()
          ..addEntries(list.map((d) => MapEntry(_dkey(d.date), d)));
      });
    } catch (e) {
      debugPrint('[desktop] refresh LỖI: $e');
    }
  }

  // ƯU TIÊN DATA BE: có data hôm nay → chỉ xét BE (phiên hoàn tất ≥ giới hạn),
  // bỏ cờ local (tránh dính trạng thái tài khoản/ngày trước). Chưa có data → tạm
  // dùng cờ local.
  bool get _limitReached => _today != null
      ? _today!.completedToday >= kDailyClockLimit
      : s.clockLimitDate == todayKey();

  Future<void> _clock(String action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      ClockResult r;
      if (action == 'OUT' && s.clockButtonMode == 'closeAll') {
        final res = await api.clockOutAll(
          lat: s.lat,
          lng: s.lng,
          workplace: s.workplace,
          type: s.type,
          imageFileKey: s.imageFileKey,
        );
        r = res.first;
      } else {
        r = await api.clock(
          action: action,
          lat: s.lat,
          lng: s.lng,
          workplace: s.workplace,
          type: s.type,
          imageFileKey: s.imageFileKey,
        );
      }
      if (isDailyLimit(r)) await markClockLimitReached(s);
      if (!r.ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${r.statusCode}: ${r.summary}')),
        );
      }
      await _refresh();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // View đầy đủ = nguyên trang mobile, nút chọn view nằm TRONG AppBar
    // (không nổi đè lên icon Lịch sử/Cài đặt).
    if (_view == DeskView.full) {
      return HomePage(state: widget.state, extraActions: [_viewMenu()]);
    }
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _header(),
              const SizedBox(height: 10),
              Expanded(child: _viewBody()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header() {
    final today = _todayDate();
    final d =
        '${today.day.toString().padLeft(2, '0')}/${today.month.toString().padLeft(2, '0')}/${today.year}';
    return Row(
      children: [
        Expanded(
          child: Text('Chấm công ngày $d',
              style: const TextStyle(
                  fontWeight: FontWeight.bold, color: _cSelBorder, fontSize: 14)),
        ),
        _viewMenu(),
      ],
    );
  }

  Widget _viewMenu() {
    return PopupMenuButton<DeskView>(
      tooltip: 'Chọn giao diện',
      icon: const Icon(Icons.crop_square, size: 20),
      onSelected: _applyView,
      itemBuilder: (_) => DeskView.values
          .map((v) => PopupMenuItem(
                value: v,
                child: Row(
                  children: [
                    Icon(v == _view ? Icons.check : Icons.chevron_right, size: 18),
                    const SizedBox(width: 8),
                    Text(_viewLabel[v]!),
                  ],
                ),
              ))
          .toList(),
    );
  }

  Widget _viewBody() {
    switch (_view) {
      case DeskView.small:
        return _smallView();
      case DeskView.week:
        return _calendarView(month: false);
      case DeskView.month:
        return _calendarView(month: true);
      case DeskView.full:
        return const SizedBox();
    }
  }

  // ---------- View: widget nhỏ ----------
  Widget _smallView() {
    final t = _today;
    final inT = _hhmm(t?.clockInAt);
    final outT = _hhmm(t?.clockOutAt);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _clockButton(),
        const SizedBox(height: 14),
        Text('In ${inT.isEmpty ? '--:--' : inT}',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Text('Out ${outT.isEmpty ? '--:--' : outT}',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        _totalLabel(),
      ],
    );
  }

  /// Nhãn "Tổng: {local} - {API}" — local in đậm + to hơn, API font thường.
  /// Local = giờ vào đầu tiên → giờ ra cuối (hoặc tới hiện tại nếu đang trong
  /// ca); API = workedMinutes BE trả. Dùng chung cho cả 3 view.
  Widget _totalLabel() {
    final t = _today;
    if (t == null) return const SizedBox.shrink();
    final inAt = t.clockInAt;
    final outAt = t.clockOutAt;
    int localMin = 0;
    if (inAt != null) {
      if (t.clockedIn) {
        localMin = _now.difference(inAt).inMinutes; // đang trong ca → chạy tiếp
      } else if (outAt != null && outAt.isAfter(inAt)) {
        localMin = outAt.difference(inAt).inMinutes; // đã ra → cố định
      }
    }
    final apiMin = t.workedMinutes ?? 0;
    if (localMin <= 0 && apiMin <= 0) return const SizedBox.shrink();
    final localFmt = _worked(localMin);
    final apiFmt = _worked(apiMin);
    return RichText(
      textAlign: TextAlign.center,
      text: TextSpan(
        style: const TextStyle(color: Colors.black54, fontSize: 13),
        children: [
          const TextSpan(text: 'Tổng: '),
          TextSpan(
            text: localFmt.isEmpty ? '0m' : localFmt,
            style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: Colors.black87),
          ),
          TextSpan(text: ' - ${apiFmt.isEmpty ? '0m' : apiFmt}'),
        ],
      ),
    );
  }

  Widget _clockButton() {
    if (_limitReached) {
      return FilledButton.tonal(
        onPressed: null,
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46)),
        child: const Text('Đã clock hôm nay'),
      );
    }
    final clockedIn = s.clockButtonMode == 'today'
        ? (_today?.clockedIn ?? false)
        : (_today?.rawClockedIn ?? false);
    final action = clockedIn ? 'OUT' : 'IN';
    return FilledButton(
      onPressed: _busy ? null : () => _clock(action),
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(46),
        backgroundColor: clockedIn ? _cOrange : _cGreen,
      ),
      child: Text(_busy ? '...' : (clockedIn ? 'Clock Out' : 'Clock In'),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
    );
  }

  // ---------- View: lịch tuần / tháng ----------
  Widget _calendarView({required bool month}) {
    final today = _todayDate();
    final cells = month ? _monthCells(today) : _weekCells(today);
    final label = month
        ? 'Tháng ${today.month}/${today.year}'
        : _weekLabel(cells);
    const dows = ['CN', 'T2', 'T3', 'T4', 'T5', 'T6', 'T7'];
    return Column(
      children: [
        _clockButton(),
        const SizedBox(height: 6),
        _totalLabel(),
        const SizedBox(height: 8),
        Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Row(
          children: dows
              .map((e) => Expanded(
                  child: Center(
                      child: Text(e,
                          style: const TextStyle(
                              fontSize: 11, color: Colors.black54)))))
              .toList(),
        ),
        const SizedBox(height: 2),
        Expanded(
          child: GridView.count(
            crossAxisCount: 7,
            physics: const NeverScrollableScrollPhysics(),
            children: cells.map(_dayCell).toList(),
          ),
        ),
        const SizedBox(height: 6),
        _detail(),
      ],
    );
  }

  Widget _dayCell(_Cell c) {
    // Ô thuộc tháng khác (dòng chung 2 tháng): để TRỐNG hẳn để khỏi nhầm.
    if (c.outside) return const SizedBox.shrink();
    final today = _todayDate();
    final isToday = !c.outside && _sameDay(c.date, today);
    final isSel = _sameDay(c.date, _selected);
    final sc = _statusOf(c);
    final textColor = c.outside
        ? _cOutside
        : isToday
            ? _cTodayText
            : _statusColor(sc);
    BoxDecoration? deco;
    if (isToday) {
      deco = const BoxDecoration(color: _cTodayFill, shape: BoxShape.circle);
    } else if (isSel) {
      deco = BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: _cSelBorder, width: 2),
      );
    }
    return GestureDetector(
      onTap: c.outside ? null : () => setState(() => _selected = c.date),
      child: Center(
        child: Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: deco,
          child: Text('${c.date.day}',
              style: TextStyle(
                  color: textColor,
                  fontWeight: isToday ? FontWeight.bold : FontWeight.w500)),
        ),
      ),
    );
  }

  Widget _detail() {
    final key = _dkey(_selected);
    final rec = _cal[key];
    final ci = _hhmm(rec?.clockIn);
    final co = _hhmm(rec?.clockOut);
    final dmy =
        '${_selected.day.toString().padLeft(2, '0')}/${_selected.month.toString().padLeft(2, '0')}';
    final done = ci.isNotEmpty && co.isNotEmpty;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
      decoration: BoxDecoration(
          color: const Color(0xFFE3EEF9),
          borderRadius: BorderRadius.circular(10)),
      child: Text(
        '$dmy · In ${ci.isEmpty ? '--:--' : ci} · Out ${co.isEmpty ? '--:--' : co}',
        textAlign: TextAlign.center,
        style: TextStyle(
            fontWeight: FontWeight.bold, color: done ? _cGreen : _cRed),
      ),
    );
  }

  // ---------- Lưới ngày ----------
  List<_Cell> _weekCells(DateTime today) {
    var base = today.subtract(Duration(days: today.weekday % 7)); // lùi về CN
    return List.generate(7, (i) {
      final d = base.add(Duration(days: i));
      return _Cell(d, false);
    });
  }

  List<_Cell> _monthCells(DateTime today) {
    final first = DateTime(today.year, today.month, 1);
    final start = first.subtract(Duration(days: first.weekday % 7));
    return List.generate(42, (i) {
      final d = start.add(Duration(days: i));
      return _Cell(d, d.month != today.month);
    });
  }

  String _weekLabel(List<_Cell> cells) {
    String dm(DateTime d) =>
        '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
    return '${dm(cells.first.date)} – ${dm(cells.last.date)}';
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// 'D' | 'O' | 'I' | 'B' | '-'
  String _statusOf(_Cell c) {
    if (c.outside) return '-';
    final rec = _cal[_dkey(c.date)];
    if (rec != null) {
      switch (rec.status) {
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
    final today = _todayDate();
    final isWeekend = c.date.weekday == DateTime.saturday ||
        c.date.weekday == DateTime.sunday;
    if (isWeekend || c.date.isAfter(today)) return '-';
    return 'B';
  }

  Color _statusColor(String s) {
    switch (s) {
      case 'D':
        return _cGreen;
      case 'O':
        return _cOrange;
      case 'I':
        return _cYellow;
      case 'B':
        return _cRed;
      default:
        return _cGray;
    }
  }

  String _hhmm(DateTime? x) => x == null
      ? ''
      : '${x.hour.toString().padLeft(2, '0')}:${x.minute.toString().padLeft(2, '0')}';

  String _worked(int? minutes) {
    if (minutes == null || minutes <= 0) return '';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (h > 0 && m > 0) return '${h}h ${m}m';
    if (h > 0) return '${h}h';
    return '${m}m';
  }
}

class _Cell {
  _Cell(this.date, this.outside);
  final DateTime date;
  final bool outside;
}
