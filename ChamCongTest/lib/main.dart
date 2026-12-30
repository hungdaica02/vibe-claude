import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:home_widget/home_widget.dart';
import 'package:window_manager/window_manager.dart';

import 'core/app_state.dart';
import 'core/widget_sync.dart';
import 'ui/desktop_shell.dart';
import 'ui/home_page.dart';
import 'ui/login_page.dart';

bool get _isDesktop =>
    Platform.isWindows || Platform.isMacOS || Platform.isLinux;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Widget ngoài màn hình chỉ có trên Android/iOS. Không còn alarm/timer nền:
  // auto chỉ chạy khi app đang mở (xem HomePage / DesktopShell).
  if (Platform.isAndroid || Platform.isIOS) {
    HomeWidget.registerInteractivityCallback(clockWidgetBackground);
  }
  if (_isDesktop) {
    await windowManager.ensureInitialized();
    const opts = WindowOptions(
      size: Size(440, 720), // cỡ cho màn đăng nhập; thu nhỏ sau khi login
      center: true,
      title: 'Chấm Công',
      titleBarStyle: TitleBarStyle.normal,
    );
    windowManager.waitUntilReadyToShow(opts, () async {
      await windowManager.show();
      await windowManager.focus();
    });
  }
  final state = AppState()..init();
  runApp(ChamCongApp(state: state));
}

class ChamCongApp extends StatelessWidget {
  const ChamCongApp({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF00B4D8);
    return MaterialApp(
      title: 'Chấm Công',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: seed, useMaterial3: true),
      darkTheme: ThemeData(
        colorSchemeSeed: seed,
        brightness: Brightness.dark,
        useMaterial3: true,
      ),
      home: ListenableBuilder(
        listenable: state,
        builder: (context, _) {
          if (!state.ready) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          if (!state.blazeup.isLoggedIn) return LoginPage(state: state);
          // Desktop: cửa sổ nhỏ gọn + nút chọn 4 view. Mobile: trang đầy đủ.
          return _isDesktop
              ? DesktopShell(state: state)
              : HomePage(state: state);
        },
      ),
    );
  }
}
