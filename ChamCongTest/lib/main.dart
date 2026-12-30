import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:home_widget/home_widget.dart';

import 'core/app_state.dart';
import 'core/widget_sync.dart';
import 'ui/home_page.dart';
import 'ui/login_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Widget ngoài màn hình chỉ có trên Android/iOS. Không còn alarm/timer nền:
  // auto chỉ chạy khi app đang mở (xem HomePage).
  if (Platform.isAndroid || Platform.isIOS) {
    HomeWidget.registerInteractivityCallback(clockWidgetBackground);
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
          return state.blazeup.isLoggedIn
              ? HomePage(state: state)
              : LoginPage(state: state);
        },
      ),
    );
  }
}
