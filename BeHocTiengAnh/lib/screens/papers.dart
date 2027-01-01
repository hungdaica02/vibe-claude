import 'dart:math';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../data.dart';
import '../state.dart';
import '../ui.dart';

List<String> _range(String name, int from, int to) => [for (var i = from; i <= to; i++) '$name$i'];

PaperSet workbookSet(Unit u) => PaperSet('Bài ${u.no}', 'Vở bài tập ${u.no}', _range('wb', u.no * 3 + 1, u.no * 3 + 3),
    doneKey: '${u.no}/work', tracks: [Track(0, 'Bài nghe', 'headphone', 'book/audio/wb${u.no + 1}.mp3')], unit: u.no);

/// Trang đầu của từng bài và từng phần ôn tập trong file bài tập bổ trợ.
const _botro = [(2, '1'), (9, '2'), (16, '3'), (23, '4'), (30, 'r1'), (33, '5'), (40, '6'), (47, '7'), (54, '8'), (61, 'r2'),
  (64, '9'), (71, '10'), (78, '11'), (85, '12'), (92, 'r3'), (95, '13'), (102, '14'), (109, '15'), (116, '16'), (123, 'r4'), (126, '')];

final collections = [
  Collection('week', 'Phiếu cuối tuần', '35 tuần', 'sunflower', const Color(0xFFFFA726), [
    for (var w = 1; w <= 35; w++) PaperSet('Tuần $w', 'Tuần $w', _range('week', w * 2, w * 2 + 1), doneKey: 'week/$w'),
    PaperSet('Đáp án', 'Đáp án phiếu cuối tuần', _range('week', 72, 86), parents: true),
  ]),
  Collection('botro', 'Bài tập vui', '16 bài và 4 phần ôn', 'cupcake', const Color(0xFFFF7EB6), [
    for (var i = 0; i < _botro.length - 1; i++)
      PaperSet(_botro[i].$2.startsWith('r') ? 'Ôn ${_botro[i].$2[1]}' : 'Bài ${_botro[i].$2}',
          'Bài tập vui ${_botro[i].$2.startsWith('r') ? 'ôn ${_botro[i].$2[1]}' : _botro[i].$2}',
          _range('botro', _botro[i].$1, _botro[i + 1].$1 - 1), doneKey: 'botro/${_botro[i].$2}'),
  ]),
  Collection('luyen', 'Vở luyện viết', '16 bài', 'pencil', const Color(0xFFB388FF), [
    for (final u in units) PaperSet('Bài ${u.no}', 'Luyện viết ${u.no}', _range('luyen', u.no * 2 - 1, u.no * 2), doneKey: 'luyen/${u.no}'),
  ]),
  Collection('wb', 'Vở bài tập', '16 bài, có bài nghe', 'headphone', const Color(0xFF4DB6E8), [
    for (final u in units) workbookSet(u),
    PaperSet('Đáp án', 'Đáp án vở bài tập', _range('wb', 52, 59), parents: true),
  ]),
];

/// Sách và phiếu của một lớp; có [unit] thì chỉ hiện phần thuộc bài đó.
class PapersScreen extends StatelessWidget {
  final int grade;
  final int? unit;
  const PapersScreen({super.key, this.grade = 1, this.unit});
  String get base => grade == 1 ? '/papers' : '/g/$grade/papers';
  List<Collection> get shown => grade == 1 ? collections : grades[grade]!.docs;
  @override
  Widget build(BuildContext context) => Scene(
        title: unit != null ? 'Sách và phiếu bài $unit' : grade == 1 ? 'Phiếu bài tập' : 'Sách và phiếu lớp $grade', tint: const Color(0xFFA8E6CF),
        child: ListenableBuilder(
          listenable: Progress.instance,
          builder: (context, _) => Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 940),
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 30), children: [
                for (final c in shown) if (unit == null || c.sets.any((s) => s.unit == unit)) ...[
                  Row(children: [
                    Art(c.art, 46), const SizedBox(width: 10),
                    Expanded(child: Text.rich(TextSpan(text: c.title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: ink),
                        children: [TextSpan(text: '   ${c.note}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500))]))),
                  ]),
                  const SizedBox(height: 10),
                  Wrap(spacing: 10, runSpacing: 14, children: [
                    for (final (i, s) in c.sets.indexed) if (unit == null || s.unit == unit)
                      Squishy(
                        label: '${c.title} ${s.label}', radius: 20, padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                        color: s.parents ? Colors.white : c.color,
                        onTap: () => Navigator.pushNamed(context, '$base/${c.id}/$i'),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Text(s.label, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: s.parents ? ink : Colors.white)),
                          if (s.tracks.isNotEmpty && grade > 1) Padding(padding: const EdgeInsets.only(left: 5), child: Icon(Icons.headphones_rounded, size: 19, color: s.parents ? ink : Colors.white)),
                          if (Progress.instance.has(s.doneKey)) ...[const SizedBox(width: 5), const Art('star', 22)],
                        ]),
                      ),
                  ]),
                  const SizedBox(height: 26),
                ],
              ]),
            ),
          ),
        ),
      );
}

