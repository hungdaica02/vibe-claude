import 'package:flutter/material.dart';
import '../state.dart';
import '../ui.dart';

class StickerScreen extends StatelessWidget {
  const StickerScreen({super.key});
  @override
  Widget build(BuildContext context) => Scene(
        title: 'Sticker của bé', tint: const Color(0xFFB388FF),
        child: ListenableBuilder(
          listenable: Progress.instance,
          builder: (context, _) {
            final have = Progress.instance.stickerCount;
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: ListView(padding: const EdgeInsets.all(16), children: [
                  Text('Cứ $starsPerSticker ngôi sao, bé được một sticker. Bé có $have/${stickers.length} sticker.',
                      textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, color: ink)),
                  const SizedBox(height: 14),
                  Wrap(spacing: 14, runSpacing: 14, alignment: WrapAlignment.center, children: [
                    for (var i = 0; i < stickers.length; i++)
                      Container(
                        width: 112, height: 112, alignment: Alignment.center,
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: i < have ? 1 : .5), borderRadius: BorderRadius.circular(28)),
                        child: i < have
                            ? Art(stickers[i], 82)
                            : ColorFiltered(
                                colorFilter: const ColorFilter.mode(Color(0xFFD9C4E8), BlendMode.srcIn),
                                child: Art(stickers[i], 72)),
                      ),
                  ]),
                  const SizedBox(height: 26),
                  Center(
                    child: TextButton(
                      onPressed: () async {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (c) => AlertDialog(
                            title: const Text('Xoá hết tiến độ?'),
                            content: const Text('Xoá sao, sticker và danh sách bài đã học. Không lấy lại được.'),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Giữ lại')),
                              TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Xoá')),
                            ],
                          ),
                        );
                        if (ok == true) Progress.instance.reset();
                      },
                      child: const Text('Phụ huynh: học lại từ đầu'),
                    ),
                  ),
                ]),
              ),
            );
          },
        ),
      );
}
