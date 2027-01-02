import 'dart:math';
import 'package:flutter/material.dart';
import '../data.dart';
import '../state.dart';
import '../ui.dart';

/// Lật thẻ tìm cặp hình và chữ.
class MemoryGame extends StatefulWidget {
  final Unit u;
  const MemoryGame(this.u, {super.key});
  @override
  State<MemoryGame> createState() => MemoryGameState();
}

class MemoryGameState extends State<MemoryGame> {
  late final List<(Word, bool)> cards = [for (final w in widget.u.words) ...[(w, true), (w, false)]]..shuffle(Random());
  final open = <int>[];
  final done = <Word>{};

  Future<void> flip(int i) async {
    if (open.length == 2 || open.contains(i) || done.contains(cards[i].$1)) return;
    Sound.play(cards[i].$1.sound);
    setState(() => open.add(i));
    if (open.length < 2) return;
    final same = cards[open[0]].$1 == cards[open[1]].$1;
    await Future.delayed(Duration(milliseconds: same ? 500 : 1100));
    if (!mounted) return;
    if (same) Sound.sfx('yes');
    setState(() { if (same) done.add(cards[i].$1); open.clear(); });
    if (done.length == widget.u.words.length) {
      await Future.delayed(const Duration(milliseconds: 800));
      if (mounted) celebrate(context, widget.u.key('memory'));
    }
  }

  @override
  Widget build(BuildContext context) => Scene(
        title: 'Lật thẻ', tint: const Color(0xFFD0B3FF),
        child: Column(children: [
          const Text('Tìm cặp thẻ giống nhau!', style: TextStyle(fontSize: 21, color: ink)),
          Expanded(
            child: LayoutBuilder(builder: (_, b) {
              final n = cards.length;
              final cols = b.maxWidth > b.maxHeight ? n ~/ 2 : n > 8 ? 3 : 2;
              final rows = (n / cols).ceil();
              final s = min((b.maxWidth - 32 - 14 * (cols - 1)) / cols, (b.maxHeight - 30 - 14 * (rows - 1)) / rows).clamp(50.0, 220.0);
              return Center(
                child: SizedBox(
                  width: s * cols + 14 * (cols - 1) + 1,
                  child: Wrap(spacing: 14, runSpacing: 14, children: [for (var i = 0; i < n; i++) _card(i, s)]),
                ),
              );
            }),
          ),
        ]),
      );

  Widget _card(int i, double s) {
    final (w, pic) = cards[i];
    final ok = done.contains(w), up = ok || open.contains(i);
    return SizedBox(
      key: ValueKey('card-$i'), width: s, height: s,
      child: Semantics(
        button: true, label: up ? w.en : 'Thẻ úp ${i + 1}',
        child: GestureDetector(
          onTap: () => flip(i),
          child: RemoteTap(onTap: () => flip(i), radius: 24, child: TweenAnimationBuilder<double>(
            tween: Tween(end: up ? 1 : 0), duration: const Duration(milliseconds: 320),
            builder: (_, v, _) {
              final front = v > .5;
              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()..setEntry(3, 2, .001)..rotateY((front ? v - 1 : v) * pi),
                child: Container(
                  padding: const EdgeInsets.all(10), alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: front ? (ok ? const Color(0xFFD5F8DF) : Colors.white) : const Color(0xFFFF9CC8),
                    borderRadius: BorderRadius.circular(26), border: Border.all(color: ok ? const Color(0xFF6ED58D) : Colors.white, width: 5)),
                  child: !front ? Art('cherry_blossom', s * .55) : pic ? WordPicture(w) : WordText(w.en, widget.u.letter, size: 40),
                ),
              );
            },
          )),
        ),
      ),
    );
  }
}
