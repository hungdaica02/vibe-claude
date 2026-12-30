import 'package:flutter/foundation.dart';

import 'auto_clock.dart';
import 'blazeup_api.dart';
import 'notifier.dart';
import 'settings.dart';

/// State tối giản: giữ phiên BlazeUp, cấu hình, và cờ sẵn sàng khi mở app.
class AppState extends ChangeNotifier {
  final blazeup = BlazeupApi();
  final settings = AppSettings();
  bool ready = false;

  Future<void> init() async {
    await settings.load();
    await AutoClock.instance.load();
    await blazeup.restore();
    // Lên lịch nhắc theo settings (không chặn mở app nếu lỗi).
    Notifier.instance.reschedule(settings).catchError((_) {});
    ready = true;
    notifyListeners();
  }

  void changed() => notifyListeners();
}
