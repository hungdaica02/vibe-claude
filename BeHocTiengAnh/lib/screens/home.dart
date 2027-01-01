import 'dart:math';
import 'package:flutter/material.dart';
import '../data.dart';
import '../state.dart';
import '../ui.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});
  @override
  Widget build(BuildContext context) => Scene(
        title: '', home: true,
        child: ListenableBuilder(
          listenable: Progress.instance,
          builder: (context, _) => LayoutBuilder(builder: (context, b) {
            final side = max(16.0, (b.maxWidth - 1040) / 2);
            return CustomScrollView(slivers: [
              SliverPadding(padding: EdgeInsets.symmetric(horizontal: side), sliver: SliverToBoxAdapter(child: _Header(b.maxWidth < 620))),
              for (var g = 0; g < 4; g++) ...[
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(side, 10, side, 14),
                  sliver: SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: b.maxWidth < 700 ? 2 : 4, mainAxisExtent: 216, crossAxisSpacing: 14, mainAxisSpacing: 16),
                    delegate: SliverChildListDelegate([for (final u in units.sublist(g * 4, g * 4 + 4)) _UnitCard(u)]),
                  ),
                ),
                SliverPadding(padding: EdgeInsets.fromLTRB(side, 2, side, 12), sliver: SliverToBoxAdapter(child: _ReviewCard(g + 1))),
              ],
              const SliverToBoxAdapter(child: SizedBox(height: 30)),
            ]);
          }),
        ),
      );
}

class _Header extends StatelessWidget {
  final bool narrow;
  const _Header(this.narrow);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 10),
        child: Column(children: [
          Row(children: [
            const Bobbing(child: Art('unicorn', 84)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Bé Học Tiếng Anh', style: TextStyle(fontSize: narrow ? 27 : 40, height: 1.1, fontWeight: FontWeight.w800, color: pink)),
                Text('Hôm nay mình học gì nào?', style: TextStyle(fontSize: narrow ? 16 : 20, color: ink)),
              ]),
            ),
            const StarBadge(),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: _Quick('Sticker của bé', 'ribbon', const Color(0xFFB388FF), '/stickers')),
            const SizedBox(width: 14),
            Expanded(child: _Quick('Cuốn sách', 'books', const Color(0xFF4DB6E8), '/book')),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: _Quick('Phiếu bài tập', 'artist_palette', const Color(0xFF4DBFA5), '/papers')),
            const SizedBox(width: 14),
            Expanded(child: _Quick('Bài kiểm tra', 'trophy', const Color(0xFFFF9E80), '/tests')),
          ]),
        ]),
      );
}

class _Quick extends StatelessWidget {
  final String text, art, to;
  final Color color;
  const _Quick(this.text, this.art, this.color, this.to);
  @override
  Widget build(BuildContext context) => Squishy(
        color: color, label: text, onTap: () => Navigator.pushNamed(context, to),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Art(art, 36), const SizedBox(width: 8),
            Text(text, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700)),
          ]),
        ),
      );
}

class _UnitCard extends StatelessWidget {
  final Unit u;
  const _UnitCard(this.u);
  @override
  Widget build(BuildContext context) {
    final stars = Progress.instance.unitStars(u.no);
    return Squishy(
      label: 'Bài ${u.no}: ${u.vi}',
      onTap: () => Navigator.pushNamed(context, '/u/${u.no}'),
      padding: const EdgeInsets.all(10),
      child: Column(children: [
        Expanded(
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(color: u.color.withValues(alpha: .2), borderRadius: BorderRadius.circular(22)),
            child: Stack(alignment: Alignment.center, children: [
              Art(u.art, 82),
              Positioned(
                left: 8, top: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(color: u.color, borderRadius: BorderRadius.circular(14)),
                  child: Text('${u.letter}${u.letter.toLowerCase()}',
                      style: const TextStyle(fontFamily: 'Andika', fontSize: 18, color: Colors.white)),
                ),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 6),
        Text('Bài ${u.no}', style: TextStyle(fontSize: 14, height: 1.1, fontWeight: FontWeight.w700, color: Color.lerp(u.color, ink, .35))),
        Text(u.vi, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 17, height: 1.25, fontWeight: FontWeight.w700, color: ink)),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(value: stars / activities.length, minHeight: 9, color: const Color(0xFFFFC93C), backgroundColor: softPink),
        ),
      ]),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  final int n;
  const _ReviewCard(this.n);
  @override
  Widget build(BuildContext context) => Squishy(
        color: const Color(0xFFFFF3C4), label: 'Ôn tập $n',
        onTap: () => Navigator.pushNamed(context, '/review/$n'),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Art('crown', 40), const SizedBox(width: 10),
          Flexible(child: Text('Ôn tập $n: bài ${n * 4 - 3} đến bài ${n * 4}',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: ink))),
          const SizedBox(width: 10),
          if (Progress.instance.has('review/$n')) const Art('star', 32),
        ]),
      );
}

class Bobbing extends StatefulWidget {
  final Widget child;
  const Bobbing({super.key, required this.child});
  @override
  State<Bobbing> createState() => _BobbingState();
}

class _BobbingState extends State<Bobbing> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..repeat(reverse: true);
  @override
  void dispose() { c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: c, child: widget.child,
        builder: (_, child) => Transform.translate(offset: Offset(0, -7 * Curves.easeInOut.transform(c.value)),
            child: Transform.rotate(angle: (c.value - .5) * .1, child: child)),
      );
}

class StickerScreen extends StatelessWidget {
  const StickerScreen({super.key});
  @override
  Widget build(BuildContext context) => Scene(
        title: 'Sticker của bé', tint: const Color(0xFFB388FF),
        child: ListenableBuilder(
          listenable: Progress.instance,
          builder: (context, _) {
            final have = Progress.instance.stickerCount;
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: ListView(padding: const EdgeInsets.all(16), children: [
                  Text('Cứ $starsPerSticker ngôi sao, bé được một sticker. Bé có $have/${stickers.length} sticker.',
                      textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, color: ink)),
                  const SizedBox(height: 14),
                  Wrap(spacing: 14, runSpacing: 14, alignment: WrapAlignment.center, children: [
                    for (var i = 0; i < stickers.length; i++)
                      Container(
                        width: 112, height: 112, alignment: Alignment.center,
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: i < have ? 1 : .5), borderRadius: BorderRadius.circular(28)),
                        child: i < have
                            ? Art(stickers[i], 82)
                            : ColorFiltered(
                                colorFilter: const ColorFilter.mode(Color(0xFFD9C4E8), BlendMode.srcIn),
                                child: Art(stickers[i], 72)),
                      ),
                  ]),
                  const SizedBox(height: 26),
                  Center(
                    child: TextButton(
                      onPressed: () async {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (c) => AlertDialog(
                            title: const Text('Xoá hết sao và sticker?'),
                            content: const Text('Bé sẽ học lại từ đầu. Không lấy lại được.'),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Giữ lại')),
                              TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Xoá')),
                            ],
                          ),
                        );
                        if (ok == true) Progress.instance.reset();
                      },
                      child: const Text('Phụ huynh: học lại từ đầu'),
                    ),
                  ),
                ]),
              ),
            );
          },
        ),
      );
}
