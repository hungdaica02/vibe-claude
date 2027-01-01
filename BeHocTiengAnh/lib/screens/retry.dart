import 'package:flutter/material.dart';
import '../ui.dart';

/// Hiện khi chưa tải được dữ liệu (thường do mất mạng).
class RetryScreen extends StatelessWidget {
  final VoidCallback onRetry;
  const RetryScreen(this.onRetry, {super.key});
  @override
  Widget build(BuildContext context) => Scene(
        title: '', home: true,
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Art('unicorn', 110),
            const Text('Chưa tải được bài học. Kiểm tra mạng nhé!',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 20, color: ink)),
            const SizedBox(height: 18),
            BigButton('Thử lại', onTap: onRetry),
          ]),
        ),
      );
}
