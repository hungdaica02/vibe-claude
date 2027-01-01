import 'dart:math';
import 'package:flutter/material.dart';
import 'data/model.dart';
import 'ui.dart';

const _violet = Color(0xFFB388FF), _blue = Color(0xFF5CB3F0), _yellow = Color(0xFFFFC93C), _mint = Color(0xFF6FD3A8);

/// Vẽ hình minh hoạ, cao tối đa [height].
class FigView extends StatelessWidget {
  final Fig fig;
  final double height;
  const FigView(this.fig, {super.key, this.height = 170});

  @override
  Widget build(BuildContext context) => switch (fig) {
        ArtFig f => Art(f.art, min(height, 150)),
        BigFig f => FittedBox(fit: BoxFit.scaleDown, child: Text(f.text, style: const TextStyle(fontFamily: 'Andika', fontSize: 58, height: 1.3, color: ink))),
        CountFig f => _fit(360, Column(mainAxisSize: MainAxisSize.min, children: [
            _group(f.art, f.n, f.cross),
            if (f.art2 != null) ...[const SizedBox(height: 10), _group(f.art2!, f.n2, 0)],
          ])),
        ShapeFig f => _fit(360, Wrap(spacing: 12, runSpacing: 12, alignment: WrapAlignment.center, children: [
            for (final s in f.shapes) CustomPaint(size: f.shapes.length == 1 ? const Size(150, 120) : const Size(76, 60), painter: _ShapePainter(s)),
          ])),
        ClockFig f => SizedBox.square(dimension: height, child: CustomPaint(painter: _ClockPainter(f.hour))),
        BlocksFig f => _fit(360, Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.end, children: [
            for (var i = 0; i < f.tens; i++) Column(mainAxisSize: MainAxisSize.min, children: [for (var k = 0; k < 10; k++) _cell(_blue)]),
            if (f.ones > 0) SizedBox(width: 54, child: Wrap(spacing: 2, children: [for (var k = 0; k < f.ones; k++) _cell(_yellow)])),
          ])),
        BondFig f => SizedBox(width: 220, height: min(height, 160), child: FittedBox(child: SizedBox(width: 220, height: 160, child: CustomPaint(
            painter: _BondLines(),
            child: Stack(children: [
              Positioned(left: 78, top: 0, child: _ball(f.whole, _yellow)), Positioned(left: 10, bottom: 0, child: _ball(f.a, _blue)), Positioned(right: 10, bottom: 0, child: _ball(f.b, _mint)),
            ]))))),
        RulerFig f => FittedBox(fit: BoxFit.scaleDown, child: CustomPaint(size: const Size(360, 110), painter: _RulerPainter(f.cm))),
        PosFig f => _fit(260, Flex(direction: f.vertical ? Axis.vertical : Axis.horizontal, mainAxisSize: MainAxisSize.min, children: [
            Art(f.first, f.vertical ? 82 : 110), SizedBox(width: f.vertical ? 0 : 24, height: f.vertical ? 4 : 0), Art(f.second, f.vertical ? 82 : 110),
          ])),
        StoryFig f => Container(
            constraints: const BoxConstraints(maxWidth: 560), padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: const Color(0xFFFFF8E1), borderRadius: BorderRadius.circular(22)),
            child: Column(children: [
              Text(f.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: pink)),
              Text(f.text, style: TextStyle(fontFamily: 'Andika', fontSize: MediaQuery.sizeOf(context).width < 500 ? 18.5 : 21, height: 1.45, color: ink)),
            ])),
      };

  Widget _fit(double w, Widget child) => ConstrainedBox(
      constraints: BoxConstraints(maxHeight: height), child: FittedBox(fit: BoxFit.scaleDown, child: ConstrainedBox(constraints: BoxConstraints(maxWidth: w), child: child)));

  /// Xếp 5 hình một hàng cho dễ đếm.
  Widget _group(String art, int n, int cross) => SizedBox(width: 5 * 58, child: Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.center, children: [
        for (var i = 0; i < n; i++)
          Stack(alignment: Alignment.center, children: [
            Opacity(opacity: i >= n - cross ? .35 : 1, child: Art(art, 50)),
            if (i >= n - cross) const Icon(Icons.close_rounded, size: 50, color: Color(0xFFE53935)),
          ]),
      ]));
  Widget _cell(Color c) => Container(width: 16, height: 16, margin: const EdgeInsets.all(.5), decoration: BoxDecoration(color: c, border: Border.all(color: Colors.white), borderRadius: BorderRadius.circular(4)));
  Widget _ball(int? n, Color c) => Container(width: 64, height: 64, alignment: Alignment.center,
      decoration: BoxDecoration(color: n == null ? Colors.white : c, shape: BoxShape.circle, border: Border.all(color: n == null ? pink : c, width: 4)),
      child: Text('${n ?? '?'}', style: TextStyle(fontSize: 32, height: 1, fontWeight: FontWeight.w800, color: n == null ? pink : ink)));
}