const _inks = [Color(0xFFF0307F), Color(0xFF7E57C2), Color(0xFF1E88E5), Color(0xFF2EAF6B), Color(0xFFFF9800), Color(0xFF4A3B52)];

/// Trang bài tập bé viết, nối, tô màu trực tiếp lên.
class InkScreen extends StatefulWidget {
  final PaperSet set;
  const InkScreen(this.set, {super.key});
  @override
  State<InkScreen> createState() => InkScreenState();
}

class InkScreenState extends State<InkScreen> {
  int i = 0, color = 0;
  bool erase = false, zoom = false, ready = false;
  List<Stroke> strokes = [];
  final tick = ValueNotifier(0);
  final view = TransformationController();
  int? pointer;
  String get page => widget.set.pages[i];

  @override
  void initState() { super.initState(); _load(); }
  @override
  void dispose() { tick.dispose(); view.dispose(); super.dispose(); }

  Future<void> _load() async {
    final want = page;
    ready = false; strokes = [];
    final s = await InkStore.load(want);
    if (mounted && want == page) setState(() { strokes = s; ready = true; });
  }

  void _changed() { tick.value++; InkStore.save(page, strokes); }
  void go(int d) { setState(() { i += d; pointer = null; view.value = Matrix4.identity(); _load(); }); }

  void down(PointerDownEvent e, double w) {
    if (zoom || !ready || pointer != null || (e.kind == PointerDeviceKind.mouse && e.buttons != kPrimaryButton)) return;
    pointer = e.pointer;
    if (!erase) strokes.add(Stroke(color, []));
    _at(e.localPosition, w);
  }

  void _at(Offset o, double w) {
    final p = ((o.dx / w * 1000).round(), (o.dy / w * 1000).round());
    double far((int, int) q) => sqrt(pow(q.$1 - p.$1, 2) + pow(q.$2 - p.$2, 2));
    if (erase) {
      strokes.removeWhere((s) => s.points.any((q) => far(q) < 18));
    } else {
      final l = strokes.last.points;
      if (l.isNotEmpty && far(l.last) < 4) return;
      l.add(p);
    }
    tick.value++;
  }

  void move(PointerMoveEvent e, double w) { if (e.pointer == pointer) _at(e.localPosition, w); }
  void up(PointerEvent e) { if (e.pointer == pointer) { pointer = null; _changed(); } }

