import 'dart:math';
import 'package:flutter/material.dart';
import '../data.dart';
import '../state.dart';
import '../ui.dart';

/// Chọn [n] từ nhiễu khác [w]; thiếu thì lấy thêm từ các bài khác.
List<Word> options(Word w, List<Word> pool, int n, Random r) {
  final near = pool.where((x) => x != w).toList()..shuffle(r);
  final all = w.own ? allWords : currentGrade?.words ?? pool;
  final far = all.where((x) => x != w && !pool.contains(x)).toList()..shuffle(r);
  final out = [w];
  for (final x in near.followedBy(far)) { // hai đáp án không được trùng chữ hoặc trùng nghĩa
    if (out.length > n) break;
    if (out.every((y) => y.en.toLowerCase() != x.en.toLowerCase() && y.vi != x.vi && y.say.toLowerCase() != x.say.toLowerCase())) out.add(x);
  }
  return out..shuffle(r);
}

/// Xếp lượt hỏi sao cho mọi từ đều được hỏi và không lặp liền nhau.
List<Word> rounds(List<Word> words, int n, Random r) {
  final out = <Word>[];
  while (out.length < n) {
    final bag = [...words]..shuffle(r);
    if (out.isNotEmpty && bag.length > 1 && bag.first == out.last) bag.add(bag.removeAt(0));
    out.addAll(bag);
  }
  return out.take(n).toList();
}

class ListenGame extends StatefulWidget {
  final String title, letter, doneKey;
  final List<Word> words;
  final int rounds;
  const ListenGame({super.key, required this.title, required this.letter, required this.doneKey, required this.words, required this.rounds});
  @override
  State<ListenGame> createState() => ListenGameState();
}

class ListenGameState extends State<ListenGame> {
  final r = Random();
  late final queue = rounds(widget.words, widget.rounds, r);
  int i = 0;
  late List<Word> opts;
  final wrong = <Word>{};
  bool right = false;
  Word get target => queue[i];

  @override
  void initState() { super.initState(); _deal(); }
  void _deal() {
    opts = options(target, widget.words, 3, r);
    wrong.clear(); right = false;
    Sound.play(target.sound);
  }

  Future<void> pick(Word w) async {
    if (right || wrong.contains(w)) return;
    if (w != target) {
      Sound.sfx('no'); setState(() => wrong.add(w)); Sound.play(target.sound);
      return;
    }
    Sound.sfx('yes');
    setState(() => right = true);
    await Future.delayed(const Duration(milliseconds: 1100));
    if (!mounted) return;
    if (i + 1 == queue.length) { celebrate(context, widget.doneKey); return; }
    setState(() { i++; _deal(); });
  }

  @override
  Widget build(BuildContext context) => Scene(
        title: widget.title, tint: const Color(0xFF9FD8FF),
        child: Column(children: [
          ProgressDots(queue.length, i),
          const SizedBox(height: 14),
          SpeakerButton(onTap: () => Sound.play(target.sound)),
          const SizedBox(height: 10),
          SizedBox(
            height: 50,
            child: right ? WordText(target.en, widget.letter.isEmpty ? '#' : widget.letter, size: 38)
                : Text(target.own ? 'Nghe rồi chọn hình đúng nhé!' : 'Nghe rồi chọn nghĩa đúng nhé!', style: const TextStyle(fontSize: 21, color: ink)),
          ),
          Expanded(
            child: LayoutBuilder(builder: (_, b) {
              final wide = b.maxWidth > b.maxHeight * 1.9;
              final cols = wide ? 4 : 2;
              final s = min((b.maxWidth - 32 - (cols - 1) * 16) / cols, (b.maxHeight - 24 - (4 ~/ cols - 1) * 16) / (4 ~/ cols)).clamp(60.0, 270.0);
              return Center(
                child: SizedBox(
                  width: s * cols + 16 * (cols - 1) + 1,
                  child: Wrap(spacing: 16, runSpacing: 16, children: [for (final w in opts) _card(w, s)]),
                ),
              );
            }),
          ),
        ]),
      );

  Widget _card(Word w, double s) {
    final ok = right && w == target;
    return AnimatedScale(
      duration: const Duration(milliseconds: 250), curve: Curves.easeOutBack, scale: ok ? 1.05 : wrong.contains(w) ? .88 : 1,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200), opacity: wrong.contains(w) || (right && !ok) ? .35 : 1,
        child: SizedBox(
          key: ValueKey('opt-${w.en}'), width: s, height: s,
          child: Squishy(label: w.vi, color: ok ? const Color(0xFF8EE6A8) : Colors.white, onTap: () => pick(w), child: Center(child: WordPicture(w))),
        ),
      ),
    );
  }
}
