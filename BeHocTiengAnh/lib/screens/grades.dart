import 'dart:math';
import 'package:flutter/material.dart';
import '../book_bundle.dart';
import '../data.dart';
import '../state.dart';
import '../ui.dart';
import 'home.dart';
import 'papers.dart';

const _faces = ['unicorn', 'rabbit_face', 'panda', 'butterfly', 'dolphin', 'fox', 'penguin', 'peacock', 'crown'];

/// Màn hình đầu tiên: chọn lớp.
class GradesScreen extends StatelessWidget {
  const GradesScreen({super.key});
  @override
  Widget build(BuildContext context) => Scene(
        title: '', home: true,
        child: LayoutBuilder(builder: (context, b) {
          final side = max(16.0, (b.maxWidth - 900) / 2);
          return ListView(padding: EdgeInsets.fromLTRB(side, 16, side, 30), children: [
            Row(children: [
              const Bobbing(child: Art('unicorn', 84)), const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Bé Học Tiếng Anh', style: TextStyle(fontSize: b.maxWidth < 620 ? 27 : 40, height: 1.1, fontWeight: FontWeight.w800, color: pink)),
                Text('Chọn lớp của mình nhé!', style: TextStyle(fontSize: b.maxWidth < 620 ? 16 : 20, color: ink)),
              ])),
              const StarBadge(),
            ]),
            const SizedBox(height: 18),
            GridView(
              shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: b.maxWidth < 560 ? 2 : 3, mainAxisExtent: 190, crossAxisSpacing: 14, mainAxisSpacing: 18),
              children: [
                for (var g = 1; g <= 9; g++)
                  Squishy(
                    label: 'Lớp $g', color: unitColors[(g - 1) % unitColors.length], onTap: () => Navigator.pushNamed(context, '/g/$g'),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Art(_faces[g - 1], 92),
                      Text('Lớp $g', style: const TextStyle(fontSize: 29, height: 1.25, fontWeight: FontWeight.w800, color: Colors.white, shadows: [Shadow(color: Color(0x665B3A6B), blurRadius: 4)])),
                    ]),
                  ),
              ],
            ),
          ]);
        }),
      );
}

/// Tải dữ liệu của lớp rồi mới mở màn hình cần đến nó.
class GradeGate extends StatefulWidget {
  final int no;
  final Widget Function(Grade g) builder;
  const GradeGate(this.no, this.builder, {super.key});
  @override
  State<GradeGate> createState() => _GradeGateState();
}

class _GradeGateState extends State<GradeGate> {
  Object? error;
  Widget? page;
  @override
  void initState() { super.initState(); _load(); }
  void _load() {
    final g = grades[widget.no];
    if (g != null) { _show(g); return; }
    loadGrade(bookBundle, widget.no).then((g) { if (mounted) setState(() => _show(g)); },
        onError: (Object e) { debugPrint('Lớp ${widget.no}: $e'); if (mounted) setState(() => error = e); });
  }
  void _show(Grade g) { currentGrade = g; page = widget.builder(g); }

  @override
  Widget build(BuildContext context) => page ?? Scene(
        title: 'Lớp ${widget.no}',
        child: Center(
          child: error == null ? const CircularProgressIndicator(color: pink) : Column(mainAxisSize: MainAxisSize.min, children: [
            const Art('rabbit_face', 110), const SizedBox(height: 8),
            const Text('Chưa tải được bài học', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: ink)),
            const SizedBox(height: 14),
            BigButton('Thử lại', onTap: () { setState(() => error = null); _load(); }),
          ]),
        ),
      );
}

/// Bài học của lớp 2 trở lên: trò chơi theo nhóm từ, rồi bốn kĩ năng.
class GradeUnitScreen extends StatefulWidget {
  final Unit u;
  const GradeUnitScreen(this.u, {super.key});
  @override
  State<GradeUnitScreen> createState() => _GradeUnitScreenState();
}

