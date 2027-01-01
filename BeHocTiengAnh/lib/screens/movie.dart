import 'dart:math';
import 'package:flutter/material.dart';
import '../data.dart';
import '../state.dart';
import '../ui.dart';

/// "Phim" hoạt hình dựng trong app: hình từ vựng nhảy múa theo bài vè, bài hát của sách.
class MovieScreen extends StatefulWidget {
  final Unit u;
  const MovieScreen(this.u, {super.key});
  @override
  State<MovieScreen> createState() => _MovieScreenState();
}

class _MovieScreenState extends State<MovieScreen> with TickerProviderStateMixin {
  late final clock = AnimationController.unbounded(vsync: this);
  late final curtain = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  bool started = false;
  Unit get u => widget.u;

  void start(int offset) {
    setState(() => started = true);
    curtain.forward();
    clock.value = 0;
    clock.animateTo(600, duration: const Duration(seconds: 600));
    Sound.play('book/audio/t${u.track + offset}.mp3');
  }

  @override
  void initState() { super.initState(); Sound.playing.addListener(_ended); }
  void _ended() {
    if (Sound.playing.value == null && started && mounted) { clock.stop(); setState(() {}); }
  }
  @override
  void dispose() {
    Sound.playing.removeListener(_ended);
    clock.dispose(); curtain.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scene(
        title: 'Rạp phim', tint: u.color,
        child: Column(children: [
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 860, maxHeight: 560),
                  child: ClipRRect(borderRadius: BorderRadius.circular(32), child: _stage()),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 16, 12, 22),
            child: Wrap(spacing: 12, runSpacing: 14, alignment: WrapAlignment.center, children: [
              BigButton('Bài vè', art: 'microphone', color: const Color(0xFFB388FF), onTap: () => start(1)),
              BigButton('Bài hát', art: 'musical_notes', color: const Color(0xFF4DB6E8), onTap: () => start(4)),
              BigButton('Xong', art: 'star', onTap: started ? () => celebrate(context, '${u.no}/movie') : null),
            ]),
          ),
        ]),
      );

  Widget _stage() => LayoutBuilder(builder: (context, b) {
        final w = b.maxWidth, h = b.maxHeight;
        return AnimatedBuilder(
          animation: Listenable.merge([clock, curtain]),
          builder: (_, _) {
            final t = clock.value;
            final scene = (t / 2.4).floor();
            final p = (t / 2.4) % 1;
            final word = u.words[scene % u.words.length];
            final big = min(w * .62, h * .56);
            final enter = Curves.elasticOut.transform((p * 2.2).clamp(0, 1));
            final beat = sin(t * 2 * pi * 1.0);
            return Stack(clipBehavior: Clip.hardEdge, children: [
              Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
                  begin: Alignment.topCenter, end: Alignment.bottomCenter,
                  colors: [Color.lerp(const Color(0xFFBDE7FF), u.color, .15 + .15 * (scene % 2))!, const Color(0xFFFFF0F7)])))),
              Positioned(right: w * .06, top: h * .05, child: Transform.rotate(angle: t * .3, child: Art('sun_with_face', h * .17))),
              for (var i = 0; i < 3; i++)
                Positioned(left: ((t * 18 + i * w * .45) % (w + 160)) - 150, top: h * (.04 + .09 * i), child: Art('cloud', 110 - i * 14.0)),
              Positioned(left: -w * .1, right: -w * .1, bottom: -h * .22, height: h * .44,
                  child: const DecoratedBox(decoration: BoxDecoration(color: Color(0xFFA8E6B0), borderRadius: BorderRadius.all(Radius.elliptical(900, 260))))),
              for (var i = 0; i < 6; i++)
                Positioned(left: w * (.02 + i * .18), bottom: h * .01,
                    child: Transform.rotate(alignment: Alignment.bottomCenter, angle: sin(t * 3 + i) * .14,
                        child: Art(i.isEven ? 'tulip' : 'sunflower', h * .12))),
              for (var i = 0; i < 7; i++)
                Positioned(left: w * ((i * .149 + .05) % 1) + sin(t * 2 + i) * 14, bottom: h * ((t * .12 + i * .17) % 1.1),
                    child: Opacity(opacity: .75, child: Art(const ['musical_notes', 'sparkling_heart', 'sparkles'][i % 3], 30))),
              Positioned(left: 8, bottom: h * .08 + beat.abs() * h * .05,
                  child: Transform.rotate(angle: beat * .14, child: Art('rabbit_face', h * .2))),
              Positioned(right: 8, bottom: h * .08 + (1 - beat.abs()) * h * .05,
                  child: Transform.rotate(angle: -beat * .14, child: Art('unicorn', h * .2))),
              Positioned(
                left: 0, right: 0, top: h * .12,
                child: Center(
                  child: Transform.translate(
                    offset: Offset((1 - enter) * w * (scene.isEven ? -.6 : .6), 0),
                    child: Transform.rotate(
                      angle: beat * .07,
                      child: Transform.scale(
                        scale: 1 + beat * .03,
                        child: Container(width: big, height: big, padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(34), border: Border.all(color: u.color, width: 6)),
                            child: WordPicture(word)),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0, right: 0, top: h * .12 + big + h * .03,
                child: Center(child: Container(
                  height: h * .15, padding: const EdgeInsets.symmetric(horizontal: 26),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(40)),
                  child: WordText(word.en, u.letter, size: 44))),
              ),
              for (final left in [true, false])
                Positioned(
                  left: left ? -w * .5 * curtain.value * .96 : null, right: left ? null : -w * .5 * curtain.value * .96,
                  top: 0, bottom: 0, width: w * .5 + 1,
                  child: const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
                      colors: [Color(0xFFFF6FAE), Color(0xFFFF9CC8), Color(0xFFFF6FAE), Color(0xFFFF9CC8), Color(0xFFFF6FAE)]))),
                ),
              if (!started)
                Center(child: Squishy(label: 'Xem phim', radius: 90, padding: const EdgeInsets.all(20), onTap: () => start(1),
                    child: const Icon(Icons.play_arrow_rounded, size: 86, color: pink))),
            ]);
          },
        );
      });
}
