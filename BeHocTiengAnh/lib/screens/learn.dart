import 'package:flutter/material.dart';
import '../data.dart';
import '../state.dart';
import '../ui.dart';

/// Thẻ từ rồi tới thẻ mẫu câu (đọc bằng track mẫu câu của sách).
class LearnScreen extends StatefulWidget {
  final Unit u;
  const LearnScreen(this.u, {super.key});
  @override
  State<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends State<LearnScreen> {
  int i = 0;
  Unit get u => widget.u;
  bool get sentence => i == u.words.length;
  String get sound => sentence ? u.patternSound : u.words[i].sound;
  @override
  void initState() { super.initState(); Sound.play(sound); }
  void go(int d) { setState(() => i += d); Sound.play(sound); }

  @override
  Widget build(BuildContext context) => Scene(
        title: 'Học từ mới', tint: u.color,
        child: Column(children: [
          ProgressDots(u.words.length + 1, i),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560, maxHeight: 620),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 350), switchInCurve: Curves.easeOutBack,
                    transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                    child: Squishy(
                      key: ValueKey(i), radius: 40, padding: const EdgeInsets.all(20), onTap: () => Sound.play(sound),
                      child: SizedBox(width: double.infinity, child: sentence ? _sentence() : _word(u.words[i])),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 22),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Squishy(label: 'Từ trước', padding: const EdgeInsets.all(10), onTap: i == 0 ? null : () => go(-1),
                  child: Icon(Icons.chevron_left_rounded, size: 40, color: i == 0 ? Colors.black12 : pink)),
              const SizedBox(width: 20),
              SpeakerButton(onTap: () => Sound.play(sound)),
              const SizedBox(width: 20),
              Squishy(label: sentence ? 'Xong' : 'Từ tiếp', color: sentence ? pink : Colors.white, padding: const EdgeInsets.all(10),
                  onTap: () => sentence ? celebrate(context, u.key('learn')) : go(1),
                  child: Icon(sentence ? Icons.check_rounded : Icons.chevron_right_rounded, size: 40, color: sentence ? Colors.white : pink)),
            ]),
          ),
        ]),
      );

  Widget _word(Word w) => LayoutBuilder(builder: (_, b) {
        final text = [
          ConstrainedBox(constraints: BoxConstraints(maxWidth: b.maxWidth), child: WordText(w.en, u.letter, size: 64)),
          Text(w.own || w.ipa.isEmpty ? w.ipa : '/${w.ipa}/', textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Andika', fontSize: 20, color: Color(0xFFAB8BBB))),
          Text(w.vi, textAlign: TextAlign.center, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: ink)),
        ];
        if (b.maxHeight < 320) {
          return Row(children: [
            Expanded(child: _picture(w)),
            Expanded(child: FittedBox(fit: BoxFit.scaleDown, child: Column(children: text))),
          ]);
        }
        return Column(children: [Expanded(child: _picture(w)), ...text]);
      });

  Widget _picture(Word w) => w.image == null ? Center(child: FittedBox(fit: BoxFit.scaleDown, child: Art(u.art, 150))) : WordPicture(w);

  Widget _sentence() => FittedBox(fit: BoxFit.scaleDown, child: SizedBox(width: 400, child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Art('rabbit_face', 130),
        const SizedBox(height: 10),
        const Text('Nói theo nhé!', style: TextStyle(fontSize: 22, color: ink)),
        const SizedBox(height: 14),
        for (final (i, s) in u.sentences.indexed)
          Container(
            margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
            decoration: BoxDecoration(color: softPink, borderRadius: BorderRadius.circular(26)),
            child: Column(children: [
              Text(s, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Andika', fontSize: 28, height: 1.35, color: ink)),
              if (i < u.sents.length) Text(u.sents[i].$2, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, color: Color(0xFF8A6F98))),
            ]),
          ),
      ])));
}