  @override
  Widget build(BuildContext context) {
    final s = widget.set, last = i == s.pages.length - 1, t = s.tracks.length == 1 ? s.tracks.first : null;
    return Scene(
      title: s.title, tint: const Color(0xFFA8E6CF),
      child: Column(children: [
        if (!s.parents)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: Row(children: [
              if (t != null)
                ListenableBuilder(
                  listenable: Listenable.merge([Sound.playing, Sound.paused]),
                  builder: (_, _) {
                    final on = Sound.playing.value == t.asset && !Sound.paused.value;
                    return _tool(on ? Icons.pause_rounded : Icons.volume_up_rounded, on, 'Bài nghe', () => Sound.toggle(t.asset));
                  },
                ),
              if (s.tracks.length > 1) _tool(Icons.headphones_rounded, false, 'Băng nghe', () => showTracks(context, s.title, s.tracks)),
              for (final (k, c) in _inks.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Semantics(
                    button: true, label: 'Màu ${k + 1}',
                    child: GestureDetector(
                      onTap: () => setState(() { color = k; erase = zoom = false; }),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150), width: 42, height: 42,
                        decoration: BoxDecoration(color: c, shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: !erase && !zoom && color == k ? 3 : 10)),
                      ),
                    ),
                  ),
                ),
              _tool(Icons.auto_fix_high_rounded, erase, 'Tẩy', () => setState(() { erase = true; zoom = false; })),
              _tool(Icons.undo_rounded, false, 'Bỏ nét vừa vẽ', () { if (strokes.isNotEmpty) { strokes.removeLast(); _changed(); } }),
              _tool(Icons.zoom_in_rounded, zoom, 'Phóng to', () => setState(() { zoom = !zoom; erase = false; })),
              _tool(Icons.delete_outline_rounded, false, 'Xoá hết', () async {
                final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
                  title: const Text('Xoá hết nét vẽ trang này?'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Giữ lại')),
                    TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Xoá')),
                  ]));
                if (ok == true && mounted) { strokes.clear(); _changed(); }
              }),
            ]),
          ),
        Expanded(
          child: ClipRect(
            child: InteractiveViewer(
              transformationController: view, maxScale: 5,
              panEnabled: zoom || s.parents, scaleEnabled: zoom || s.parents,
              child: Center(
                child: Stack(children: [
                  Image.asset(pageAsset(page), fit: BoxFit.contain, semanticLabel: 'Trang ${i + 1}'),
                  if (!s.parents)
                    Positioned.fill(
                      child: LayoutBuilder(builder: (_, b) => Listener(
                        key: const ValueKey('ink'), behavior: HitTestBehavior.opaque,
                        onPointerDown: (e) => down(e, b.maxWidth), onPointerMove: (e) => move(e, b.maxWidth), onPointerUp: up, onPointerCancel: up,
                        child: CustomPaint(size: Size.infinite, painter: _InkPainter(strokes, tick)),
                      )),
                    ),
                ]),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Squishy(label: 'Trang trước', padding: const EdgeInsets.all(8), onTap: i == 0 ? null : () => go(-1),
                child: Icon(Icons.chevron_left_rounded, size: 34, color: i == 0 ? Colors.black12 : pink)),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text('${i + 1} / ${s.pages.length}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: ink))),
            if (last && !s.parents)
              BigButton('Xong', art: 'star', onTap: () => celebrate(context, s.doneKey))
            else
              Squishy(label: 'Trang sau', padding: const EdgeInsets.all(8), onTap: last ? null : () => go(1),
                  child: Icon(Icons.chevron_right_rounded, size: 34, color: last ? Colors.black12 : pink)),
          ]),
        ),
      ]),
    );
  }

  Widget _tool(IconData icon, bool on, String label, VoidCallback tap) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Tooltip(message: label, child: Squishy(label: label, radius: 18, padding: const EdgeInsets.all(7), color: on ? pink : Colors.white, onTap: tap,
            child: Icon(icon, size: 28, color: on ? Colors.white : pink))),
      );
}

class _InkPainter extends CustomPainter {
  final List<Stroke> strokes;
  _InkPainter(this.strokes, Listenable tick) : super(repaint: tick);
  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 1000;
    canvas.clipRect(Offset.zero & size);
    for (final s in strokes) {
      if (s.points.isEmpty) continue;
      final a = s.points.first;
      final path = Path()..moveTo(a.$1 * k, a.$2 * k)..lineTo(a.$1 * k + .1, a.$2 * k);
      for (final q in s.points.skip(1)) { path.lineTo(q.$1 * k, q.$2 * k); }
      canvas.drawPath(path, Paint()
        ..color = _inks[s.color % _inks.length].withValues(alpha: .85) ..style = PaintingStyle.stroke
        ..strokeWidth = 7 * k ..strokeCap = StrokeCap.round ..strokeJoin = StrokeJoin.round);
    }
  }
  @override
  bool shouldRepaint(_InkPainter old) => true;
}

/// Danh sách băng nghe mở từ dưới lên, trang sách vẫn nhìn thấy phía trên.
void showTracks(BuildContext context, String title, List<Track> tracks) => showModalBottomSheet<void>(
      context: context, showDragHandle: true, backgroundColor: const Color(0xFFFFF5FA), barrierColor: const Color(0x335B3A6B),
      builder: (_) => SafeArea(child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Column(children: [
          Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: ink)),
          const SizedBox(height: 12), TrackButtons(tracks),
        ]),
      )),
    );

class TrackButtons extends StatelessWidget {
  final List<Track> tracks;
  const TrackButtons(this.tracks, {super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([Sound.playing, Sound.paused]),
        builder: (_, _) => Wrap(spacing: 10, runSpacing: 12, alignment: WrapAlignment.center, children: [
          for (final t in tracks)
            Builder(builder: (_) {
              final here = Sound.playing.value == t.asset, on = here && !Sound.paused.value;
              return Squishy(
                radius: 20, label: t.label, color: here ? const Color(0xFFFFD6E8) : Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7), onTap: () => Sound.toggle(t.asset),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Art(t.art, 25), const SizedBox(width: 6),
                  Text(t.label, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: ink)),
                  Icon(on ? Icons.pause_rounded : Icons.play_arrow_rounded, color: pink, size: 26),
                ]));
            }),
        ]),
      );
}