class _GradeUnitScreenState extends State<GradeUnitScreen> {
  int part = 0;
  Unit get u => widget.u;
  @override
  Widget build(BuildContext context) {
    final p = u.partOf(part);
    return Scene(
      title: 'Bài ${u.no}: ${u.vi}', tint: u.color,
      child: ListenableBuilder(
        listenable: Progress.instance,
        builder: (context, _) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 940),
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 28), children: [
              Squishy(
                label: u.title, onTap: () => Sound.play('tts:${u.title}'),
                child: Row(children: [
                  Art(u.art, 64), const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(u.title, style: const TextStyle(fontFamily: 'Andika', fontSize: 23, height: 1.25, color: ink)),
                    Text('${u.words.length} từ vựng', style: const TextStyle(fontSize: 16, color: ink)),
                  ])),
                  const Icon(Icons.volume_up_rounded, color: pink, size: 34),
                ]),
              ),
              _head('Nghe, nói, đọc, viết'),
              _grid([for (final (i, a) in unitActivities(u).indexed) _tile(i, a, u)]),
              _head('Từ vựng'),
              if (u.parts > 1) SizedBox(
                height: 54,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal, itemCount: u.parts, separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (_, i) => Align(
                    alignment: Alignment.topCenter,
                    child: Squishy(
                      label: 'Nhóm ${i + 1}', radius: 18, color: i == part ? pink : Colors.white, padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 6),
                      onTap: () => setState(() => part = i),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text('Nhóm ${i + 1}', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: i == part ? Colors.white : ink)),
                        if (wordActivities(u.partOf(i)).every((a) => Progress.instance.has(u.partOf(i).key(a.id)))) const Art('star', 22),
                      ]),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Wrap(spacing: 10, runSpacing: 12, children: [
                for (final w in p.words)
                  Squishy(
                    radius: 18, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7), label: w.en, onTap: () => Sound.play(w.sound),
                    child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 260), child: Row(mainAxisSize: MainAxisSize.min, children: [
                      if (w.image != null) ...[SizedBox(width: 42, height: 42, child: WordPicture(w)), const SizedBox(width: 8)],
                      Flexible(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(w.en, style: const TextStyle(fontFamily: 'Andika', fontSize: 19, height: 1.2, color: ink)),
                        Text(w.vi, style: const TextStyle(fontSize: 15, height: 1.2, color: Color(0xFF8A6F98))),
                      ])),
                    ]))),
              ]),
              const SizedBox(height: 18),
              _grid([for (final (i, a) in wordActivities(p).indexed) _tile(i + 3, a, p)]),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _head(String s) => Padding(padding: const EdgeInsets.fromLTRB(4, 22, 4, 10), child: Text(s, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: ink)));

  Widget _grid(List<Widget> l) => GridView(
      shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 240, mainAxisExtent: 124, crossAxisSpacing: 14, mainAxisSpacing: 16), children: l);

  Widget _tile(int i, Activity a, Unit p) => Squishy(
        color: unitColors[(i + u.no) % unitColors.length], label: a.label,
        onTap: () { Sound.stop(); Navigator.pushNamed(context, '${u.route}/${a.id}${p.part == 0 ? '' : '/${p.part}'}'); },
        child: Stack(children: [
          Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            Art(a.art, 56), const SizedBox(height: 4),
            FittedBox(child: Text(a.label, style: const TextStyle(fontSize: 18, height: 1.2, fontWeight: FontWeight.w700, color: Colors.white, shadows: [Shadow(color: Color(0x665B3A6B), blurRadius: 4)]))),
          ])),
          if (a.id != 'papers' && a.id != 'audio')
            Positioned(right: 0, top: 0, child: Opacity(opacity: Progress.instance.has(p.key(a.id)) ? 1 : .25, child: const Art('star', 26))),
        ]),
      );
}

/// Toàn bộ băng nghe của lớp, hoặc của riêng một bài.
class AudioScreen extends StatelessWidget {
  final String title;
  final List<(String, List<Track>)> groups;
  const AudioScreen(this.title, this.groups, {super.key});
  @override
  Widget build(BuildContext context) => Scene(
        title: title, tint: const Color(0xFF9FD8FF),
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 30), children: [
          for (final (name, tracks) in groups) ...[
            Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Text(name, textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: ink))),
            TrackButtons(tracks), const SizedBox(height: 14),
          ],
        ]),
      );
}
