import 'dart:math';
import 'package:flutter/material.dart';
import 'data.dart';
import 'state.dart';

const ink = Color(0xFF5B3A6B);
const pink = Color(0xFFFF6FAE);
const softPink = Color(0xFFFFE3F0);

class Art extends StatelessWidget {
  final String name;
  final double size;
  const Art(this.name, this.size, {super.key});
  @override
  Widget build(BuildContext context) => Image.asset('assets/art/$name.png',
      width: size, height: size, filterQuality: FilterQuality.medium, excludeFromSemantics: true);
}

/// Nút/thẻ nhún nhẹ khi chạm, có bóng "kẹo dẻo" phía dưới.
class Squishy extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final Color color;
  final double radius;
  final EdgeInsets padding;
  final String? label;
  final bool autofocus;
  const Squishy({super.key, required this.child, this.onTap, this.autofocus = false, this.color = Colors.white,
      this.radius = 28, this.padding = const EdgeInsets.all(12), this.label});
  @override
  State<Squishy> createState() => _SquishyState();
}

class _SquishyState extends State<Squishy> {
  bool down = false, lit = false; // lit: đang được remote chọn
  void _set(bool v) => mounted ? setState(() => down = v) : null;
  @override
  Widget build(BuildContext context) {
    final shade = Color.lerp(widget.color, ink, widget.color == Colors.white ? .18 : .28)!;
    return Semantics(
      button: widget.onTap != null,
      label: widget.label,
      child: FocusableActionDetector(
        enabled: widget.onTap != null, autofocus: widget.autofocus,
        mouseCursor: widget.onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
        onShowFocusHighlight: (v) { if (mounted) setState(() => lit = v); },
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) { widget.onTap?.call(); return null; }),
          ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(onInvoke: (_) { widget.onTap?.call(); return null; }),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onTapDown: widget.onTap == null ? null : (_) => _set(true),
          onTapUp: (_) => _set(false),
          onTapCancel: () => _set(false),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 90),
            transform: Matrix4.translationValues(0, down ? 4 : 0, 0),
            padding: widget.padding,
            decoration: BoxDecoration(
              color: widget.color,
              borderRadius: BorderRadius.circular(widget.radius),
              boxShadow: [BoxShadow(color: shade, offset: Offset(0, down ? 1 : 5))],
            ),
            foregroundDecoration: lit ? BoxDecoration(borderRadius: BorderRadius.circular(widget.radius), border: Border.all(color: const Color(0xFF2962FF), width: 5)) : null,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// Cho remote chọn và bấm được một vật tự vẽ; chạm tay thì vật đó tự xử lý như cũ.
class RemoteTap extends StatefulWidget {
  final VoidCallback onTap;
  final double radius;
  final Widget child;
  final bool autofocus;
  const RemoteTap({super.key, required this.onTap, required this.radius, required this.child, this.autofocus = false});
  @override
  State<RemoteTap> createState() => _RemoteTapState();
}

class _RemoteTapState extends State<RemoteTap> {
  bool lit = false;
  @override
  Widget build(BuildContext context) => FocusableActionDetector(
        autofocus: widget.autofocus,
        onShowFocusHighlight: (v) { if (mounted) setState(() => lit = v); },
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) { widget.onTap(); return null; }),
          ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(onInvoke: (_) { widget.onTap(); return null; }),
        },
        child: Container(
          foregroundDecoration: lit ? BoxDecoration(borderRadius: BorderRadius.circular(widget.radius), border: Border.all(color: const Color(0xFF2962FF), width: 5)) : null,
          child: widget.child,
        ),
      );
}

class BigButton extends StatelessWidget {
  final String text;
  final String? art;
  final VoidCallback? onTap;
  final Color color;
  final bool autofocus;
  const BigButton(this.text, {super.key, this.art, this.onTap, this.color = pink, this.autofocus = false});
  @override
  Widget build(BuildContext context) => Opacity(
        opacity: onTap == null ? .45 : 1,
        child: Squishy(
          color: color, onTap: onTap, autofocus: autofocus,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (art != null) ...[Art(art!, 30), const SizedBox(width: 8)],
            Text(text, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
          ]),
        ),
      );
}

