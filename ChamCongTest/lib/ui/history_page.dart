import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';

import '../core/app_state.dart';
import '../core/blazeup_api.dart';

/// Lịch sử chấm công: xem theo Tuần hoặc Tháng, đánh dấu ngày nào thiếu.
class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key, required this.state});
  final AppState state;

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

enum _Mode { week, month }

class _HistoryPageState extends State<HistoryPage> {
  _Mode _mode = _Mode.week;
  late DateTime _anchor; // 1 ngày bất kỳ trong kỳ đang xem
  DateTime? _selected; // ngày đã chọn trên lịch tháng
  bool _loading = false;
  String? _error;
  Map<String, DayAttendance> _data = {};

  @override
  void initState() {
    super.initState();
    _anchor = DateTime.now();
    _load();
  }

  // ----- Tính khoảng kỳ -----
  DateTime get _start {
    if (_mode == _Mode.week) {
      final d = DateTime(_anchor.year, _anchor.month, _anchor.day);
      return d.subtract(Duration(days: d.weekday - DateTime.monday));
    }
    return DateTime(_anchor.year, _anchor.month, 1);
  }

  DateTime get _end {
    if (_mode == _Mode.week) {
      return _start.add(const Duration(days: 6));
    }
    return DateTime(_anchor.year, _anchor.month + 1, 0);
  }

  List<DateTime> get _days {
    final out = <DateTime>[];
    var d = _start;
    while (!d.isAfter(_end)) {
      out.add(d);
      d = d.add(const Duration(days: 1));
    }
    return out;
  }

