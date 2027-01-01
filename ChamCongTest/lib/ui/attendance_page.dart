import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/blazeup_api.dart';
import '../core/widget_sync.dart' show isDailyLimit, markClockLimitReached;

/// Trang Attendance: đối chiếu dữ liệu BE trả (HISTORY + TODAY_SUMMARY) với
/// cách TÍNH LOCAL từ các phiên clock in/out. Mục đích QC: xem BE có khớp
/// local không, phát hiện phiên treo (qua đêm) làm phồng tổng giờ.
///
/// - Thẻ "Hôm nay": so TODAY_SUMMARY (currentSession.status/startedAt +
///   today.workedMinutes do BE trả) với tổng phút tính local từ các phiên
///   HISTORY của hôm nay. Lệch → đỏ + chỉ ra nguyên nhân (phiên treo).
/// - Bảng lịch sử thô: mỗi dòng 1 bản ghi BE với workedMinutes (BE) cạnh
///   localWorkedMinutes (local) và dấu khớp/lệch. Màn rộng (tablet/desktop)
///   hiện 2 cột song song.
class AttendancePage extends StatefulWidget {
  const AttendancePage({super.key, required this.state});
  final AppState state;

  @override
  State<AttendancePage> createState() => _AttendancePageState();
}

class _AttendancePageState extends State<AttendancePage> {
  bool _loading = false;
  String? _error;
  List<AttendanceRecord> _rows = [];
  Map<String, dynamic> _summary = {};
  int _days = 30;
  bool _onlyErrors = false; // bảng thô: chỉ hiện ngày lỗi
  bool _running = false; // đang chạy nút "chế độ" trong trang
  final Set<String> _collapsedDays = {}; // bảng thô: ngày đang thu gọn

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final now = DateTime.now();
      final to = DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
      final from = DateTime(now.year, now.month, now.day)
          .subtract(Duration(days: _days));
      final results = await Future.wait([
        widget.state.blazeup.historyRaw(from, to),
        widget.state.blazeup.todaySummaryRaw(),
      ]);
      _rows = results[0] as List<AttendanceRecord>;
      _summary = results[1] as Map<String, dynamic>;
    } catch (e) {
      _error = '$e';
    }
    if (mounted) setState(() => _loading = false);
  }

  /// Nút RIÊNG trong trang Attendance: chạy NGAY theo chế độ đang chọn, dùng
  /// params lấy thẳng từ settings (độc lập với nút clock ở Home và ở widget —
  /// đây là hàm riêng để test từng chế độ ngay tại trang này).
  Future<void> _runMode() async {
    if (_running) return;
    final s = widget.state.settings;
    final api = widget.state.blazeup;
    final mode = s.clockButtonMode;
    setState(() => _running = true);
    String msg;
    try {
      // Trạng thái hiện tại để quyết IN hay OUT theo chế độ.
      final today = await api.todayStatusFull();
      final clockedIn =
          mode == 'today' ? today.clockedIn : today.rawClockedIn;
      ClockResult r;
      if (!clockedIn) {
        r = await api.clock(
          action: 'IN',
          lat: s.lat,
          lng: s.lng,
          workplace: s.workplace,
          type: s.type,
          imageFileKey: s.imageFileKey,
        );
        msg = 'Clock IN → ${r.statusCode} ${r.ok ? "OK" : r.summary}';
      } else if (mode == 'closeAll') {
        final res = await api.clockOutAll(
          lat: s.lat,
          lng: s.lng,
          workplace: s.workplace,
          type: s.type,
          imageFileKey: s.imageFileKey,
        );
        r = res.first;
        msg =
            'Đóng ${res.closed} phiên → ${r.statusCode} ${r.ok ? "OK" : r.summary}';
      } else {
        r = await api.clock(
          action: 'OUT',
          lat: s.lat,
          lng: s.lng,
          workplace: s.workplace,
          type: s.type,
          imageFileKey: s.imageFileKey,
        );
        msg = 'Clock OUT → ${r.statusCode} ${r.ok ? "OK" : r.summary}';
      }
      if (isDailyLimit(r)) await markClockLimitReached(s);
    } catch (e) {
      msg = 'Lỗi: $e';
    }
    if (mounted) {
      setState(() => _running = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
    await _load(); // nạp lại để thấy thay đổi ngay
  }

  // ----- helpers -----
  static String _hhmm(DateTime? x) => x == null
      ? '--:--'
      : '${x.hour.toString().padLeft(2, '0')}:${x.minute.toString().padLeft(2, '0')}';

  static String _fmtMin(int? min) {
    if (min == null) return '—';
    if (min <= 0) return '0m';
    final h = min ~/ 60;
    final m = min % 60;
    if (h > 0 && m > 0) return '${h}h ${m}m';
    if (h > 0) return '${h}h';
    return '${m}m';
  }

  static String _ddmm(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

  static String _dkey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Lỗi theo TỪNG NGÀY (không phải từng record): BE workedMinutes của mỗi
  /// record có thể vẫn khớp local (✓) nhưng cả NGÀY vẫn sai nếu:
  ///  - có >1 phiên mở cùng ngày (phiên mở trùng),
  ///  - các phiên chồng lấn thời gian,
  ///  - phiên mở ở ngày đã qua (treo chưa clock out).
  /// Trả map dateKey → mô tả lỗi; ngày không lỗi KHÔNG có trong map.
  Map<String, String> _dayErrors() {
    final byDay = <String, List<AttendanceRecord>>{};
    for (final r in _rows) {
      byDay.putIfAbsent(_dkey(r.date), () => []).add(r);
    }
    final now = DateTime.now();
    final todayKey = _dkey(DateTime(now.year, now.month, now.day));
    final out = <String, String>{};
    byDay.forEach((k, recs) {
      final openCount = recs.where((r) => r.isInProgress).length;
      final intervals = <List<DateTime>>[];
      for (final r in recs) {
        for (final s in r.sessions) {
          final ci = s.clockIn;
          if (ci == null) continue;
          final co = s.clockOut ?? (r.isInProgress ? now : null);
          if (co != null && co.isAfter(ci)) intervals.add([ci, co]);
        }
      }
      intervals.sort((a, b) => a[0].compareTo(b[0]));
      var overlap = false;
      for (var i = 1; i < intervals.length; i++) {
        if (intervals[i][0].isBefore(intervals[i - 1][1])) {
          overlap = true;
          break;
        }
      }
      final staleOpen = openCount > 0 && k.compareTo(todayKey) < 0;
      final msgs = <String>[];
      if (openCount > 1) msgs.add('$openCount phiên mở trùng');
      if (overlap) msgs.add('phiên chồng lấn');
      if (staleOpen) msgs.add('phiên treo chưa clock out');
      if (msgs.isNotEmpty) out[k] = msgs.join(' · ');
    });
    return out;
  }

  bool _isToday(DateTime d) {
    final n = DateTime.now();
    return d.year == n.year && d.month == n.month && d.day == n.day;
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Attendance'),
        actions: [
          PopupMenuButton<int>(
            tooltip: 'Khoảng ngày',
            initialValue: _days,
            icon: const Icon(Icons.date_range),
            onSelected: (v) {
              setState(() => _days = v);
              _load();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 0, child: Text('Hôm nay')),
              PopupMenuItem(value: 7, child: Text('7 ngày')),
              PopupMenuItem(value: 14, child: Text('14 ngày')),
              PopupMenuItem(value: 30, child: Text('30 ngày')),
            ],
          ),
          IconButton(
            tooltip: 'Tải lại',
            icon: const Icon(Icons.refresh),
            onPressed: _loading ? null : _load,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _errorView(t)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: LayoutBuilder(builder: (context, c) {
                    final wide = c.maxWidth >= 720;
                    final today = _todayCard(t);
                    final table = _historyTable(t);
                    if (wide) {
                      return ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(width: 340, child: today),
                              const SizedBox(width: 16),
                              Expanded(child: table),
                            ],
                          ),
                        ],
                      );
                    }
                    return ListView(
                      padding: const EdgeInsets.all(16),
                      children: [today, const SizedBox(height: 16), table],
                    );
                  }),
                ),
    );
  }

  Widget _errorView(ThemeData t) => ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 40),
          Icon(Icons.error_outline, color: t.colorScheme.error, size: 48),
          const SizedBox(height: 12),
          Text('Lỗi tải dữ liệu:\n$_error',
              textAlign: TextAlign.center, style: t.textTheme.bodyMedium),
          const SizedBox(height: 16),
          Center(
            child: FilledButton.tonal(onPressed: _load, child: const Text('Thử lại')),
          ),
        ],
      );

  // ----- Thẻ "Hôm nay": TODAY_SUMMARY (BE) vs tổng local từ HISTORY hôm nay
  Widget _todayCard(ThemeData t) {
    final cs = _summary['currentSession'];
    final today = _summary['today'];
    final status = (cs is Map ? cs['status'] : null)?.toString() ?? '—';
    final startedAtStr = (cs is Map ? cs['startedAt'] : null)?.toString();
    final startedAt =
        startedAtStr != null ? DateTime.tryParse(startedAtStr)?.toLocal() : null;
    final elapsed = (cs is Map && cs['elapsedMinutes'] is num)
        ? (cs['elapsedMinutes'] as num).toInt()
        : null;
    final beToday = (today is Map && today['workedMinutes'] is num)
        ? (today['workedMinutes'] as num).toInt()
        : null;

    // Thời gian làm THỰC TẾ hôm nay = GỘP (union) các khoảng phiên, không cộng
    // dồn các phiên chồng lấn. BE tạo nhiều phiên mở song song (đều 07:45→giờ)
    // nên nếu cộng thẳng sẽ bị nhân lên; gộp lại mới ra thời gian thật.
    final todayRows = _rows.where((r) => _isToday(r.date)).toList();
    final now = DateTime.now();
    final intervals = <List<DateTime>>[];
    for (final r in todayRows) {
      for (final s in r.sessions) {
        final ci = s.clockIn;
        if (ci == null) continue;
        final co = s.clockOut ?? (r.isInProgress ? now : null);
        if (co != null && co.isAfter(ci)) intervals.add([ci, co]);
      }
    }
    intervals.sort((a, b) => a[0].compareTo(b[0]));
    var unionMs = 0;
    DateTime? curStart, curEnd;
    for (final iv in intervals) {
      if (curEnd == null || iv[0].isAfter(curEnd)) {
        if (curStart != null) {
          unionMs += curEnd!.difference(curStart).inMilliseconds;
        }
        curStart = iv[0];
        curEnd = iv[1];
      } else if (iv[1].isAfter(curEnd)) {
        curEnd = iv[1];
      }
    }
    if (curStart != null) {
      unionMs += curEnd!.difference(curStart).inMilliseconds;
    }
    final localToday = unionMs ~/ 60000; // thực tế (gộp)
    final naiveSum =
        todayRows.fold<int>(0, (a, r) => a + r.localWorkedMinutes); // cộng thẳng
    final openCount = todayRows.where((r) => r.isInProgress).length;

    // Phiên treo qua đêm: phiên đang mở bắt đầu từ NGÀY TRƯỚC.
    final carryOver = startedAt != null &&
        status == 'CLOCKED_IN' &&
        !_isToday(startedAt);
    // Nhiều phiên mở song song hôm nay → BE cộng dồn chồng lấn làm phồng giờ.
    final dupOpen = openCount > 1;

    final mismatch =
        beToday != null && (beToday - localToday).abs() > 2;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.today, color: t.colorScheme.primary),
                const SizedBox(width: 8),
                Text('Hôm nay', style: t.textTheme.titleMedium),
              ],
            ),
            const Divider(height: 20),
            _kv(t, 'BE status', status,
                color: status == 'CLOCKED_IN' ? Colors.orange[800] : null),
            _kv(t, 'BE startedAt',
                startedAt == null ? '—' : '${_ddmm(startedAt)} ${_hhmm(startedAt)}',
                color: carryOver ? t.colorScheme.error : null),
            _kv(t, 'BE elapsed', _fmtMin(elapsed)),
            const SizedBox(height: 6),
            _kv(t, 'BE workedMinutes', _fmtMin(beToday),
                bold: true,
                color: mismatch ? t.colorScheme.error : Colors.green[800]),
            _kv(t, 'Local (thực tế)', _fmtMin(localToday),
                bold: true, color: Colors.green[800]),
            if (dupOpen)
              _kv(t, 'Local (cộng thẳng)', _fmtMin(naiveSum),
                  color: t.colorScheme.error),
            if (dupOpen) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: t.colorScheme.errorContainer.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '⚠ BE có $openCount phiên mở SONG SONG hôm nay (đều từ '
                  '${_hhmm(startedAt)}, chưa clock out). TODAY_SUMMARY cộng dồn '
                  'chồng lấn → $beToday phút (${_fmtMin(beToday)}), trong khi '
                  'thực tế (gộp) chỉ ${_fmtMin(localToday)}. Clock Out 1 lần chỉ '
                  'đóng 1 phiên nên nút vẫn kẹt CLOCKED_IN.',
                  style: t.textTheme.bodySmall
                      ?.copyWith(color: t.colorScheme.onErrorContainer),
                ),
              ),
            ] else if (carryOver) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: t.colorScheme.errorContainer.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '⚠ Phiên treo qua đêm: BE có 1 phiên mở từ '
                  '${_ddmm(startedAt)} chưa clock out → BE vẫn báo CLOCKED_IN '
                  'và cộng dồn giờ vào hôm nay. Local tính theo ngày nên lệch.',
                  style: t.textTheme.bodySmall
                      ?.copyWith(color: t.colorScheme.onErrorContainer),
                ),
              ),
            ] else if (mismatch) ...[
              const SizedBox(height: 10),
              Text(
                '⚠ BE workedMinutes lệch local ${_fmtMin((beToday - localToday).abs())}.',
                style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.error),
              ),
            ],
            // 3 lựa chọn chế độ nút Clock CHỈ hiện khi hôm nay thật sự có lỗi
            // (phiên mở song song / treo qua đêm / BE lệch local). Hôm nay bình
            // thường thì không hiện để đỡ rối.
            if (dupOpen || carryOver || mismatch) ...[
              const SizedBox(height: 14),
              _modeSelector(t),
            ],
          ],
        ),
      ),
    );
  }

  // Bộ chọn chế độ nút Clock — đặt ngay sau cảnh báo để thử từng cách xử lý
  // khi BE có nhiều phiên mở song song. Lưu vào settings, áp dụng cho nút ở
  // Home/Desktop và nút trên widget.
  Widget _modeSelector(ThemeData t) {
    final s = widget.state.settings;
    Widget row(String val, String title, String desc) {
      final sel = s.clockButtonMode == val;
      return InkWell(
        onTap: () async {
          // Chế độ này chỉ áp cho nút trong app/desktop. Widget ngoài luôn
          // dùng chế độ Today nên không cần resync widget ở đây.
          s.clockButtonMode = val;
          await s.save();
          widget.state.changed();
          if (mounted) setState(() {});
        },
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(sel ? Icons.radio_button_checked : Icons.radio_button_off,
                  size: 20,
                  color: sel ? t.colorScheme.primary : Colors.grey),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: t.textTheme.bodyMedium?.copyWith(
                            fontWeight: sel ? FontWeight.bold : FontWeight.w500)),
                    Text(desc,
                        style: t.textTheme.bodySmall
                            ?.copyWith(color: Colors.grey[600])),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Chế độ nút Clock (app + widget)',
            style: t.textTheme.titleSmall),
        const SizedBox(height: 4),
        row('be', 'Theo BE',
            'Còn phiên mở (BE) → CLOCK OUT; hết → CLOCK IN. Mỗi lần out đóng 1 phiên.'),
        row('today', 'Theo phiên hôm nay',
            'Chỉ tính phiên mở bắt đầu hôm nay (lọc phiên treo qua đêm).'),
        row('closeAll', 'Đóng hết phiên mở',
            'Bấm Clock Out sẽ lặp tới khi BE hết phiên mở (dọn sạch 1 lần bấm).'),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _running ? null : _runMode,
            icon: _running
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.play_arrow),
            label: Text(_running
                ? 'Đang chạy...'
                : 'Chạy chế độ "${_modeLabel(s.clockButtonMode)}" ngay'),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            'Nút này chạy ngay tại trang (hàm riêng, dùng params trong Cài đặt) '
            '— khác với nút clock ở Home và ở widget.',
            style: t.textTheme.bodySmall?.copyWith(color: Colors.grey[600]),
          ),
        ),
      ],
    );
  }

  static String _modeLabel(String m) => switch (m) {
        'be' => 'Theo BE',
        'closeAll' => 'Đóng hết phiên mở',
        _ => 'Theo phiên hôm nay',
      };

  Widget _kv(ThemeData t, String k, String v, {bool bold = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(k, style: t.textTheme.bodySmall?.copyWith(color: Colors.grey[600])),
          ),
          Expanded(
            child: Text(v,
                style: (bold ? t.textTheme.titleSmall : t.textTheme.bodyMedium)
                    ?.copyWith(
                  color: color,
                  fontWeight: bold ? FontWeight.bold : null,
                )),
          ),
        ],
      ),
    );
  }

  // ----- Bảng lịch sử thô (BE vs local) -----
  Widget _historyTable(ThemeData t) {
    if (_rows.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Center(child: Text('Không có bản ghi.', style: t.textTheme.bodyMedium)),
        ),
      );
    }
    final dayErrors = _dayErrors(); // dateKey → mô tả lỗi NGÀY
    final errDayCount = dayErrors.length;
    // Lọc "chỉ ngày lỗi" nếu bật.
    final rows = _onlyErrors
        ? _rows.where((r) => dayErrors.containsKey(_dkey(r.date))).toList()
        : _rows;

    // Nhóm record theo NGÀY, mỗi ngày 1 header bấm để đóng/mở (collapse/expand).
    final byDay = <String, List<AttendanceRecord>>{};
    final dayOrder = <String>[];
    for (final r in rows) {
      final k = _dkey(r.date);
      if (!byDay.containsKey(k)) {
        byDay[k] = [];
        dayOrder.add(k);
      }
      byDay[k]!.add(r);
    }

    final children = <Widget>[];
    for (final k in dayOrder) {
      final dayRows = byDay[k]!;
      final err = dayErrors[k];
      final collapsed = _collapsedDays.contains(k);
      children.add(_dayHeader(t, dayRows.first.date, dayRows.length, err, collapsed, k));
      if (!collapsed) {
        if (err != null) children.add(_dayWarningBanner(t, dayRows.first.date, err));
        for (final r in dayRows) {
          children.add(_dataRow(t, r));
        }
      }
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text('Lịch sử thô (${rows.length})',
                        style: t.textTheme.titleMedium),
                  ),
                  // Thu gọn / mở TẤT CẢ các ngày cùng lúc.
                  IconButton(
                    tooltip: _collapsedDays.length >= dayOrder.length &&
                            dayOrder.isNotEmpty
                        ? 'Mở tất cả'
                        : 'Thu gọn tất cả',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(_collapsedDays.length >= dayOrder.length &&
                            dayOrder.isNotEmpty
                        ? Icons.unfold_more
                        : Icons.unfold_less),
                    onPressed: () => setState(() {
                      if (_collapsedDays.length >= dayOrder.length) {
                        _collapsedDays.clear(); // mở tất cả
                      } else {
                        _collapsedDays
                          ..clear()
                          ..addAll(dayOrder); // thu gọn tất cả
                      }
                    }),
                  ),
                  // Badge theo NGÀY LỖI (không phải theo record ✓/✗).
                  if (errDayCount > 0)
                    Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: t.colorScheme.error,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text('$errDayCount ngày lỗi',
                          style: t.textTheme.labelSmall
                              ?.copyWith(color: t.colorScheme.onError)),
                    )
                  else
                    Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.green[600],
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text('Không có ngày lỗi',
                          style: t.textTheme.labelSmall
                              ?.copyWith(color: Colors.white)),
                    ),
                ],
              ),
            ),
            if (errDayCount > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Checkbox(
                      value: _onlyErrors,
                      onChanged: (v) => setState(() => _onlyErrors = v ?? false),
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    Text('Chỉ hiện ngày lỗi', style: t.textTheme.bodySmall),
                  ],
                ),
              ),
            _headerRow(t),
            const Divider(height: 1),
            if (children.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Center(
                    child: Text('Không có ngày lỗi.',
                        style: t.textTheme.bodySmall)),
              )
            else
              ...children,
            const SizedBox(height: 6),
            Text(
              'Dấu ✓ = BE workedMinutes của TỪNG record khớp local (đúng ở cấp '
              'bản ghi). Lỗi là ở cấp NGÀY (banner đỏ): nhiều phiên mở trùng / '
              'chồng lấn / treo chưa clock out → TODAY_SUMMARY cộng dồn sai.',
              style: t.textTheme.bodySmall?.copyWith(color: Colors.grey[600]),
            ),
          ],
        ),
      ),
    );
  }

  // Header 1 NGÀY trong bảng thô: bấm để đóng/mở các bản ghi của ngày đó.
  Widget _dayHeader(ThemeData t, DateTime date, int count, String? err,
      bool collapsed, String key) {
    final hasErr = err != null;
    return InkWell(
      onTap: () => setState(() {
        if (collapsed) {
          _collapsedDays.remove(key);
        } else {
          _collapsedDays.add(key);
        }
      }),
      borderRadius: BorderRadius.circular(6),
      child: Container(
        margin: const EdgeInsets.only(top: 6),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        decoration: BoxDecoration(
          color: hasErr
              ? t.colorScheme.errorContainer.withValues(alpha: 0.3)
              : t.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          children: [
            Icon(collapsed ? Icons.chevron_right : Icons.expand_more,
                size: 20,
                color: hasErr
                    ? t.colorScheme.error
                    : t.colorScheme.onSurfaceVariant),
            const SizedBox(width: 2),
            if (hasErr) ...[
              Icon(Icons.warning_amber_rounded,
                  size: 16, color: t.colorScheme.error),
              const SizedBox(width: 4),
            ],
            Text(_ddmm(date),
                style: t.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: hasErr ? t.colorScheme.error : null)),
            const SizedBox(width: 8),
            Text('$count bản ghi',
                style:
                    t.textTheme.bodySmall?.copyWith(color: Colors.grey[600])),
          ],
        ),
      ),
    );
  }

  // Banner đỏ cho 1 NGÀY có lỗi (chỉ hiện khi ngày đó thật sự lỗi).
  Widget _dayWarningBanner(ThemeData t, DateTime date, String msg) {
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: t.colorScheme.errorContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        children: [
          Icon(Icons.warning_amber_rounded,
              size: 16, color: t.colorScheme.error),
          const SizedBox(width: 6),
          Expanded(
            child: Text('${_ddmm(date)}: $msg',
                style: t.textTheme.bodySmall?.copyWith(
                    color: t.colorScheme.error, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Widget _headerRow(ThemeData t) {
    final s = t.textTheme.labelSmall?.copyWith(color: Colors.grey[700], fontWeight: FontWeight.bold);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      child: Row(
        children: [
          SizedBox(width: 56, child: Text('Ngày', style: s)),
          Expanded(flex: 3, child: Text('Phiên (in→out)', style: s)),
          SizedBox(width: 48, child: Text('BE', style: s, textAlign: TextAlign.right)),
          SizedBox(width: 56, child: Text('Local', style: s, textAlign: TextAlign.right)),
          const SizedBox(width: 28),
        ],
      ),
    );
  }

  Widget _dataRow(ThemeData t, AttendanceRecord r) {
    final ok = r.matches;
    final sessionsText = r.sessions.isEmpty
        ? '—'
        : r.sessions
            .map((s) => '${_hhmm(s.clockIn)}→${s.clockOut == null ? (r.isInProgress ? "…" : "--:--") : _hhmm(s.clockOut)}')
            .join(', ');
    final color = ok ? null : t.colorScheme.error;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: Colors.grey.withValues(alpha: 0.15))),
        color: r.isInProgress
            ? Colors.orange.withValues(alpha: 0.07)
            : (_isToday(r.date) ? t.colorScheme.primary.withValues(alpha: 0.05) : null),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 56,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_ddmm(r.date),
                    style: t.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold)),
                if (r.isInProgress)
                  Text('mở',
                      style: t.textTheme.labelSmall
                          ?.copyWith(color: Colors.orange[800])),
              ],
            ),
          ),
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(sessionsText, style: t.textTheme.bodySmall),
                if (r.status != null)
                  Text(r.status!,
                      style: t.textTheme.labelSmall?.copyWith(color: Colors.grey[600])),
              ],
            ),
          ),
          SizedBox(
            width: 48,
            child: Text(_fmtMin(r.beWorkedMinutes),
                textAlign: TextAlign.right,
                style: t.textTheme.bodySmall?.copyWith(color: color)),
          ),
          SizedBox(
            width: 56,
            child: Text(_fmtMin(r.localWorkedMinutes),
                textAlign: TextAlign.right,
                style: t.textTheme.bodySmall
                    ?.copyWith(color: color, fontWeight: FontWeight.bold)),
          ),
          SizedBox(
            width: 28,
            child: Icon(ok ? Icons.check_circle : Icons.cancel,
                size: 16, color: ok ? Colors.green[600] : t.colorScheme.error),
          ),
        ],
      ),
    );
  }
}