class SpeakerButton extends StatelessWidget {
  final VoidCallback onTap;
  final double size;
  const SpeakerButton({super.key, required this.onTap, this.size = 76});
  @override
  Widget build(BuildContext context) => Squishy(
        label: 'Nghe', color: pink, radius: size, padding: EdgeInsets.all(size * .18), onTap: onTap,
        child: Icon(Icons.volume_up_rounded, color: Colors.white, size: size * .64),
      );
}

/// Khung chung: nền trời hồng tím, hình trang trí bay, thanh trên cùng.
class Scene extends StatelessWidget {
  final String title;
  final Widget child;
  final Color tint;
  final bool home;
  const Scene({super.key, required this.title, required this.child, this.tint = pink, this.home = false});
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [
              Color.lerp(Colors.white, tint, .42)!, const Color(0xFFFFEAF4), const Color(0xFFF1E6FF),
            ]),
          ),
          child: Stack(children: [
            const Positioned.fill(child: Floaters()),
            SafeArea(
              child: Column(children: [
                if (!home) _TopBar(title),
                Expanded(child: child),
              ]),
            ),
          ]),
        ),
      );
}

class _TopBar extends StatelessWidget {
  final String title;
  const _TopBar(this.title);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Row(children: [
          Squishy(
            label: 'Quay lại', radius: 24, padding: const EdgeInsets.all(8),
            onTap: () {
              Sound.stop();
              final n = Navigator.of(context);
              n.canPop() ? n.pop() : n.pushReplacementNamed('/');
            },
            child: const Icon(Icons.arrow_back_rounded, color: pink, size: 30),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: ink)),
          ),
          const StarBadge(),
        ]),
      );
}

class StarBadge extends StatelessWidget {
  const StarBadge({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Progress.instance,
        builder: (_, _) => Container(
          padding: const EdgeInsets.fromLTRB(8, 4, 14, 4),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(30)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Art('star', 28), const SizedBox(width: 6),
            Text('${Progress.instance.stars}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: ink)),
          ]),
        ),
      );
}

class Floaters extends StatefulWidget {
  const Floaters({super.key});
  @override
  State<Floaters> createState() => _FloatersState();
}

class _FloatersState extends State<Floaters> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(seconds: 24))..repeat();
  // tên, x, y (tỉ lệ), cỡ, pha
  static const items = [
    ('cloud', .04, .12, 90.0, .0), ('cloud', .80, .07, 110.0, .4),
    ('butterfly', .92, .36, 44.0, .2), ('cherry_blossom', .02, .48, 42.0, .6),
    ('two_hearts', .95, .62, 38.0, .8), ('tulip', .01, .88, 58.0, .1),
    ('hibiscus', .91, .88, 62.0, .5), ('sparkles', .05, .30, 34.0, .3),
  ];
  @override
  void dispose() { c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) c.stop();
    return IgnorePointer(
      child: RepaintBoundary(
        child: LayoutBuilder(builder: (_, b) => Stack(children: [
          for (final (n, x, y, s, p) in items)
            AnimatedBuilder(
              animation: c,
              builder: (_, child) {
                final a = (c.value * 3 + p) * 2 * pi;
                return Positioned(left: x * b.maxWidth - s * .2 + sin(a) * 10, top: y * b.maxHeight + cos(a) * 8,
                    child: Transform.rotate(angle: sin(a) * .12, child: child));
              },
              child: Opacity(opacity: .6, child: Art(n, s)),
            ),
        ])),
      ),
    );
  }
}

/// Từ tiếng Anh, tô nổi chữ cái đang học.
class WordText extends StatelessWidget {
  final String word, letter;
  final double size;
  const WordText(this.word, this.letter, {super.key, this.size = 48});
  @override
  Widget build(BuildContext context) {
    final i = letter.isEmpty ? -1 : word.indexOf(letter.toLowerCase());
    final st = TextStyle(fontFamily: 'Andika', fontSize: size, height: 1.25, color: ink);
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text.rich(TextSpan(style: st, children: i < 0 ? [TextSpan(text: word)] : [
        TextSpan(text: word.substring(0, i)),
        TextSpan(text: word.substring(i, i + letter.length), style: const TextStyle(color: Color(0xFFF0307F))),
        TextSpan(text: word.substring(i + letter.length)),
      ])),
    );
  }
}