  String _key(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await widget.state.blazeup.history(_start, _end);
      _data = {for (final d in list) _key(d.date): d};
    } catch (e) {
      _error = e.toString();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _shift(int dir) {
    setState(() {
      if (_mode == _Mode.week) {
        _anchor = _anchor.add(Duration(days: 7 * dir));
      } else {
        _anchor = DateTime(_anchor.year, _anchor.month + dir, 1);
      }
    });
    _load();
  }

  void _goToday() {
    setState(() => _anchor = DateTime.now());
    _load();
  }

  String get _periodLabel {
    String d(DateTime x) =>
        '${x.day.toString().padLeft(2, '0')}/${x.month.toString().padLeft(2, '0')}';
    if (_mode == _Mode.week) {
      return '${d(_start)} – ${d(_end)}/${_end.year}';
    }
    return 'Tháng ${_anchor.month}/${_anchor.year}';
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final today = DateTime.now();
    final todayKey = _key(DateTime(today.year, today.month, today.day));

    // Đếm số ngày làm việc còn thiếu (quá khứ + hôm nay).
    int missing = 0;
    for (final d in _days) {
      final isWeekend =
          d.weekday == DateTime.saturday || d.weekday == DateTime.sunday;
      final isFuture = d.isAfter(DateTime(today.year, today.month, today.day));
      if (isWeekend || isFuture) continue;
      final rec = _data[_key(d)];
      final st = rec?.status ?? 'missingBoth';
      if (st != 'done') missing++;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Lịch sử chấm công')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: SegmentedButton<_Mode>(
                segments: const [
                  ButtonSegment(value: _Mode.week, label: Text('Tuần')),
                  ButtonSegment(value: _Mode.month, label: Text('Tháng')),
                ],
                selected: {_mode},
                onSelectionChanged: (sel) {
                  setState(() => _mode = sel.first);
                  _load();
                },
              ),
            ),
            // Nút trở về kỳ chứa ngày hôm nay (theo tuần/tháng đang chọn).
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: OutlinedButton.icon(
                onPressed: _goToday,
                icon: const Icon(Icons.today, size: 18),
                label: Text(
                    _mode == _Mode.week ? 'Tuần hiện tại' : 'Tháng hiện tại'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left),
                    onPressed: () => _shift(-1),
                  ),
                  Text(_periodLabel, style: t.textTheme.titleMedium),
                  IconButton(
                    icon: const Icon(Icons.chevron_right),
                    onPressed: () => _shift(1),
                  ),
                ],
              ),
            ),
            if (!_loading && _error == null)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  missing == 0
                      ? 'Đủ hết các ngày làm việc ✓'
                      : 'Còn thiếu $missing ngày làm việc',
                  style: t.textTheme.bodyMedium?.copyWith(
                    color: missing == 0 ? Colors.green : t.colorScheme.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            const Divider(height: 1),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? Center(
                          child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text('Lỗi: $_error',
                              style: TextStyle(color: t.colorScheme.error)),
                        ))
                      : _mode == _Mode.month
                          ? _monthCalendar(t, today)
                          : RefreshIndicator(
                              onRefresh: _load,
                              child: ListView.separated(
                                itemCount: _days.length,
                                separatorBuilder: (_, _) =>
                                    const Divider(height: 1),
                                itemBuilder: (_, i) => _dayTile(
                                    _days[i], t, today, todayKey),
                              ),
                            ),
            ),
          ],
        ),
      ),
    );
  }

  // 4 màu trạng thái dùng chung tuần + tháng:
  //  xanh = đủ · đỏ = thiếu cả 2 · vàng = thiếu in · cam = thiếu out
  static const _cDone = Colors.green;
  static const _cMissingBoth = Colors.red;
  static const _cMissingIn = Color(0xFFFBC02D); // vàng
  static const _cMissingOut = Colors.orange; // cam

  Color _colorForStatus(String st) {
    switch (st) {
      case 'done':
        return _cDone;
      case 'missingOut':
        return _cMissingOut;
      case 'missingIn':
        return _cMissingIn;
      default:
        return _cMissingBoth;
    }
  }

  /// Màu trạng thái của 1 ngày (null = ngày thường/không đánh dấu).
  Color? _statusColor(DateTime d, DateTime today, ThemeData t) {
    final isWeekend =
        d.weekday == DateTime.saturday || d.weekday == DateTime.sunday;
    final isFuture = d.isAfter(DateTime(today.year, today.month, today.day));
    if (isWeekend || isFuture) return null;
    final st = _data[_key(d)]?.status ?? 'missingBoth';
    return _colorForStatus(st);
  }

  Widget _monthCalendar(ThemeData t, DateTime today) {
    final todayDate = DateTime(today.year, today.month, today.day);

    bool sameDay(DateTime a, DateTime b) =>
        a.year == b.year && a.month == b.month && a.day == b.day;

    // Ngày không thuộc tháng đang xem (focused) → coi là "tháng khác".
    bool outside(DateTime day, DateTime focused) =>
        day.month != focused.month || day.year != focused.year;

    Widget cell(DateTime day, {bool faded = false}) {
      final color = _statusColor(day, today, t);
      final isToday = sameDay(day, todayDate);
      final isSelected = _selected != null && sameDay(day, _selected!);
      return Container(
        margin: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: isSelected
              ? t.colorScheme.primary
              : color?.withValues(alpha: faded ? 0.12 : 0.22),
          shape: BoxShape.circle,
          border: isToday && !isSelected
              ? Border.all(color: t.colorScheme.primary, width: 2)
              : null,
        ),
        alignment: Alignment.center,
        child: Text(
          '${day.day}',
          style: TextStyle(
            color: isSelected
                ? t.colorScheme.onPrimary
                : faded
                    ? t.colorScheme.onSurfaceVariant.withValues(alpha: 0.5)
                    : (color ?? t.colorScheme.onSurface),
            fontWeight:
                (isToday || isSelected) ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      );
    }

    return Column(
      children: [
        TableCalendar<DayAttendance>(
          firstDay: DateTime(today.year - 2, 1, 1),
          lastDay: DateTime(today.year + 1, 12, 31),
          focusedDay: DateTime(_anchor.year, _anchor.month, 1)
              .isBefore(DateTime(today.year - 2, 1, 1))
              ? DateTime(today.year - 2, 1, 1)
              : _anchor,
          headerVisible: false,
          availableGestures: AvailableGestures.horizontalSwipe,
          startingDayOfWeek: StartingDayOfWeek.sunday,
          selectedDayPredicate: (day) =>
              _selected != null && sameDay(day, _selected!),
          onDaySelected: (selected, focused) {
            setState(() {
              _selected = selected;
              _anchor = DateTime(focused.year, focused.month, 1);
            });
          },
          daysOfWeekStyle: const DaysOfWeekStyle(
            weekdayStyle: TextStyle(fontWeight: FontWeight.w600),
            weekendStyle: TextStyle(fontWeight: FontWeight.w600),
          ),
          calendarBuilders: CalendarBuilders(
            // Ngày thuộc tháng khác (lọt vào dòng chung 2 tháng): để TRỐNG hẳn
            // để không nhầm là ngày của tháng đang xem. Phải chặn ở MỌI builder
            // vì TableCalendar gọi todayBuilder/selectedBuilder cho ngày hôm
            // nay / đang chọn kể cả khi nó rơi vào tháng khác (không qua
            // outsideBuilder), khiến "mùng 1 tháng sau" vẫn hiện kèm vòng.
            defaultBuilder: (_, day, focused) =>
                outside(day, focused) ? const SizedBox.shrink() : cell(day),
            todayBuilder: (_, day, focused) =>
                outside(day, focused) ? const SizedBox.shrink() : cell(day),
            selectedBuilder: (_, day, focused) =>
                outside(day, focused) ? const SizedBox.shrink() : cell(day),
            outsideBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
          onPageChanged: (focused) {
            setState(() => _anchor = DateTime(focused.year, focused.month, 1));
            _load();
          },
        ),
        const SizedBox(height: 8),
        if (_selected != null) _selectedDayDetail(t, today),
        _legend(t),
      ],
    );
  }

  /// Chi tiết trạng thái của ngày đã chọn (hiện dưới lịch tháng).
  Widget _selectedDayDetail(ThemeData t, DateTime today) {
    // Chuẩn hoá về ngày (giờ máy) — table_calendar có thể trả ngày dạng UTC
    // khiến so sánh lệch múi giờ (hôm nay bị coi là tương lai).
    final sel = _selected!;
    final d = DateTime(sel.year, sel.month, sel.day);
    final todayDate = DateTime(today.year, today.month, today.day);
    final rec = _data[_key(d)];
    final isWeekend =
        d.weekday == DateTime.saturday || d.weekday == DateTime.sunday;
    final isFuture = d.isAfter(todayDate);

    String label;
    Color color;
    IconData icon;
    if (isWeekend) {
      label = 'Cuối tuần';
      color = t.colorScheme.onSurfaceVariant;
      icon = Icons.weekend_outlined;
    } else if (isFuture) {
      label = 'Chưa tới';
      color = t.colorScheme.onSurfaceVariant;
      icon = Icons.schedule;
    } else {
      final st = rec?.status ?? 'missingBoth';
      color = _colorForStatus(st);
      switch (st) {
        case 'done':
          label = 'Đã clocked';
          icon = Icons.check_circle;
          break;
        case 'missingOut':
          label = 'Chưa clock out';
          icon = Icons.logout;
          break;
        case 'missingIn':
          label = 'Chưa clock in';
          icon = Icons.login;
          break;
        default:
          label = 'Thiếu cả 2';
          icon = Icons.cancel;
      }
    }

    String hhmm(DateTime? x) => x == null
        ? '--:--'
        : '${x.hour.toString().padLeft(2, '0')}:${x.minute.toString().padLeft(2, '0')}';
    final times = (rec != null && (rec.hasClockIn || rec.hasClockOut))
        ? 'In ${hhmm(rec.clockIn)} · Out ${hhmm(rec.clockOut)}'
        : null;

    const dows = ['', 'T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: ListTile(
        dense: true,
        leading: Icon(icon, color: color),
        // Ngày: cỡ nhỏ + ép 1 dòng để không bị xuống hàng khi có label bên phải.
        title: Text(
          '${dows[d.weekday]}, ${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}',
          style: t.textTheme.bodyMedium,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          softWrap: false,
        ),
        subtitle: times != null
            ? Text(times,
                maxLines: 1, overflow: TextOverflow.ellipsis, softWrap: false)
            : null,
        trailing: Text(label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            softWrap: false,
            style: t.textTheme.bodySmall
                ?.copyWith(color: color, fontWeight: FontWeight.w600)),
      ),
    );
  }

  Widget _legend(ThemeData t) {
    Widget item(Color c, String txt) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 12, height: 12, decoration: BoxDecoration(
                color: c.withValues(alpha: 0.22), shape: BoxShape.circle)),
            const SizedBox(width: 4),
            Text(txt, style: t.textTheme.bodySmall),
          ],
        );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Wrap(
        spacing: 12,
        runSpacing: 6,
        alignment: WrapAlignment.center,
        children: [
          item(_cDone, 'Đủ'),
          item(_cMissingIn, 'Thiếu in'),
          item(_cMissingOut, 'Thiếu out'),
          item(_cMissingBoth, 'Thiếu cả 2'),
        ],
      ),
    );
  }

  Widget _dayTile(
      DateTime d, ThemeData t, DateTime today, String todayKey) {
    const dows = ['', 'T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
    final isWeekend =
        d.weekday == DateTime.saturday || d.weekday == DateTime.sunday;
    final isFuture = d.isAfter(DateTime(today.year, today.month, today.day));
    final isToday = _key(d) == todayKey;
    final rec = _data[_key(d)];

    String label;
    Color color;
    IconData icon;

    if (isWeekend) {
      label = 'Cuối tuần';
      color = t.colorScheme.onSurfaceVariant;
      icon = Icons.weekend_outlined;
    } else if (isFuture) {
      label = '—';
      color = t.colorScheme.onSurfaceVariant;
      icon = Icons.remove;
    } else {
      final st = rec?.status ?? 'missingBoth';
      color = _colorForStatus(st);
      switch (st) {
        case 'done':
          label = 'Đã clocked';
          icon = Icons.check_circle;
          break;
        case 'missingOut':
          label = 'Chưa clock out';
          icon = Icons.logout;
          break;
        case 'missingIn':
          label = 'Chưa clock in';
          icon = Icons.login;
          break;
        default:
          label = 'Thiếu cả 2';
          icon = Icons.cancel;
      }
    }

    String hhmm(DateTime? x) => x == null
        ? '--:--'
        : '${x.hour.toString().padLeft(2, '0')}:${x.minute.toString().padLeft(2, '0')}';
    final times = (rec != null && (rec.hasClockIn || rec.hasClockOut))
        ? 'In ${hhmm(rec.clockIn)} · Out ${hhmm(rec.clockOut)}'
        : null;

    return Container(
      color: isToday ? t.colorScheme.primary.withValues(alpha: 0.06) : null,
      child: ListTile(
        leading: Icon(icon, color: color),
        title: Row(
          children: [
            SizedBox(
              width: 34,
              child: Text(dows[d.weekday],
                  style: t.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.bold)),
            ),
            Text(
                '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}'),
          ],
        ),
        subtitle: times != null
            ? Text(times,
                maxLines: 1, overflow: TextOverflow.ellipsis, softWrap: false)
            : null,
        // Badge "Hôm nay" nằm trên, thẳng hàng phải với nhãn status.
        trailing: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (isToday)
              Container(
                margin: const EdgeInsets.only(top: 6, bottom: 4),
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: t.colorScheme.primary,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text('Hôm nay',
                    style: t.textTheme.labelSmall
                        ?.copyWith(color: t.colorScheme.onPrimary)),
              ),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                softWrap: false,
                style: t.textTheme.bodySmall
                    ?.copyWith(color: color, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
