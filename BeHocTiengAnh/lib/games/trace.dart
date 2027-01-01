import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../data.dart';
import '../state.dart';
import '../ui.dart';

/// Tô chữ hoa rồi chữ thường. Nét tô chỉ hiện bên trong chữ nên luôn gọn đẹp.
class TraceGame extends StatefulWidget {
  final Unit u;
  const TraceGame(this.u, {super.key});
  @override
  State<TraceGame> createState() => TraceGameState();
}

const _grid = 56; // ô lưới kiểm tra độ phủ
const _brush = .085; // bán kính cọ theo cạnh khung

void paintGlyph(Canvas canvas, double s, String ch, Color color, [Offset shift = Offset.zero]) {
  final tp = TextPainter(textDirection: TextDirection.ltr,
      text: TextSpan(text: ch, style: TextStyle(fontFamily: 'Andika', fontSize: s * .82, height: 1, color: color)))..layout();
  tp.paint(canvas, Offset((s - tp.width) / 2, (s - tp.height) / 2) + shift * s);
  tp.dispose();
}

class TraceGameState extends State<TraceGame> {
  int i = 0;
  final strokes = <List<Offset>>[]; // toạ độ 0..1
  final paintTick = ValueNotifier(0);
  List<Offset> left = [];
  int total = 0;
  Offset shift = Offset.zero; // đưa phần mực của chữ vào giữa khung
  bool done = false;
  String get ch => i == 0 ? widget.u.letter : widget.u.letter.toLowerCase();
  double get covered => total == 0 ? 0 : 1 - left.length / total;

  @override
  void initState() { super.initState(); _load(); Sound.play(widget.u.letterSound); }
  @override
  void dispose() { paintTick.dispose(); super.dispose(); }

  Future<void> _load() async {
    final want = ch;
    final rec = ui.PictureRecorder();
    paintGlyph(Canvas(rec), _grid.toDouble(), want, Colors.black);
    final pic = rec.endRecording();
    final image = await pic.toImage(_grid, _grid);
    final data = await image.toByteData();
    image.dispose(); pic.dispose();
    if (!mounted || data == null || want != ch) return;
    setState(() {
      left = [
        for (var y = 0; y < _grid; y++)
          for (var x = 0; x < _grid; x++)
            if (data.getUint8((y * _grid + x) * 4 + 3) > 128) Offset((x + .5) / _grid, (y + .5) / _grid)
      ];
      total = left.length;
      if (total == 0) return;
      final xs = left.map((o) => o.dx), ys = left.map((o) => o.dy);
      shift = const Offset(.5, .5) - Offset((xs.reduce(min) + xs.reduce(max)) / 2, (ys.reduce(min) + ys.reduce(max)) / 2);
      left = [for (final o in left) o + shift];
    });
  }

  void clear() { setState(() { strokes.clear(); left = []; total = 0; }); _load(); }

  Future<void> add(Offset p, {bool start = false}) async {
    if (done || total == 0) return;
    if (start || strokes.isEmpty) strokes.add([]);
    final line = strokes.last;
    final from = line.isEmpty ? p : line.last;
    final steps = max(1, ((p - from).distance / (_brush / 2)).ceil());
    for (var k = 1; k <= steps; k++) {
      final q = Offset.lerp(from, p, k / steps)!;
      left.removeWhere((c) => (c - q).distance < _brush);
    }
    line.add(p);
    paintTick.value++;
    if (covered < .93) return;
    setState(() => done = true);
    Sound.sfx('yes'); Sound.play(widget.u.letterSound);
    await Future.delayed(const Duration(milliseconds: 1500));
    if (!mounted) return;
    if (i == 1) { celebrate(context, '${widget.u.no}/trace'); return; }
    setState(() { i = 1; done = false; strokes.clear(); left = []; total = 0; });
    _load();
  }

  @override
  Widget build(BuildContext context) => Scene(
        title: 'Tập tô chữ', tint: const Color(0xFFFFB3D4),
        child: Column(children: [
          ProgressDots(2, i),
          const SizedBox(height: 8),
          Text('Dùng ngón tay tô ${i == 0 ? 'chữ hoa' : 'chữ thường'} nhé!', style: const TextStyle(fontSize: 21, color: ink)),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: LayoutBuilder(builder: (_, b) {
                    final s = b.maxWidth;
                    return Listener(
                      key: const ValueKey('pad'), behavior: HitTestBehavior.opaque,
                      onPointerDown: (e) => add(e.localPosition / s, start: true),
                      onPointerMove: (e) => add(e.localPosition / s),
                      child: Container(
                        decoration: BoxDecoration(color: done ? const Color(0xFFE3FBE9) : Colors.white, borderRadius: BorderRadius.circular(40)),
                        child: CustomPaint(size: Size.square(s), painter: total == 0 ? null : _TracePainter(ch, shift, strokes, paintTick)),
                      ),
                    );
                  }),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 22),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              BigButton('Tô lại', color: const Color(0xFFB388FF), onTap: done ? null : clear),
              const SizedBox(width: 18),
              SpeakerButton(size: 62, onTap: () => Sound.play(widget.u.letterSound)),
            ]),
          ),
        ]),
      );
}

class _TracePainter extends CustomPainter {
  final String ch;
  final Offset shift;
  final List<List<Offset>> strokes;
  _TracePainter(this.ch, this.shift, this.strokes, Listenable tick) : super(repaint: tick);
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width, r = Offset.zero & size;
    paintGlyph(canvas, s, ch, const Color(0xFFE9CFEF), shift);
    canvas.saveLayer(r, Paint());
    final p = Paint()
      ..style = PaintingStyle.stroke ..strokeWidth = s * _brush * 2 ..strokeCap = StrokeCap.round ..strokeJoin = StrokeJoin.round
      ..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [Color(0xFFFF6FAE), Color(0xFFFFA94D), Color(0xFF58C98B), Color(0xFF4DB6E8), Color(0xFFB388FF)]).createShader(r);
    for (final l in strokes) {
      if (l.isEmpty) continue;
      final path = Path()..moveTo(l.first.dx * s, l.first.dy * s)..lineTo(l.first.dx * s + .1, l.first.dy * s);
      for (final o in l.skip(1)) { path.lineTo(o.dx * s, o.dy * s); }
      canvas.drawPath(path, p);
    }
    canvas.saveLayer(r, Paint()..blendMode = BlendMode.dstIn);
    paintGlyph(canvas, s, ch, Colors.black, shift);
    canvas.restore();
    canvas.restore();
  }
  @override
  bool shouldRepaint(_TracePainter old) => true;
}