class WordPicture extends StatelessWidget {
  final Word word;
  final bool hint; // cho phép dùng hình gợi ý (khi nghĩa đã hiện bên cạnh)
  const WordPicture(this.word, {super.key, this.hint = false});
  @override
  Widget build(BuildContext context) => ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: (hint ? word.drawing : word.image) == null ? MeaningCard(word.vi) : Image.asset((hint ? word.drawing : word.image)!, fit: BoxFit.contain, semanticLabel: word.vi));
}

/// Từ không có hình thì hiện nghĩa tiếng Việt thay cho hình.
class MeaningCard extends StatelessWidget {
  final String text;
  const MeaningCard(this.text, {super.key});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, b) => Container(
      width: double.infinity, height: double.infinity, alignment: Alignment.center, padding: const EdgeInsets.all(6), color: softPink,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: max(110, min(b.maxWidth, 320))),
          child: Text(text, textAlign: TextAlign.center, style: const TextStyle(fontSize: 21, height: 1.2, fontWeight: FontWeight.w700, color: ink)),
        ),
      )));
}

class ProgressDots extends StatelessWidget {
  final int total, done;
  const ProgressDots(this.total, this.done, {super.key});
  @override
  Widget build(BuildContext context) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (var i = 0; i < total; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            margin: const EdgeInsets.symmetric(horizontal: 3), width: i == done ? 24 : 13, height: 13,
            decoration: BoxDecoration(color: i < done ? pink : i == done ? const Color(0xFFFFB3D4) : Colors.white,
                borderRadius: BorderRadius.circular(9)),
          ),
      ]);
}

/// Chúc mừng, cộng sao, rồi quay về trang bài học.
Future<void> celebrate(BuildContext context, String key) async {
  final sticker = Progress.instance.complete(key);
  Sound.sfx('win');
  final again = await showDialog<bool>(
    context: context, barrierDismissible: false, barrierColor: const Color(0x995B3A6B),
    builder: (c) => _Party(sticker),
  );
  if (!context.mounted) return;
  final route = ModalRoute.of(context)?.settings.name;
  Sound.stop();
  if (again == true && route != null) {
    Navigator.of(context).pushReplacementNamed(route);
  } else {
    final n = Navigator.of(context);
    n.canPop() ? n.pop() : n.pushReplacementNamed('/');
  }
}

class _Party extends StatefulWidget {
  final String? sticker;
  const _Party(this.sticker);
  @override
  State<_Party> createState() => _PartyState();
}

class _PartyState extends State<_Party> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..forward();
  final r = Random();
  late final bits = List.generate(26, (i) => (
        ['star', 'sparkling_heart', 'cherry_blossom', 'candy', 'butterfly'][i % 5],
        r.nextDouble(), r.nextDouble() * .5, 24 + r.nextDouble() * 24));
  @override
  void dispose() { c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final s = widget.sticker, big = (currentGrade?.no ?? 1) > 5;
    return Stack(children: [
      Positioned.fill(
        child: IgnorePointer(
          child: LayoutBuilder(builder: (_, b) => AnimatedBuilder(
            animation: c,
            builder: (_, _) => Stack(children: [
              for (final (n, x, delay, size) in bits)
                Positioned(left: x * b.maxWidth, top: -60 + (b.maxHeight + 120) * ((c.value - delay) / .5).clamp(0, 1),
                    child: Transform.rotate(angle: c.value * 5 + x * 6, child: Art(n, size))),
            ]),
          )),
        ),
      ),
      Center(
        child: ScaleTransition(
          scale: CurvedAnimation(parent: c, curve: const Interval(0, .25, curve: Curves.elasticOut)),
          child: Material(
            color: Colors.white, borderRadius: BorderRadius.circular(36),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(28, 22, 28, 26),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Art(s ?? 'glowing_star', 130),
                Text(big ? 'Tuyệt vời!' : 'Bé giỏi quá!', style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: pink)),
                Text(s == null ? (big ? 'Hoàn thành rồi!' : 'Bé hoàn thành rồi!') : (big ? 'Em có sticker mới!' : 'Bé có sticker mới!'),
                    style: const TextStyle(fontSize: 19, color: ink)),
                const SizedBox(height: 18),
                Wrap(spacing: 12, runSpacing: 14, alignment: WrapAlignment.center, children: [
                  BigButton('Chơi lại', color: const Color(0xFFB388FF), onTap: () => Navigator.pop(context, true)),
                  BigButton('Tiếp tục', onTap: () => Navigator.pop(context, false)),
                ]),
              ]),
            ),
          ),
        ),
      ),
    ]);
  }
}
