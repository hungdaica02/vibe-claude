import 'dart:math';
import 'package:flutter/material.dart';
import '../data.dart';
import '../state.dart';
import '../ui.dart';
import 'listen.dart' show options, rounds;

/// Bong bóng bay lên, bé nghe và chạm vỡ đúng quả có hình của từ.
class BubbleGame extends StatefulWidget {
  final Unit u;
  const BubbleGame(this.u, {super.key});
  @override
  State<BubbleGame> createState() => BubbleGameState();
}

class BubbleGameState extends State<BubbleGame> with SingleTickerProviderStateMixin {
  final r = Random();
  late final c = AnimationController(vsync: this, duration: const Duration(seconds: 9))..repeat();
  late final queue = rounds(widget.u.words, 8, r);
  int i = 0;
  late List<Word> opts;
  Word? popped, shake;
  Word get target => queue[i];

  @override
  void initState() { super.initState(); _deal(); }
  void _deal() { opts = options(target, widget.u.words, 3, r); popped = null; shake = null; Sound.play(target.sound); }
  @override
  void dispose() { c.dispose(); super.dispose(); }

  Future<void> tap(Word w) async {
    if (popped != null) return;
    if (w != target) { setState(() => shake = w); Sound.sfx('no'); Sound.play(target.sound); return; }
    Sound.sfx('pop');
    setState(() => popped = w);
    await Future.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    if (i + 1 == queue.length) { celebrate(context, widget.u.key('bubble')); return; }
    setState(() { i++; _deal(); });
  }

  static const tints = [Color(0xFFFF9CC8), Color(0xFFB9A0FF), Color(0xFF8AD4FF), Color(0xFFFFC98A)];

  @override
  Widget build(BuildContext context) => Scene(
        title: 'Bong bóng', tint: const Color(0xFF8AD4FF),
        child: Column(children: [
          ProgressDots(queue.length, i),
          const SizedBox(height: 10),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            SpeakerButton(size: 60, onTap: () => Sound.play(target.sound)),
            const SizedBox(width: 14),
            Flexible(child: WordText(target.en, widget.u.letter, size: 40)),
          ]),
          Expanded(
            child: ClipRect(
              child: LayoutBuilder(builder: (_, b) {
                final lane = min(b.maxWidth, 900.0) / 4, left = (b.maxWidth - lane * 4) / 2;
                final s = min(lane * 1.12, 190.0);
                return AnimatedBuilder(
                  animation: c,
                  builder: (_, _) => Stack(children: [
                    for (final (k, w) in opts.indexed)
                      Builder(builder: (_) {
                        final t = (c.value + const [.15, .62, .38, .85][k]) % 1;
                        return Positioned(
                          key: ValueKey('bub-${w.en}'),
                          left: left + lane * k + (lane - s) / 2 + sin((t * 3 + k) * 2 * pi) * 8,
                          top: b.maxHeight - t * (b.maxHeight + s * 1.25),
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTapDown: (_) => tap(w), child: RemoteTap(onTap: () => tap(w), radius: s, child: _bubble(w, s, tints[k]))),
                        );
                      }),
                  ]),
                );
              }),
            ),
          ),
        ]),
      );

  Widget _bubble(Word w, double s, Color tint) {
    final gone = popped == w;
    return SizedBox(
      width: s, height: s * 1.2,
      child: Stack(alignment: Alignment.topCenter, children: [
        if (gone) Art('sparkles', s),
        AnimatedScale(
          duration: const Duration(milliseconds: 220), scale: gone ? 0 : shake == w ? .86 : 1,
          child: Container(
            width: s, height: s, padding: EdgeInsets.all(s * .17),
            decoration: BoxDecoration(shape: BoxShape.circle,
              gradient: RadialGradient(center: const Alignment(-.35, -.45), colors: [Colors.white, tint]),
              border: Border.all(color: Colors.white, width: 4)),
            child: w.image == null ? Center(child: FittedBox(fit: BoxFit.scaleDown, child: SizedBox(width: 130, child: Text(w.vi, textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 21, height: 1.15, fontWeight: FontWeight.w700, color: ink)))))
                : ClipOval(child: Image.asset(w.image!, fit: w.own ? BoxFit.cover : BoxFit.contain, semanticLabel: w.vi)),
          ),
        ),
      ]),
    );
  }
}
