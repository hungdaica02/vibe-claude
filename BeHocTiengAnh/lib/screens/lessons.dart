import 'dart:math';
import 'package:flutter/material.dart';
import '../daily.dart';
import '../data.dart';
import '../state.dart';
import '../ui.dart';

/// Bảng ô caro mọi bài học của lớp: bài đã học tô đậm, chưa học để mờ. Bấm ô nào thì học bài đó.
class LessonsScreen extends StatefulWidget {
  final Grade g;
  const LessonsScreen(this.g, {super.key});
  @override
  State<LessonsScreen> createState() => _LessonsScreenState();
}

class _LessonsScreenState extends State<LessonsScreen> {
  late final day = Daily.open(widget.g);
  ScrollController? scroll;
  static const tall = 118.0;
  @override
  void dispose() { scroll?.dispose(); super.dispose(); }

  void _open(int no) {
    final past = day.isLearned(no);
    if (!past) day.choose(no);
    Navigator.pushNamed(context, '/g/${widget.g.no}/today${past ? '/$no' : ''}').then((_) { if (mounted) setState(day.reload); });
  }

  @override
  Widget build(BuildContext context) => Scene(
        title: 'Danh sách bài học lớp ${widget.g.no}', tint: const Color(0xFFA9D3FF),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Column(children: [
                Wrap(alignment: WrapAlignment.center, spacing: 18, runSpacing: 4, children: [
                  _note(_cell(1, true, false).$1, 'Đã học ${day.learned.length}/${day.total} bài'),
                  _note(const Color(0xFFFFC93C), 'Đang học: bài ${day.current.no}'),
                  _note(_cell(0, false, false).$1, 'Chưa học'),
                ]),
                const SizedBox(height: 10),
                Expanded(
                  child: LayoutBuilder(builder: (_, b) {
                    final cols = max(3, b.maxWidth ~/ 150), rows = (day.total / cols).ceil();
                    // Mở ra là thấy ngay bài đang học.
                    scroll ??= ScrollController(initialScrollOffset:
                        max(0, min(((day.current.no - 1) ~/ cols) * tall - b.maxHeight / 3, rows * tall - b.maxHeight)));
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: GridView.builder(
                        controller: scroll, padding: EdgeInsets.zero, itemCount: day.total,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cols, mainAxisExtent: tall),
                        itemBuilder: (_, i) => _tile(i + 1, (i ~/ cols + i % cols).isEven),
                      ),
                    );
                  }),
                ),
              ]),
            ),
          ),
        ),
      );

  Widget _note(Color c, String s) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 22, height: 22, decoration: BoxDecoration(color: c, border: Border.all(color: ink.withValues(alpha: .35)), borderRadius: BorderRadius.circular(5))),
        const SizedBox(width: 7), Text(s, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: ink)),
      ]);

  /// Màu nền và màu chữ của ô.
  (Color, Color) _cell(int no, bool done, bool even) => done
      ? (even ? const Color(0xFFD6336C) : const Color(0xFF8E3FC7), Colors.white)
      : no == day.current.no ? (const Color(0xFFFFC93C), ink)
      : (even ? const Color(0xFFFDF3F8) : const Color(0xFFECE6F5), const Color(0xFF94849F));

  Widget _tile(int no, bool even) {
    final done = day.isLearned(no), now = no == day.current.no && !done;
    final (back, text) = _cell(no, done, even);
    return Semantics(
      button: true, label: 'Bài $no, ${done ? 'đã học' : now ? 'đang học' : 'chưa học'}',
      child: RemoteTap(
        radius: 0, autofocus: no == day.current.no, onTap: () => _open(no),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque, onTap: () { Sound.stop(); _open(no); },
          child: Container(
            color: back, padding: const EdgeInsets.fromLTRB(6, 6, 6, 4),
            child: Column(children: [
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text('Bài $no', style: TextStyle(fontSize: 22, height: 1.3, fontWeight: done || now ? FontWeight.w800 : FontWeight.w600, color: text)),
                if (done) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.check_circle_rounded, size: 20, color: Colors.white)),
              ]),
              Expanded(child: Center(child: Text(day.lesson(no).words.take(3).join(', '), maxLines: 3, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontFamily: 'Andika', fontSize: 15, height: 1.25, color: text)))),
            ]),
          ),
        ),
      ),
    );
  }
}
