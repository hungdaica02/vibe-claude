import 'dart:math';

import 'package:flutter/material.dart';
import '../data/lessons.dart';
import '../data/model.dart';
import '../figs.dart';
import '../state.dart';
import '../teach.dart';
import '../ui.dart';

/// Làm từng câu: trả lời, xem giải thích, bấm Tiếp tục. Sai lần đầu được thử lại một lần.
class QuizScreen extends StatefulWidget {
  final String title;
  final Color color;
  final List<Item> Function() make;
  const QuizScreen({super.key, required this.title, required this.color, required this.make});
  @override
  State<QuizScreen> createState() => QuizScreenState();
}

class QuizScreenState extends State<QuizScreen> {
  late List<Item> items;
  int i = 0, good = 0;
  final wrong = <String>{};    // đáp án đã chọn sai ở câu này
  final picked = <int>[];      // câu xếp thứ tự: vị trí các mảnh đã chọn
  final missed = <Item>[];
  String typed = '';
  bool over = false, right = false, finished = false;
  final scroll = ScrollController();

  Q get q => items[i].q;
  bool get hinting => !over && wrong.isNotEmpty;

  @override
  void initState() { super.initState(); items = widget.make(); _read(); }
  @override
  void dispose() { Sound.stop(); scroll.dispose(); super.dispose(); }

  void _read({bool story = false}) {
    final l = items[i].lesson, ask = askSay(l, q), f = q.fig;
    if (!story || f is! StoryFig) { Sound.say(ask); return; }
    final text = teachSay(l, '${f.title}. ${f.text}');
    Sound.say('$text $ask', [text, ask]);
  }

  void answer(String v) {
    if (over) return;
    final ok = q.check(v), first = wrong.isEmpty;
    setState(() {
      if (!ok) wrong.add(v);
      over = ok || !first;
      right = ok;
      if (!over) { typed = ''; picked.clear(); }
      if (over) { if (ok && first) { good++; } else { missed.add(items[i]); } }
    });
    if (over) Progress.instance.record(items[i].lesson, ok && first);
    Sound.sfx(ok ? 'yes' : 'no');
    Sound.say(ok ? 'Đúng rồi!' : over ? (Sound.hasVoice ? whySay(items[i].lesson, q) : endSay(items[i].lesson, q)) : 'Chưa đúng, bé thử lại nhé');
  }

  void next() {
    if (i + 1 == items.length) { _finish(); return; }
    setState(() { i++; wrong.clear(); picked.clear(); typed = ''; over = right = false; });
    if (scroll.hasClients) scroll.jumpTo(0);
    _read();
  }

  Future<void> _finish() async {
    Sound.stop();
    setState(() => finished = true);
    // Đề quá ngắn thì không tính sao.
    final n = items.length, sticker = n >= 5 ? Progress.instance.addStar() : null;
    final again = await party(context, title: good == n ? 'Tuyệt vời!' : 'Bé làm xong rồi!', text: 'Bé đúng ngay $good/$n câu', sticker: sticker, again: 'Làm đề mới', go: missed.isEmpty ? 'Xong' : 'Xem câu sai');
    if (!mounted) return;
    if (again) {
      setState(() { items = widget.make(); i = good = 0; wrong.clear(); picked.clear(); missed.clear(); typed = ''; over = right = finished = false; });
      _read();
    } else if (missed.isEmpty) { Navigator.maybePop(context); }
  }

