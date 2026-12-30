import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Ghi log ra file ở thư mục ngoài của app
/// (/storage/emulated/0/Android/data/[pkg]/files/bg_log.txt) để quan sát được
/// qua `adb pull` KỂ CẢ khi app đã bị kill — dùng kiểm chứng isolate nền có
/// thực sự chạy & gọi API khi app đóng hay không.
Future<void> bgLog(String m) async {
  try {
    // Bộ nhớ trong (luôn tồn tại, đọc qua `adb run-as` ở bản debug).
    final dir = await getApplicationDocumentsDirectory();
    final f = File('${dir.path}/bg_log.txt');
    final n = DateTime.now();
    String two(int x) => x.toString().padLeft(2, '0');
    final ts =
        '${n.year}-${two(n.month)}-${two(n.day)} ${two(n.hour)}:${two(n.minute)}:${two(n.second)}';
    await f.writeAsString('[$ts] $m\n', mode: FileMode.append, flush: true);
  } catch (_) {}
}
