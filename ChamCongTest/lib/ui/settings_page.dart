import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import '../core/app_state.dart';
import '../core/auto_clock.dart';
import '../core/notifier.dart';
import '../core/settings.dart';
import '../core/widget_sync.dart' show resetClockWidget;

/// Chỉnh khung giờ auto clock in/out và giờ nhắc (local notification).
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.state});
  final AppState state;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  AppSettings get s => widget.state.settings;

  Future<void> _pick(Hm current, ValueChanged<Hm> onPicked) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: current.tod,
    );
    if (picked != null) {
      setState(() => onPicked(Hm.fromTod(picked)));
      await s.save();
    }
  }

  Widget _timeTile(String title, Hm value, ValueChanged<Hm> onPicked,
      {String? subtitle}) {
    return ListTile(
      title: Text(title),
      subtitle: subtitle != null ? Text(subtitle) : null,
      trailing: OutlinedButton(
        onPressed: () => _pick(value, onPicked),
        child: Text(value.label, style: const TextStyle(fontSize: 16)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Cài đặt')),
      body: SafeArea(
        child: ListView(
          children: [
            _header(t, 'Khung giờ auto clock IN'),
            _timeTile('Từ', s.clockInStart, (v) => s.clockInStart = v),
            _timeTile('Đến', s.clockInEnd, (v) => s.clockInEnd = v),
            const Divider(),
            _header(t, 'Khung giờ auto clock OUT'),
            _timeTile('Từ', s.clockOutStart, (v) => s.clockOutStart = v),
            _timeTile('Đến', s.clockOutEnd, (v) => s.clockOutEnd = v),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                'Auto chọn một thời điểm ngẫu nhiên trong khung giờ, chỉ T2–T6.',
                style: t.textTheme.bodySmall
                    ?.copyWith(color: t.colorScheme.onSurfaceVariant),
              ),
            ),
            const Divider(),
            _header(t, 'Nhắc chấm công (local notification)'),
            SwitchListTile(
              title: const Text('Bật nhắc'),
              subtitle: const Text('Đẩy thông báo nhắc clock in / clock out'),
              value: s.notifyEnabled,
              onChanged: (v) async {
                setState(() => s.notifyEnabled = v);
                await s.save();
                if (v) await Notifier.instance.requestPermission();
                await Notifier.instance.reschedule(s);
              },
            ),
            _timeTile(
              'Nhắc clock in lúc',
              s.notifyInAt,
              (v) => s.notifyInAt = v,
            ),
            _timeTile(
              'Nhắc clock out lúc',
              s.notifyOutAt,
              (v) => s.notifyOutAt = v,
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton.tonalIcon(
                onPressed: () async {
                  await Notifier.instance.requestPermission();
                  await Notifier.instance.reschedule(s);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                        content: Text('Đã đặt lại lịch nhắc')));
                  }
                },
                icon: const Icon(Icons.notifications_active_outlined),
                label: const Text('Áp dụng & đặt lại lịch nhắc'),
              ),
            ),
            const Divider(),
            _header(t, 'Tài khoản'),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Text(
                widget.state.blazeup.email.isEmpty
                    ? 'Đang đăng nhập'
                    : 'Đang đăng nhập: ${widget.state.blazeup.email}'
                        '${widget.state.blazeup.tenantName.isNotEmpty ? ' · ${widget.state.blazeup.tenantName}' : ''}',
                style: t.textTheme.bodySmall
                    ?.copyWith(color: t.colorScheme.onSurfaceVariant),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: t.colorScheme.error,
                  foregroundColor: t.colorScheme.onError,
                ),
                onPressed: _logout,
                icon: const Icon(Icons.logout),
                label: const Text('Đăng xuất'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Đăng xuất?'),
        content: const Text(
            'Thoát tài khoản hiện tại để đăng nhập lại. Xoá phiên + mật khẩu đã lưu trên máy này.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Huỷ')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Đăng xuất')),
        ],
      ),
    );
    if (ok != true) return;
    await widget.state.blazeup.logout();
    // Xoá sạch MỌI data account-scoped còn sót để không dính tài khoản trước:
    // - cờ "hết lượt clock hôm nay" (local)
    // - ảnh đã upload (imageFileKey/imageName) của account cũ (sai tenant)
    // data thật sẽ lấy lại từ BE sau khi đăng nhập lại.
    widget.state.settings.clockLimitDate = '';
    widget.state.settings.imageFileKey = null;
    widget.state.settings.imageName = null;
    try {
      await widget.state.settings.save();
    } catch (_) {}
    // Xoá trạng thái auto-clock ("đã auto-clock hôm nay") của account cũ.
    try {
      await AutoClock.instance.reset();
    } catch (_) {}
    // Xoá sạch dữ liệu widget ngoài (giờ/trạng thái của tài khoản cũ).
    await resetClockWidget();
    // Desktop: cửa sổ đang ở cỡ widget nhỏ → phóng lại cỡ màn đăng nhập.
    if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
      try {
        await windowManager.setSize(const Size(440, 720));
        await windowManager.setTitle('Chấm Công');
        await windowManager.center();
      } catch (_) {}
    }
    widget.state.changed(); // main rebuild → về LoginPage
    if (!mounted) return;
    // Đóng mọi trang đã push (Settings, ...) để lộ root (giờ là LoginPage).
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  Widget _header(ThemeData t, String text) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(text,
            style: t.textTheme.titleSmall
                ?.copyWith(color: t.colorScheme.primary)),
      );
}