  /// Màn hình thấp (điện thoại): thu gọn để thấy cả câu hỏi lẫn phần trả lời.
  bool low = false;
  /// Điện thoại xoay ngang: câu hỏi bên trái, trả lời bên phải.
  bool split = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final s = MediaQuery.sizeOf(context);
    low = s.height < 820;
    split = s.height < 520 && s.width >= 560;
  }

  @override
  Widget build(BuildContext context) => Scene(
        title: widget.title, tint: widget.color,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: split ? 960 : 700),
            child: finished ? _summary() : Column(children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Row(children: [
                  Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: (i + (over ? 1 : 0)) / items.length, minHeight: 12, color: widget.color, backgroundColor: Colors.white))),
                  const SizedBox(width: 10),
                  Text('Câu ${i + 1}/${items.length}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: ink)),
                ]),
              ),
              Expanded(child: split
                  ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(child: SingleChildScrollView(controller: scroll, padding: const EdgeInsets.fromLTRB(14, 8, 7, 12), child: _question())),
                      Expanded(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(7, 8, 14, 12), child: _answers())),
                    ])
                  : SingleChildScrollView(controller: scroll, padding: const EdgeInsets.fromLTRB(14, 10, 14, 16), child: Column(children: [_question(), SizedBox(height: low ? 10 : 16), _answers()]))),
              if (over || hinting) _feedback(),
            ]),
          ),
        ),
      );

  Widget _question() => Container(
        padding: EdgeInsets.all(low ? 12 : 16), decoration: BoxDecoration(color: Colors.white.withValues(alpha: .82), borderRadius: BorderRadius.circular(30)),
        child: Column(children: [
          Row(children: [
            SpeakerButton(size: 46, onTap: () => _read(story: true)), const SizedBox(width: 12),
            Expanded(child: Text(q.text, style: TextStyle(fontFamily: 'Andika', fontSize: low ? 21 : 24, height: 1.35, color: ink))),
          ]),
          if (q.fig != null) Padding(padding: EdgeInsets.only(top: low ? 8 : 12), child: FigView(q.fig!, height: low ? 125 : 170)),
        ]),
      );

  Widget _answers() => switch (q.kind) { Kind.pick => _pick(), Kind.number => _number(), Kind.order => _order() };

  Widget _feedback() => Container(
        width: double.infinity, margin: EdgeInsets.fromLTRB(12, 0, 12, low ? 8 : 12), padding: EdgeInsets.fromLTRB(16, low ? 6 : 10, 16, low ? 10 : 14),
        decoration: BoxDecoration(color: right ? const Color(0xFFDDF8E6) : const Color(0xFFFFF0D6), borderRadius: BorderRadius.circular(26)),
        child: Column(children: [
          Text(right ? 'Đúng rồi! ${q.why}' : over ? 'Đáp án: ${q.answer}${q.unit.isEmpty ? '' : ' ${q.unit}'}. ${q.why}' : 'Chưa đúng, bé thử lại nhé!',
              textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Andika', fontSize: low ? 17 : 19, height: 1.3, color: right ? green : const Color(0xFF8A5300))),
          if (over) ...[const SizedBox(height: 8), BigButton(i + 1 == items.length ? 'Xem kết quả' : 'Tiếp tục', onTap: next)],
        ]),
      );

  Widget _pick() => LayoutBuilder(builder: (_, b) {
        final short = q.options.every((o) => o.length <= 9), cols = short && q.options.length != 3 ? 2 : short ? 3 : b.maxWidth > 560 ? 2 : 1;
        final w = (b.maxWidth - 14 * (cols - 1)) / cols - .01;
        return Wrap(spacing: 14, runSpacing: 14, children: [
          for (final o in q.options)
            SizedBox(width: w, child: Opacity(
              opacity: wrong.contains(o) && !over ? .45 : 1,
              child: Squishy(
                key: ValueKey('opt-$o'), label: o, radius: 24, padding: EdgeInsets.symmetric(horizontal: 12, vertical: low ? 7 : 10),
                color: over && o == q.answer ? const Color(0xFF8EE6A8) : wrong.contains(o) ? const Color(0xFFFFC1B8) : Colors.white,
                onTap: over || wrong.contains(o) ? null : () => answer(o),
                child: Center(child: Text(o, textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Andika', fontSize: short ? (low ? 27 : 32) : (low ? 20 : 23), height: 1.35, color: ink))),
              ),
            )),
        ]);
      });

  Widget _number() => Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.center, children: [
          Container(
            constraints: const BoxConstraints(minWidth: 120), height: low ? 52 : 70, alignment: Alignment.center, padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(color: over ? const Color(0xFF8EE6A8) : Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: widget.color, width: 3)),
            child: Text(over ? q.answer : typed.isEmpty ? '?' : typed, style: TextStyle(fontSize: low ? 32 : 40, height: 1, fontWeight: FontWeight.w800, color: typed.isEmpty && !over ? const Color(0xFFCBB6D6) : ink)),
          ),
          if (q.unit.isNotEmpty) Padding(padding: const EdgeInsets.only(left: 12), child: Text(q.unit, style: const TextStyle(fontSize: 26, color: ink))),
        ]),
        SizedBox(height: low ? 10 : 14),
        if (!over)
          SizedBox(width: split ? 290 : 330, child: LayoutBuilder(builder: (_, box) => Wrap(spacing: split ? 8 : 12, runSpacing: split ? 9 : low ? 11 : 14, alignment: WrapAlignment.center, children: [
            for (final d in ['1', '2', '3', '4', '5', '6', '7', '8', '9', 'x', '0', 'ok'])
              SizedBox(width: min(split ? 90.0 : 100.0, ((box.maxWidth - (split ? 16 : 24)) / 3).floorToDouble()), height: split ? 40 : low ? 48 : 58, child: Squishy(
                key: ValueKey('key-$d'), radius: 20, padding: EdgeInsets.zero, label: d == 'x' ? 'Xoá' : d == 'ok' ? 'Trả lời' : d,
                color: d == 'ok' ? (typed.isEmpty ? const Color(0xFFD5E8DB) : const Color(0xFF3BAA6B)) : d == 'x' ? softPink : Colors.white,
                onTap: d == 'ok' ? (typed.isEmpty ? null : () => answer('${int.parse(typed)}')) : () => setState(() {
                  if (d == 'x') { if (typed.isNotEmpty) typed = typed.substring(0, typed.length - 1); } else if (typed.length < 5) { typed += d; }
                }),
                child: Center(child: d == 'x' ? const Icon(Icons.backspace_rounded, color: pink, size: 28) : d == 'ok' ? const Icon(Icons.check_rounded, color: Colors.white, size: 38)
                    : Text(d, style: const TextStyle(fontSize: 32, height: 1, fontWeight: FontWeight.w700, color: ink))),
              )),
          ]))),
      ]);

  Widget _order() {
    final sep = q.answer == q.order.join(', ') ? ', ' : ' ', long = q.order.any((o) => o.length > 14);
    Widget tile(int k, {bool used = false}) => Opacity(opacity: used ? .25 : 1, child: Squishy(
          key: used ? null : ValueKey('tile-$k'), radius: 20, padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8), onTap: used || over ? null : () => _tap(k, sep),
          child: Text(q.options[k], textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Andika', fontSize: long ? 20 : 28, height: 1.3, color: ink))));
    return Column(children: [
      Container(
        width: double.infinity, constraints: const BoxConstraints(minHeight: 76), padding: const EdgeInsets.all(12), alignment: Alignment.center,
        decoration: BoxDecoration(color: over ? const Color(0xFF8EE6A8) : Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: widget.color, width: 3)),
        child: Text(over ? q.answer : picked.isEmpty ? 'Bấm lần lượt các ô bên dưới' : picked.map((k) => q.options[k]).join(sep), textAlign: TextAlign.center,
            style: TextStyle(fontFamily: 'Andika', fontSize: picked.isEmpty && !over ? 19 : long ? 20 : 27, height: 1.35, color: ink)),
      ),
      const SizedBox(height: 16),
      if (!over) Wrap(spacing: 12, runSpacing: 14, alignment: WrapAlignment.center, children: [for (var k = 0; k < q.options.length; k++) tile(k, used: picked.contains(k))]),
      if (!over && picked.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 16), child: TextButton.icon(onPressed: () => setState(() => picked.removeLast()), icon: const Icon(Icons.undo_rounded), label: const Text('Bỏ ô vừa chọn', style: TextStyle(fontSize: 18)))),
    ]);
  }

  void _tap(int k, String sep) {
    setState(() => picked.add(k));
    if (picked.length == q.options.length) { answer(picked.map((k) => q.options[k]).join(sep)); } else { Sound.sfx('pop'); }
  }

  Widget _summary() => ListView(padding: const EdgeInsets.all(16), children: [
        Text('Bé đúng ngay $good/${items.length} câu', textAlign: TextAlign.center, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: pink)),
        if (missed.isNotEmpty) const Text('Mình xem lại các câu này nhé', textAlign: TextAlign.center, style: TextStyle(fontSize: 19, color: ink)),
        const SizedBox(height: 12),
        for (final m in missed)
          Container(
            margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: Colors.white.withValues(alpha: .85), borderRadius: BorderRadius.circular(24)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (m.q.fig != null && m.q.fig is! StoryFig) Center(child: FigView(m.q.fig!, height: 110)),
              Text(m.q.text, style: const TextStyle(fontFamily: 'Andika', fontSize: 20, height: 1.35, color: ink)),
              Text('${m.q.answer} ${m.q.unit}'.trim(), style: const TextStyle(fontFamily: 'Andika', fontSize: 22, height: 1.4, color: green)),
              Text(m.q.why, style: const TextStyle(fontSize: 17, color: Color(0xFF7A5E88))),
            ]),
          ),
        const SizedBox(height: 8),
        Center(child: BigButton('Xong', art: 'star', onTap: () => Navigator.maybePop(context))),
      ]);
}
