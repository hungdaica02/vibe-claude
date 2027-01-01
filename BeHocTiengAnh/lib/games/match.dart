import 'dart:math';
import 'package:flutter/material.dart';
import '../data.dart';
import '../state.dart';
import '../ui.dart';

/// Kéo thẻ chữ thả vào hình tương ứng (chạm chữ rồi chạm hình cũng được).
class MatchGame extends StatefulWidget {
  final Unit u;
  const MatchGame(this.u, {super.key});
  @override
  State<MatchGame> createState() => MatchGameState();
}

class MatchGameState extends State<MatchGame> {
  final r = Random();
  late final pics = [...widget.u.words]..shuffle(r);
  late final tags = [...widget.u.words]..shuffle(r);
  final done = <Word>{};
  Word? picked;

  void grab(Word w) { Sound.play(w.sound); setState(() => picked = w); }
  Future<void> drop(Word tag, Word pic) async {
    if (done.contains(pic)) return;
    setState(() => picked = null);
    if (tag != pic) { Sound.sfx('no'); return; }
    Sound.sfx('yes'); Sound.play(pic.sound);
    setState(() => done.add(pic));
    if (done.length < pics.length) return;
    await Future.delayed(const Duration(milliseconds: 1200));
    if (mounted) celebrate(context, widget.u.key('match'));
  }

  @override
  Widget build(BuildContext context) => Scene(
        title: 'Kéo thả', tint: const Color(0xFFFFC98A),
        child: Column(children: [
          Text(widget.u.grade == 1 ? 'Kéo chữ vào đúng hình nhé!' : 'Kéo chữ vào đúng ô nhé!', style: const TextStyle(fontSize: 21, color: ink)),
          Expanded(
            child: LayoutBuilder(builder: (_, b) {
              final cols = b.maxWidth > b.maxHeight * 1.5 ? pics.length : pics.length > 4 && b.maxWidth > 480 ? 3 : 2;
              final rows = (pics.length / cols).ceil();
              final s = min((b.maxWidth - 32 - 16 * (cols - 1)) / cols, (b.maxHeight - 20 - 16 * (rows - 1)) / rows - 44).clamp(56.0, 240.0);
              return Center(
                child: SingleChildScrollView(child: SizedBox(
                  width: s * cols + 16 * (cols - 1) + 1,
                  child: Wrap(alignment: WrapAlignment.center, spacing: 16, runSpacing: 16, children: [for (final w in pics) _pic(w, s)]),
                )),
              );
            }),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
            child: Wrap(spacing: 12, runSpacing: widget.u.words.length > 4 ? 10 : 14, alignment: WrapAlignment.center, children: [
              for (final w in tags)
                if (!done.contains(w))
                  Draggable<Word>(
                    key: ValueKey('tag-${w.en}'), data: w, onDragStarted: () => grab(w),
                    feedback: Material(color: Colors.transparent, child: _tag(w, true)),
                    childWhenDragging: Opacity(opacity: .25, child: _tag(w, false)),
                    child: Squishy(
                      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 8), label: w.en,
                      color: picked == w ? const Color(0xFFFFD6E8) : Colors.white, onTap: () => grab(w),
                      child: Text(w.en, style: TextStyle(fontFamily: 'Andika', fontSize: w.en.length > 12 ? 19 : w.own ? 28 : 23, height: 1.3, color: ink))),
                  ),
            ]),
          ),
        ]),
      );

  Widget _tag(Word w, bool up) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
        decoration: BoxDecoration(color: up ? const Color(0xFFFFD6E8) : Colors.white, borderRadius: BorderRadius.circular(28)),
        child: Text(w.en, style: TextStyle(fontFamily: 'Andika', fontSize: w.en.length > 12 ? 19 : w.own ? 28 : 23, height: 1.3, color: ink)));

  Widget _pic(Word w, double s) => DragTarget<Word>(
        key: ValueKey('pic-${w.en}'),
        onAcceptWithDetails: (d) => drop(d.data, w),
        builder: (_, over, _) {
          final ok = done.contains(w);
          return Squishy(
            label: w.vi, padding: const EdgeInsets.all(8),
            color: ok ? const Color(0xFF8EE6A8) : over.isNotEmpty ? const Color(0xFFFFD6E8) : Colors.white,
            onTap: () => picked != null ? drop(picked!, w) : null,
            child: SizedBox(
              width: s - 16, height: s + 28,
              child: Column(children: [
                Expanded(child: WordPicture(w)),
                SizedBox(height: 38, child: ok ? WordText(w.en, widget.u.letter, size: 26)
                    : Container(margin: const EdgeInsets.only(top: 6), decoration: BoxDecoration(color: softPink, borderRadius: BorderRadius.circular(16)))),
              ]),
            ),
          );
        },
      );
}