class _BondLines extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()..color = _violet..strokeWidth = 5..strokeCap = StrokeCap.round;
    c.drawLine(const Offset(110, 32), const Offset(42, 128), p);
    c.drawLine(const Offset(110, 32), const Offset(178, 128), p);
  }
  @override
  bool shouldRepaint(_) => false;
}

class _ShapePainter extends CustomPainter {
  final String kind;
  _ShapePainter(this.kind);
  @override
  void paint(Canvas c, Size s) {
    final line = Paint()..color = ink..style = PaintingStyle.stroke..strokeWidth = 3..strokeJoin = StrokeJoin.round;
    void draw(Path p, Color col) { c.drawPath(p, Paint()..color = col); c.drawPath(p, line); }
    Path poly(List<Offset> o) => Path()..addPolygon(o, true);
    final w = s.width, h = s.height, a = h - 6, x = (w - a) / 2;
    switch (kind) {
      case 'sq': draw(Path()..addRect(Rect.fromLTWH(x, 3, a, a)), _blue);
      case 'rect': draw(Path()..addRect(Rect.fromLTWH(3, h * .2, w - 6, h * .6)), _mint);
      case 'tri': draw(poly([Offset(w / 2, 3), Offset(w / 2 + a * .58, h - 3), Offset(w / 2 - a * .58, h - 3)]), _yellow);
      case 'circle': draw(Path()..addOval(Rect.fromLTWH(x, 3, a, a)), const Color(0xFFFF9EC4));
      default: // khối: mặt trước, mặt trên, mặt bên
        final cube = kind == 'cube', d = h * .26, fw = cube ? h * .68 : w * .74, fh = cube ? h * .68 : h * .5, l = (w - fw - d) / 2, t = (h - fh - d) / 2 + d;
        final col = cube ? _blue : _mint;
        draw(Path()..addRect(Rect.fromLTWH(l, t, fw, fh)), col);
        draw(poly([Offset(l, t), Offset(l + d, t - d), Offset(l + fw + d, t - d), Offset(l + fw, t)]), Color.lerp(col, Colors.white, .5)!);
        draw(poly([Offset(l + fw, t), Offset(l + fw + d, t - d), Offset(l + fw + d, t + fh - d), Offset(l + fw, t + fh)]), Color.lerp(col, ink, .25)!);
    }
  }
  @override
  bool shouldRepaint(_ShapePainter o) => o.kind != kind;
}

void _text(Canvas c, String t, Offset center, double size, [Color color = ink]) {
  final p = TextPainter(text: TextSpan(text: t, style: TextStyle(fontFamily: 'Baloo', fontSize: size, height: 1, fontWeight: FontWeight.w700, color: color)), textDirection: TextDirection.ltr)..layout();
  p.paint(c, center - Offset(p.width / 2, p.height / 2));
}

class _ClockPainter extends CustomPainter {
  final int hour;
  _ClockPainter(this.hour);
  @override
  void paint(Canvas c, Size s) {
    final o = s.center(Offset.zero), r = s.shortestSide / 2;
    c.drawCircle(o, r, Paint()..color = pink);
    c.drawCircle(o, r * .9, Paint()..color = Colors.white);
    Offset at(double turn, double len) => o + Offset(sin(turn * 2 * pi), -cos(turn * 2 * pi)) * len;
    for (var i = 1; i <= 12; i++) { _text(c, '$i', at(i / 12, r * .74), r * .2); }
    Paint hand(Color k, double w) => Paint()..color = k..strokeWidth = w..strokeCap = StrokeCap.round;
    c.drawLine(o, at(0, r * .58), hand(_blue, r * .06));
    c.drawLine(o, at(hour / 12, r * .38), hand(ink, r * .1));
    c.drawCircle(o, r * .07, Paint()..color = ink);
  }
  @override
  bool shouldRepaint(_ClockPainter o) => o.hour != hour;
}

class _RulerPainter extends CustomPainter {
  final int cm;
  _RulerPainter(this.cm);
  @override
  void paint(Canvas c, Size s) {
    const x0 = 20.0, step = 32.0;
    final end = x0 + cm * step;
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(4, 50, 356, 106), const Radius.circular(8)), Paint()..color = const Color(0xFFFFE7A3));
    for (var i = 0; i <= 10; i++) {
      c.drawLine(Offset(x0 + i * step, 50), Offset(x0 + i * step, 68), Paint()..color = ink..strokeWidth = 2.5);
      _text(c, '$i', Offset(x0 + i * step, 86), 20);
    }
    const y = 30.0;
    c.drawRect(Rect.fromLTRB(x0, y - 11, end - 18, y + 11), Paint()..color = const Color(0xFFFF8A65));
    c.drawPath(Path()..addPolygon([Offset(end - 18, y - 11), Offset(end, y), Offset(end - 18, y + 11)], true), Paint()..color = const Color(0xFFFFD9B0));
    c.drawCircle(Offset(end - 3, y), 3, Paint()..color = ink);
  }
  @override
  bool shouldRepaint(_RulerPainter o) => o.cm != cm;
}
