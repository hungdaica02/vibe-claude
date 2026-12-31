import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../core/app_state.dart';
import '../core/auto_clock.dart';
import '../core/blazeup_api.dart';
import '../core/settings.dart';
import '../core/widget_sync.dart';
import 'attendance_page.dart';
import 'history_page.dart';
import 'qr_scan_page.dart';
import 'settings_page.dart';

/// Màn chính sau khi đăng nhập: 2 nút Clock In / Clock Out kèm đồng hồ.
/// Params (workplace, type, GPS, comment, ảnh) sửa được ngay trên màn hình.
class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.state, this.extraActions = const []});
  final AppState state;

  /// Nút thêm vào AppBar (desktop: nút chọn giao diện) — tránh phần tử nổi đè.
  final List<Widget> extraActions;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  BlazeupApi get api => widget.state.blazeup;
  AppSettings get s => widget.state.settings;

  // ----- Params gọi API (sửa được) -----
  late String _workplace = s.workplace;
  late String _type = s.type;
  late final _lat = TextEditingController(text: s.lat.toString());
  late final _lng = TextEditingController(text: s.lng.toString());
  final _comment = TextEditingController();
  final _qr = TextEditingController(); // giá trị quét từ QR

  // Ảnh chân dung chọn từ gallery → imageFileKey (giữ qua các ngày).
  late Map<String, dynamic>? _imageFileKey = s.imageFileKey;
  late String? _imageName = s.imageName;
  File? _imageFile; // ảnh local để preview
  bool _uploadingImage = false;

  late Timer _ticker;
  DateTime _now = DateTime.now();

  bool _busy = false;
  ClockResult? _result;
  String? _error;
  String? _lastAction;

  // Địa chỉ suy ra từ lat/lng (reverse geocode).
  String? _address;
  bool _addrLoading = false;
  // true = đang dùng toạ độ mặc định (cty); false = vị trí hiện tại.
  late bool _defaultLoc =
      (s.lat - kDefaultLat).abs() < 1e-6 && (s.lng - kDefaultLng).abs() < 1e-6;
  int _addrReq = 0; // chống race khi tra nhiều lần

  // Trạng thái hôm nay (để bật/mờ nút).
  TodayStatus? _today;
  bool _loadingToday = false;

  static const _workplaces = ['OFFICE', 'WFH', 'ONSITE', 'OTHER'];
  static const _types = ['KIOSK', 'MOBILE', 'WEB'];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Đồng hồ hiển thị mỗi giây (CHỈ chạy khi app đang mở / màn sáng — Flutter
    // tự dừng khi app vào nền, nên không tốn pin nền). Mỗi khi SANG PHÚT MỚI
    // thì kiểm tra auto — không có timer nền, không giữ app sống, không đụng
    // ưu tiên pin. Auto chỉ gọi API khi thật sự rơi vào khung giờ & chưa chấm.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      final now = DateTime.now();
      final minuteChanged = now.minute != _now.minute || now.hour != _now.hour;
      setState(() => _now = now);
      if (minuteChanged) _runAuto();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshToday();
      _runAuto(); // catch-up ngay khi mở
      _updateAddress();
    });
    // Khôi phục ảnh đã chọn (giữ qua các ngày).
    final p = s.imageLocalPath;
    if (p != null) {
      final f = File(p);
      if (f.existsSync()) _imageFile = f;
    }
  }

  /// Tra địa chỉ từ lat/lng đang nhập (hiện dưới dòng GPS).
  Future<void> _updateAddress() async {
    // Chế độ mặc định: hiện thẳng địa chỉ công ty (khỏi reverse-geocode lệch).
    if (_defaultLoc) {
      setState(() {
        _address = kDefaultAddress;
        _addrLoading = false;
      });
      _addrReq++;
      return;
    }
    final lat = double.tryParse(_lat.text.trim().replaceAll(',', '.'));
    final lng = double.tryParse(_lng.text.trim().replaceAll(',', '.'));
    final req = ++_addrReq;
    if (lat == null || lng == null) {
      setState(() => _address = null);
      return;
    }
    setState(() => _addrLoading = true);
    try {
      final marks = await placemarkFromCoordinates(lat, lng);
      if (req != _addrReq || !mounted) return; // đã có yêu cầu mới hơn
      final p = marks.first;
      final parts = [
        p.street,
        p.subLocality,
        p.locality,
        p.administrativeArea,
      ].where((e) => e != null && e.trim().isNotEmpty).toList();
      setState(() => _address =
          parts.isEmpty ? '$lat, $lng' : parts.join(', '));
    } catch (_) {
      if (req == _addrReq && mounted) setState(() => _address = null);
    } finally {
      if (req == _addrReq && mounted) setState(() => _addrLoading = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.cancel();
    _lat.dispose();
    _lng.dispose();
    _comment.dispose();
    _qr.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshToday();
      _runAuto();
    }
  }

  Future<void> _runAuto() async {
    final changed = await AutoClock.instance.tick(
      api,
      s,
      onChange: () {},
    );
    if (changed && mounted) _refreshToday();
  }

  Future<void> _refreshToday() async {
    if (_loadingToday) return;
    setState(() => _loadingToday = true);
    try {
      final st = await api.todayStatusFull();
      if (mounted) setState(() => _today = st);
      // Đồng bộ widget ngoài màn hình chính (trạng thái + lịch) — 1:1 với app.
      syncClockWidget(st);
      syncCalendarData(api);
    } catch (_) {
      // im lặng: chỉ ảnh hưởng bật/mờ nút.
    } finally {
      if (mounted) setState(() => _loadingToday = false);
    }
  }

  String get _clock {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(_now.hour)}:${two(_now.minute)}:${two(_now.second)}';
  }

  String get _date {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(_now.day)}/${two(_now.month)}/${_now.year}';
  }

  Future<void> _saveParams() async {
    s.workplace = _workplace;
    s.type = _type;
    s.lat = double.tryParse(_lat.text.trim().replaceAll(',', '.')) ?? s.lat;
    s.lng = double.tryParse(_lng.text.trim().replaceAll(',', '.')) ?? s.lng;
    await s.save();
  }

  bool _locating = false;

  /// Lấy 1 lần vị trí GPS của máy (kiểm quyền + dịch vụ). Throw nếu lỗi.
  Future<Position> _getPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw 'GPS đang tắt, hãy bật Vị trí trên máy';
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.deniedForever) {
      throw 'Chưa cấp quyền vị trí';
    }
    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
    );
  }

  /// Lấy GPS hiện tại của máy, điền vào ô lat/lng.
  Future<void> _useCurrentLocation() async {
    if (_locating) return;
    setState(() {
      _locating = true;
      _error = null;
    });
    try {
      final pos = await _getPosition();
      if (mounted) {
        setState(() {
          _lat.text = pos.latitude.toString();
          _lng.text = pos.longitude.toString();
          _defaultLoc = false;
        });
        await _saveParams();
        _updateAddress();
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'Lấy vị trí lỗi: $e');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  /// Đặt ô lat/lng theo 1 địa điểm đã lưu.
  void _applyLocation(SavedLocation loc) {
    setState(() {
      _lat.text = loc.lat.toString();
      _lng.text = loc.lng.toString();
      _defaultLoc = (loc.lat - kDefaultLat).abs() < 1e-6 &&
          (loc.lng - kDefaultLng).abs() < 1e-6;
    });
    _saveParams();
    _updateAddress();
  }

  /// Lấy GPS hiện tại và THÊM vào danh sách địa điểm với tên "Vị trí hiện tại N".
  Future<void> _addCurrentAsLocation() async {
    if (_locating) return;
    setState(() {
      _locating = true;
      _error = null;
    });
    try {
      final pos = await _getPosition();
      final n = s.savedLocations
              .where((e) => e.name.startsWith('Vị trí hiện tại'))
              .length +
          1;
      final loc = SavedLocation(
          name: 'Vị trí hiện tại $n', lat: pos.latitude, lng: pos.longitude);
      s.savedLocations.add(loc);
      await s.save();
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Đã thêm "${loc.name}" vào danh sách')),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'Lấy vị trí lỗi: $e');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  /// Hộp thoại nhập tay 1 địa điểm (tên + tenant + lat + long).
  Future<SavedLocation?> _addManualLocationDialog() async {
    final name = TextEditingController();
    final lat = TextEditingController();
    final lng = TextEditingController();
    return showDialog<SavedLocation>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Thêm địa điểm'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'Tên')),
            TextField(
                controller: lat,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true, signed: true),
                decoration: const InputDecoration(labelText: 'Lat')),
            TextField(
                controller: lng,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true, signed: true),
                decoration: const InputDecoration(labelText: 'Long')),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Huỷ')),
          FilledButton(
            onPressed: () {
              final la = double.tryParse(lat.text.trim().replaceAll(',', '.'));
              final ln = double.tryParse(lng.text.trim().replaceAll(',', '.'));
              if (la == null || ln == null) {
                ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(
                    content: Text('Lat/Long không hợp lệ')));
                return;
              }
              Navigator.pop(
                  ctx,
                  SavedLocation(
                      name: name.text.trim().isEmpty
                          ? 'Địa điểm'
                          : name.text.trim(),
                      lat: la,
                      lng: ln));
            },
            child: const Text('Thêm'),
          ),
        ],
      ),
    );
  }

  /// Nút "Mặc định" → danh sách địa điểm để chọn (+ Thêm / Xoá).
  Future<void> _pickDefaultLocation() async {
    final chosen = await showDialog<SavedLocation>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          insetPadding:
              const EdgeInsets.symmetric(horizontal: 8, vertical: 24),
          contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          title: const Text('Chọn địa điểm mặc định',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          content: SizedBox(
            width: double.maxFinite,
            child: Builder(builder: (_) {
              // Built-in (không xoá) hiện trước, rồi tới địa điểm tự thêm (xoá được).
              final items = <({SavedLocation loc, bool deletable})>[
                ...kBuiltinLocations().map((e) => (loc: e, deletable: false)),
                ...s.savedLocations.map((e) => (loc: e, deletable: true)),
              ];
              return ListView.builder(
                shrinkWrap: true,
                itemCount: items.length,
                itemBuilder: (_, i) {
                  final loc = items[i].loc;
                  final deletable = items[i].deletable;
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(loc.name.isEmpty ? '(không tên)' : loc.name,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text('${loc.lat}, ${loc.lng}'),
                    trailing: deletable
                        ? IconButton(
                            icon: const Icon(Icons.delete_outline, size: 20),
                            tooltip: 'Xoá',
                            onPressed: () async {
                              setD(() => s.savedLocations.remove(loc));
                              await s.save();
                              if (mounted) setState(() {});
                            },
                          )
                        : null,
                    onTap: () => Navigator.pop(ctx, loc),
                  );
                },
              );
            }),
          ),
          actions: [
            TextButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Thêm'),
              onPressed: () async {
                final added = await _addManualLocationDialog();
                if (added != null) {
                  setD(() => s.savedLocations.add(added));
                  await s.save();
                  if (mounted) setState(() {});
                }
              },
            ),
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Đóng')),
          ],
        ),
      ),
    );
    if (chosen != null) _applyLocation(chosen);
  }

  /// Bật camera quét QR, lấy giá trị bỏ vào ô params.
  Future<void> _scanQr() async {
    final value = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const QrScanPage()),
    );
    if (value == null || value.isEmpty) return;
    if (mounted) {
      setState(() {
        _qr.text = value;
        _error = null;
      });
    }
  }

  Future<void> _pickImage() async {
    try {
      final shot = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1080,
        imageQuality: 80,
      );
      if (shot == null) return;
      setState(() => _uploadingImage = true);
      final key = await api.uploadImage(File(shot.path));
      // Copy ảnh ra thư mục bền để preview giữ qua các ngày.
      final dir = await getApplicationDocumentsDirectory();
      final dest =
          '${dir.path}/portrait_${DateTime.now().millisecondsSinceEpoch}.jpg';
      await File(shot.path).copy(dest);
      // Xoá ảnh cũ nếu có.
      final old = s.imageLocalPath;
      if (old != null && old != dest) {
        try {
          File(old).deleteSync();
        } catch (_) {}
      }
      if (mounted) {
        setState(() {
          _imageFileKey = key;
          _imageName = key['filename']?.toString() ?? shot.name;
          _imageFile = File(dest);
        });
        s.imageFileKey = key;
        s.imageName = _imageName;
        s.imageLocalPath = dest;
        await s.save();
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'Ảnh lỗi: $e');
    } finally {
      if (mounted) setState(() => _uploadingImage = false);
    }
  }

  /// Bỏ ảnh đã chọn (bấm X) — xoá luôn bản lưu bền.
  Future<void> _clearImage() async {
    final old = s.imageLocalPath;
    if (old != null) {
      try {
        File(old).deleteSync();
      } catch (_) {}
    }
    setState(() {
      _imageFileKey = null;
      _imageName = null;
      _imageFile = null;
    });
    s.imageFileKey = null;
    s.imageName = null;
    s.imageLocalPath = null;
    await s.save();
  }

  Future<void> _clockAction(String action) async {
    if (_busy) return;
    await _saveParams();
    setState(() {
      _busy = true;
      _result = null;
      _error = null;
      _lastAction = action;
    });
    try {
      final lat = double.tryParse(_lat.text.trim().replaceAll(',', '.'));
      final lng = double.tryParse(_lng.text.trim().replaceAll(',', '.'));
      ClockResult r;
      if (action == 'OUT' && s.clockButtonMode == 'closeAll') {
        // Chế độ "đóng hết": lặp Clock Out tới khi BE hết phiên mở.
        final res = await api.clockOutAll(
          lat: lat,
          lng: lng,
          workplace: _workplace,
          type: _type,
          imageFileKey: _imageFileKey,
        );
        r = res.first;
      } else {
        r = await api.clock(
          action: action,
          lat: lat,
          lng: lng,
          workplace: _workplace,
          type: _type,
          imageFileKey: _imageFileKey,
          comment: _comment.text,
        );
      }
      setState(() => _result = r);
      if (isDailyLimit(r)) await markClockLimitReached(s);
      _refreshToday();
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    // Nút "đang trong ca" theo chế độ chọn trong trang Attendance:
    //  - today    : phiên mở bắt đầu hôm nay (lọc treo qua đêm).
    //  - be/closeAll: theo currentSession BE gốc (còn phiên mở bất kỳ).
    final clockedIn = s.clockButtonMode == 'today'
        ? (_today?.clockedIn ?? false)
        : (_today?.rawClockedIn ?? false);
    final hasToday = _today != null;
    // Hết lượt clock hôm nay → khóa nút. ƯU TIÊN DATA BE: đã có dữ liệu hôm nay
    // thì CHỈ xét BE (số phiên hoàn tất ≥ giới hạn), bỏ qua cờ local — tránh kẹt
    // trạng thái của tài khoản/ngày trước. Chỉ khi chưa có data BE mới tạm dùng
    // cờ local. Đồng nhất với web/widget.
    final limitReached = hasToday
        ? (_today!.completedToday >= kDailyClockLimit)
        : (s.clockLimitDate == todayKey());
    // Đang tải trạng thái lần đầu từ API (chưa có dữ liệu) → chưa cho bấm.
    final firstLoad = !hasToday && _loadingToday;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chấm Công'),
        actions: [
          ...widget.extraActions,
          IconButton(
            tooltip: 'Lịch sử',
            icon: const Icon(Icons.calendar_month_outlined),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => HistoryPage(state: widget.state),
            )),
          ),
          IconButton(
            tooltip: 'Attendance (đối chiếu BE ↔ Local)',
            icon: const Icon(Icons.fact_check_outlined),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => AttendancePage(state: widget.state),
            )),
          ),
          IconButton(
            tooltip: 'Cài đặt',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () async {
              await Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => SettingsPage(state: widget.state),
              ));
              if (mounted) setState(() {}); // áp dụng thay đổi
            },
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // ----- Đồng hồ -----
            Center(
              child: Column(
                children: [
                  Text(_clock,
                      style: t.textTheme.displayMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      )),
                  Text(_date, style: t.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  _statusChip(t, hasToday, clockedIn),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // ----- 1 nút động (giống lib clock in/out) -----
            // Hết lượt hôm nay → khóa nút, hiện "Đã clock hôm nay".
            // Đang trong ca → Clock Out; ngược lại → Clock In.
            _ActionButton(
              label: firstLoad
                  ? 'Đang tải...'
                  : (limitReached
                      ? 'Đã clock hôm nay'
                      : (clockedIn ? 'Clock Out' : 'Clock In')),
              icon: firstLoad
                  ? Icons.hourglass_empty
                  : (limitReached
                      ? Icons.check_circle
                      : (clockedIn ? Icons.logout : Icons.login)),
              color: firstLoad
                  ? Colors.blueGrey
                  : (limitReached
                      ? Colors.grey
                      : (clockedIn ? Colors.orange : Colors.green)),
              busy: _busy || firstLoad,
              onTap: (_busy || firstLoad || limitReached)
                  ? null
                  : () => _clockAction(clockedIn ? 'OUT' : 'IN'),
            ),
            const SizedBox(height: 12),

            // ----- Auto chấm công theo giờ -----
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  title: const Text('Tự chấm công (T2–T6)'),
                  subtitle: Text(
                    'IN ${s.clockInStart.label}–${s.clockInEnd.label}\n'
                    'OUT ${s.clockOutStart.label}–${s.clockOutEnd.label}',
                    style: t.textTheme.bodySmall,
                  ),
                  isThreeLine: true,
                  value: s.autoEnabled,
                  onChanged: (v) async {
                    setState(() => s.autoEnabled = v);
                    await s.save();
                    if (v) _runAuto();
                  },
                ),
              ),
            ),
            const SizedBox(height: 16),

            // ----- Params -----
            Text('Tham số gọi API', style: t.textTheme.titleSmall),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _workplace,
                    decoration: const InputDecoration(
                      labelText: 'workplace',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final w in _workplaces)
                        DropdownMenuItem(value: w, child: Text(w)),
                    ],
                    onChanged: (v) {
                      setState(() => _workplace = v ?? _workplace);
                      _saveParams();
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _type,
                    decoration: const InputDecoration(
                      labelText: 'type',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final ty in _types)
                        DropdownMenuItem(value: ty, child: Text(ty)),
                    ],
                    onChanged: (v) {
                      setState(() => _type = v ?? _type);
                      _saveParams();
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _lat,
                    keyboardType: const TextInputType.numberWithOptions(
                        decimal: true, signed: true),
                    decoration: const InputDecoration(
                      labelText: 'GPS lat',
                      hintText: 'vd 10.7974173',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _lng,
                    keyboardType: const TextInputType.numberWithOptions(
                        decimal: true, signed: true),
                    decoration: const InputDecoration(
                      labelText: 'GPS lng',
                      hintText: 'vd 106.6599348',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _locating ? null : _useCurrentLocation,
                    icon: _locating
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.my_location, size: 18),
                    label: const Text('Hiện tại'),
                  ),
                ),
                IconButton(
                  tooltip: 'Thêm vị trí hiện tại vào danh sách',
                  onPressed: _locating ? null : _addCurrentAsLocation,
                  icon: const Icon(Icons.add_location_alt_outlined),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _locating ? null : _pickDefaultLocation,
                    icon: const Icon(Icons.list, size: 18),
                    label: const Text('Mặc định'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _addressRow(t),
            const SizedBox(height: 12),
            // ----- QR code -----
            TextField(
              controller: _qr,
              decoration: InputDecoration(
                labelText: 'QR code (tuỳ chọn)',
                hintText: 'Bấm nút camera để quét',
                border: const OutlineInputBorder(),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_qr.text.isNotEmpty)
                      IconButton(
                        tooltip: 'Xoá',
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() => _qr.clear()),
                      ),
                    IconButton(
                      tooltip: 'Quét QR',
                      icon: const Icon(Icons.qr_code_scanner),
                      onPressed: _scanQr,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            // ----- Ảnh chân dung -----
            _imagePicker(t),
            const SizedBox(height: 12),
            TextField(
              controller: _comment,
              decoration: const InputDecoration(
                labelText: 'comment (tuỳ chọn)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 20),

            // ----- Kết quả -----
            if (_error != null)
              Card(
                color: t.colorScheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('Lỗi: $_error',
                      style: TextStyle(color: t.colorScheme.onErrorContainer)),
                ),
              ),
            if (_result != null) _resultCard(_result!, t),
          ],
        ),
      ),
    );
  }

  /// Dòng địa chỉ dưới GPS: mặc định → "Địa chỉ công ty"; vị trí hiện tại.
  Widget _addressRow(ThemeData t) {
    final prefix = _defaultLoc ? 'Địa chỉ công ty' : 'Địa chỉ vị trí hiện tại';
    final value = _addrLoading
        ? 'đang tra…'
        : (_address ?? 'không xác định');
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.place_outlined, size: 18, color: t.colorScheme.primary),
        const SizedBox(width: 6),
        Expanded(
          child: Text.rich(
            TextSpan(children: [
              TextSpan(
                text: '$prefix: ',
                style: t.textTheme.bodySmall
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              TextSpan(text: value, style: t.textTheme.bodySmall),
            ]),
          ),
        ),
      ],
    );
  }

  Widget _statusChip(ThemeData t, bool hasToday, bool clockedIn) {
    if (_loadingToday && !hasToday) {
      return const SizedBox(
        height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2));
    }
    if (!hasToday) return const SizedBox.shrink();
    final clockedToday = _today?.clockedToday ?? false;
    final (txt, color) = clockedIn
        ? ('Đang trong ca', Colors.green)
        : clockedToday
            ? ('Đã clock out', Colors.orange)
            : ('Chưa clock in', t.colorScheme.onSurfaceVariant);
    return Chip(
      visualDensity: VisualDensity.compact,
      avatar: Icon(Icons.circle, size: 12, color: color),
      label: Text(txt),
    );
  }

  Widget _imagePicker(ThemeData t) {
    final hasImage = _imageFileKey != null;
    return Card(
      margin: EdgeInsets.zero,
      child: Column(
        children: [
          ListTile(
            leading: _imageFile != null
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: Image.file(
                      _imageFile!,
                      width: 48,
                      height: 48,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) =>
                          const Icon(Icons.photo, color: Colors.green),
                    ),
                  )
                : Icon(hasImage ? Icons.photo : Icons.photo_outlined,
                    color: hasImage ? Colors.green : null),
            title: hasImage
                ? null
                : const Text('Ảnh chân dung (tuỳ chọn)'),
            trailing: _uploadingImage
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (hasImage)
                        IconButton(
                          tooltip: 'Bỏ ảnh',
                          icon: const Icon(Icons.close),
                          onPressed: _clearImage,
                        ),
                      IconButton(
                        tooltip: hasImage ? 'Đổi ảnh' : 'Chọn ảnh',
                        icon: const Icon(Icons.add_photo_alternate_outlined),
                        onPressed: _pickImage,
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _resultCard(ClockResult r, ThemeData t) {
    final ok = r.ok;
    final bg = ok ? Colors.green.withValues(alpha: 0.12) : t.colorScheme.errorContainer;
    // Mặc định thu gọn: chỉ hiện dòng kết quả, bấm vào mới xem response.
    return Card(
      color: bg,
      child: Theme(
        data: t.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: false,
          tilePadding: const EdgeInsets.symmetric(horizontal: 16),
          childrenPadding:
              const EdgeInsets.fromLTRB(16, 0, 16, 16),
          leading: Icon(ok ? Icons.check_circle : Icons.error,
              color: ok ? Colors.green : t.colorScheme.error),
          title: Text('$_lastAction · HTTP ${r.statusCode}',
              style: t.textTheme.titleMedium),
          subtitle: Text('Bấm để xem response', style: t.textTheme.bodySmall),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(r.summary, style: t.textTheme.bodyMedium),
            ),
            const SizedBox(height: 8),
            SelectableText(
              r.rawBody,
              style:
                  t.textTheme.bodySmall?.copyWith(fontFamily: 'monospace'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.busy,
    required this.onTap,
  });
  final String label;
  final IconData icon;
  final Color color;
  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: color,
        disabledBackgroundColor: color.withValues(alpha: 0.3),
        disabledForegroundColor: Colors.white70,
        padding: const EdgeInsets.symmetric(vertical: 20),
      ),
      onPressed: onTap,
      icon: busy
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            )
          : Icon(icon),
      label: Text(label, style: const TextStyle(fontSize: 16)),
    );
  }
}
