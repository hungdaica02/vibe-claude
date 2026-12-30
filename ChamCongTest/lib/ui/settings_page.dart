import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/notifier.dart';
import '../core/settings.dart';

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
          ],
        ),
      ),
    );
  }

  Widget _header(ThemeData t, String text) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(text,
            style: t.textTheme.titleSmall
                ?.copyWith(color: t.colorScheme.primary)),
      );
}
