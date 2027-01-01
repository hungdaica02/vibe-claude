import 'package:flutter/material.dart';
import '../data.dart';
import '../state.dart';
import '../ui.dart';

class UnitScreen extends StatelessWidget {
  final Unit u;
  const UnitScreen(this.u, {super.key});
  @override
  Widget build(BuildContext context) => Scene(
        title: 'Bài ${u.no}: ${u.vi}', tint: u.color,
        child: ListenableBuilder(
          listenable: Progress.instance,
          builder: (context, _) => Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 940),
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 28), children: [
                Squishy(
                  label: 'Nghe chữ ${u.letter}', onTap: () => Sound.play(u.letterSound),
                  child: Row(children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
                      decoration: BoxDecoration(color: u.color, borderRadius: BorderRadius.circular(22)),
                      child: Text('${u.letter} ${u.letter.toLowerCase()}',
                          style: const TextStyle(fontFamily: 'Andika', fontSize: 46, height: 1.35, color: Colors.white)),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(u.title, style: const TextStyle(fontFamily: 'Andika', fontSize: 20, height: 1.3, color: ink)),
                        const Text('Chạm để nghe chữ cái', style: TextStyle(fontSize: 16, color: ink)),
                      ]),
                    ),
                    const Icon(Icons.volume_up_rounded, color: pink, size: 36),
                  ]),
                ),
                const SizedBox(height: 18),
                Row(children: [
                  for (final w in u.words)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Squishy(
                          radius: 22, padding: const EdgeInsets.all(6), label: w.en, onTap: () => Sound.play(w.sound),
                          child: ConstrainedBox(constraints: const BoxConstraints(maxHeight: 130),
                              child: AspectRatio(aspectRatio: 1, child: WordPicture(w))),
                        ),
                      ),
                    ),
                ]),
                const SizedBox(height: 20),
                GridView(
                  shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 310, mainAxisExtent: 136, crossAxisSpacing: 14, mainAxisSpacing: 16),
                  children: [for (final (i, a) in activities.indexed) _tile(context, i, a)],
                ),
              ]),
            ),
          ),
        ),
      );

  Widget _tile(BuildContext context, int i, Activity a) => Squishy(
        color: unitColors[(i + u.no) % unitColors.length], label: a.label,
        onTap: () {
          Sound.stop();
          Navigator.pushNamed(context, '/u/${u.no}/${a.id}');
        },
        child: Stack(children: [
          Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Art(a.art, 66), const SizedBox(height: 4),
              Text(a.label, style: const TextStyle(fontSize: 19, height: 1.2, fontWeight: FontWeight.w700, color: Colors.white,
                  shadows: [Shadow(color: Color(0x665B3A6B), blurRadius: 4)])),
            ]),
          ),
          Positioned(right: 0, top: 0, child: Opacity(opacity: Progress.instance.has('${u.no}/${a.id}') ? 1 : .25, child: const Art('star', 30))),
        ]),
      );
}
