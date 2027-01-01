import 'package:flutter/material.dart';
import '../book_bundle.dart';
import '../ui.dart';

class UnlockScreen extends StatefulWidget {
  final Future<void> Function() onOpen;
  const UnlockScreen(this.onOpen, {super.key});
  @override
  State<UnlockScreen> createState() => _UnlockScreenState();
}

class _UnlockScreenState extends State<UnlockScreen> {
  final code = TextEditingController();
  bool busy = false;
  String? error;
  @override
  void dispose() { code.dispose(); super.dispose(); }

  Future<void> open() async {
    if (busy || code.text.trim().isEmpty) return;
    setState(() { busy = true; error = null; });
    await Future.delayed(const Duration(milliseconds: 50)); // kịp vẽ trạng thái chờ
    try {
      if (await openWithCode(code.text)) { await widget.onOpen(); return; }
      error = 'Mã chưa đúng, thử lại nhé.';
    } catch (e) {
      debugPrint('Mở khoá: $e');
      error = 'Không tải được dữ liệu. Kiểm tra mạng rồi thử lại.';
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Scene(
        title: '', home: true,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 420), padding: const EdgeInsets.all(26),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(36)),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Art('unicorn', 110),
                const Text('Bé Học Tiếng Anh', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: pink)),
                const Text('Bố mẹ nhập mã để mở. Chỉ cần nhập một lần trên máy này.',
                    textAlign: TextAlign.center, style: TextStyle(fontSize: 17, color: ink)),
                const SizedBox(height: 18),
                TextField(
                  controller: code, autofocus: true, enabled: !busy, autocorrect: false, textAlign: TextAlign.center, onSubmitted: (_) => open(),
                  style: const TextStyle(fontSize: 22, color: ink),
                  decoration: InputDecoration(labelText: 'Mã mở khoá', errorText: error,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(22)))),
                const SizedBox(height: 18),
                BigButton(busy ? 'Đang mở...' : 'Mở app', onTap: busy ? null : open),
              ]),
            ),
          ),
        ),
      );
}
