import 'dart:math';
import 'package:flutter/material.dart';
import '../data.dart';
import '../state.dart';
import '../ui.dart';

/// Ghép chữ cái thành từ, có chữ mờ làm gợi ý.
class SpellGame extends StatefulWidget {
  final Unit u;
  const SpellGame(this.u, {super.key});
  @override
  State<SpellGame> createState() => SpellGameState();
}

class SpellGameState extends State<SpellGame> {
  int i = 0;
  int filled = 0; // số ký tự đầu đã đúng, tính cả dấu cách
  late List<String> tiles;
  final used = <int>{};
  int? bad;
  late final words = [for (final w in widget.u.words) if (w.own || w.spellable) w];
  Word get word => words[i];
  static final _letter = RegExp('[A-Za-z]');
  void _skip() { while (filled < word.en.length && !_letter.hasMatch(word.en[filled])) { filled++; } }

  @override
  void initState() { super.initState(); _deal(); }
  void _deal() {
    tiles = word.en.replaceAll(RegExp('[^A-Za-z]'), '').split('')..shuffle(Random());
    used.clear(); filled = 0; bad = null;
    Sound.play(word.sound);
  }

  Future<void> tap(int k) async {
    if (used.contains(k) || filled == word.en.length) return;
    if (tiles[k] != word.en[filled]) { Sound.sfx('no'); setState(() => bad = k); return; }
    Sound.sfx('pop');
    setState(() {
      used.add(k); bad = null; filled++;
      _skip();
    });
    if (filled < word.en.length) return;
    Sound.play(word.sound);
    await Future.delayed(const Duration(milliseconds: 1400));
    if (!mounted) return;
    if (i + 1 == words.length) { celebrate(context, widget.u.key('spell')); return; }
    setState(() { i++; _deal(); });
  }

  bool get low => MediaQuery.sizeOf(context).height < 420;

  @override
  Widget build(BuildContext context) => Scene(
        title: 'Ghép chữ', tint: const Color(0xFFA8E6CF),
        child: Column(children: [
          ProgressDots(words.length, i),
          Expanded(
            child: Padding(
              padding: EdgeInsets.all(low ? 4 : 14),
              child: Squishy(label: word.vi, onTap: () => Sound.play(word.sound),
                  child: AspectRatio(aspectRatio: 1, child: WordPicture(word))),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: SizedBox(height: low ? 46 : null, child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(children: [
                for (var k = 0; k < word.en.length; k++)
                  !_letter.hasMatch(word.en[k]) ? SizedBox(width: 24, child: Text(word.en[k], textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Andika', fontSize: 38, color: ink))) : Container(
                    width: 58, height: 68, margin: const EdgeInsets.all(4), alignment: Alignment.center,
                    decoration: BoxDecoration(color: k < filled ? const Color(0xFF8EE6A8) : Colors.white,
                        border: Border.all(color: k == filled ? pink : Colors.transparent, width: 4), borderRadius: BorderRadius.circular(18)),
                    child: Text(word.en[k], style: TextStyle(fontFamily: 'Andika', fontSize: 38, height: 1.2, color: k < filled ? ink : const Color(0xFFE6D5EE))),
                  ),
              ]),
            )),
          ),
          Padding(
            padding: low ? const EdgeInsets.fromLTRB(8, 4, 8, 8) : const EdgeInsets.fromLTRB(12, 18, 12, 26),
            child: Wrap(spacing: low ? 7 : 10, runSpacing: low ? 7 : 12, alignment: WrapAlignment.center, children: [
              for (final (k, t) in tiles.indexed)
                AnimatedScale(
                  key: ValueKey('tile-$k'), duration: const Duration(milliseconds: 180), scale: used.contains(k) ? 0 : bad == k ? .85 : 1,
                  child: Squishy(
                    label: t, radius: 20, color: unitColors[k % unitColors.length], onTap: () => tap(k), padding: EdgeInsets.zero,
                    child: SizedBox(width: low ? 44 : 60, height: low ? 42 : 64, child: Center(child: Text(t, style: TextStyle(fontFamily: 'Andika', fontSize: low ? 27 : 36, height: 1.2, color: Colors.white)))),
                  ),
                ),
            ]),
          ),
        ]),
      );
}
