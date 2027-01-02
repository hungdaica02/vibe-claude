import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/model.dart';
import '../figs.dart';
import '../speech/speech.dart';
import '../state.dart';
import '../teach.dart' as t;
import '../ui.dart';

/// Tự dạy: bấm một lần rồi app tự giảng, tự sang trang cho đến hết bài. Dành cho tivi.
/// Nút OK (hoặc chạm màn hình): dừng / học tiếp. Trái, phải: lùi, tới một trang. Lên: tới nút Đã học, Chọn bài; xuống: về lại bài.
class TeachScreen extends StatefulWidget {
  final List<Lesson> lessons;
  final int review; // > 0: tự ôn tập bấy nhiêu câu thay vì dạy bài
  const TeachScreen(this.lessons, {super.key, this.review = 0});
  @override
  State<TeachScreen> createState() => TeachScreenState();
}

class TeachScreenState extends State<TeachScreen> {
  bool get reviewing => widget.review > 0;
  late List<t.Beat> beats = _make();
  List<t.Beat> _make() => reviewing ? t.teachReview(widget.lessons, widget.review, Progress.instance.weight, Random()) : t.teachAll(widget.lessons);
  final _node = FocusNode(debugLabel: 'teach'), _top = FocusNode(debugLabel: 'teach-top');
  int i = 0, _run = 0;
  bool playing = true, blocked = false, ended = false;
  Timer? _timer;
  Completer<void>? _resting;
  /// Theo lời cô: từ đang đọc, số hình đã hiện (null là hết), hình đang chỉ vào.
  final live = ValueNotifier<(int, int?, int)>((-1, null, -1));
  Timer? _tick;
  final _since = Stopwatch();

  @override
  void initState() {
    super.initState();
    if (beats.isEmpty) { ended = true; return; }
    keepAwake(true);
    _play();
  }
  @override
  void dispose() { _halt(); keepAwake(false); _node.dispose(); _top.dispose(); live.dispose(); super.dispose(); }

  void _halt() {
    _run++;
    _timer?.cancel();
    _tick?.cancel();
    if (_resting?.isCompleted == false) _resting!.complete();
    Sound.stop();
  }
  Future<void> _rest(double s) {
    final c = _resting = Completer<void>();
    _timer = Timer(Duration(milliseconds: (s * 1000).round()), () { if (!c.isCompleted) c.complete(); });
    return c.future;
  }

  /// Chạy từ nhịp hiện tại. Mỗi lần dừng hoặc nhảy trang, [_run] đổi và vòng cũ tự kết thúc.
  Future<void> _play() async {
    final run = ++_run;
    while (true) {
      for (final b in beats.skip(i + 1).take(2)) { if (Sound.enabled) preloadClip(t.clipUrl(b.say)); }
      _follow();
      final ok = await Sound.narrate(beats[i].say);
      if (!mounted || run != _run) return;
      _tick?.cancel();
      live.value = (-1, null, -1);
      if (!ok) { setState(() { playing = false; blocked = true; }); return; }
      await _rest(beats[i].think ? thinkTimes[Progress.instance.think].toDouble() : beats[i].rest * paceRest[Progress.instance.pace]);
      if (!mounted || run != _run) return;
      if (i == beats.length - 1) { _node.unfocus(); setState(() => ended = true); keepAwake(false); return; }
      setState(() => i++);
    }
  }

  /// Cho chữ sáng và hình hiện ra theo đúng lời đang đọc.
  void _follow() {
    _tick?.cancel();
    live.value = (-1, null, -1);
    if (!Sound.enabled) return;
    final b = beats[i], f = b.page.tip?.fig ?? b.page.q?.fig, marks = Sound.marks[t.clipName(b.say)] ?? const <int>[], total = f is CountFig ? f.n + f.n2 : 0;
    final fresh = total > 1 && b.page.part == t.Part.tip && (i == 0 || !identical(beats[i - 1].page, b.page)), hits = total == 0 ? const <(int, int)>[] : t.countHits(b.say, total);
    final point = hits.isEmpty && total > 0 && b.answer && b.page.q?.answer == '$total' && marks.isNotEmpty && b.say.contains('đếm'), step = min(450, 2600 ~/ max(1, total));
    _since..reset()..start();
    void look() {
      final ms = clipMs(), at = ms ~/ 10;
      var word = -1, hot = -1;
      if (ms > 0) { for (var k = 0; k < marks.length && marks[k] <= at; k++) { word = k; } }
      for (final (k, n) in hits) { if (word >= k) hot = n - 1; }
      if (hits.isNotEmpty && word > hits.last.$1 + 1) hot = -1;
      if (point && word >= 0) hot = min(total - 1, at * total ~/ (marks.last + 60));
      live.value = (word, fresh && _since.elapsedMilliseconds < step * total ? _since.elapsedMilliseconds ~/ step : null, hot);
    }
    look();
    _tick = Timer.periodic(const Duration(milliseconds: 80), (_) => look());
  }

  /// Chữ [show] với từ đang đọc được tô sáng, nếu [show] khớp từng từ với lời [say].
  Widget _karaoke(String show, String say, int word, TextStyle style, {TextAlign align = TextAlign.center}) {
    final parts = RegExp(r'\s*\S+').allMatches(show).map((m) => m[0]!).toList();
    if (word < 0 || parts.length != say.trim().split(RegExp(r'\s+')).length) return Text(show, textAlign: align, style: style);
    return Text.rich(TextSpan(children: [
      for (final (k, p) in parts.indexed) TextSpan(text: p, style: k == word ? const TextStyle(color: Color(0xFFD81B72)) : null),
    ]), textAlign: align, style: style);
  }

  void toggle() {
    if (ended) return;
    if (playing) { _halt(); setState(() => playing = false); keepAwake(false); return; }
    setState(() { playing = true; blocked = false; });
    keepAwake(true);
    _play();
  }

  void jump(int dir) {
    if (ended) return;
    var k = i;
    final here = beats[i].page;
    while (k > 0 && identical(beats[k - 1].page, here)) { k--; }
    if (dir > 0) {
      while (k < beats.length - 1 && identical(beats[k].page, here)) { k++; }
    } else if (k > 0) {
      final before = beats[--k].page;
      while (k > 0 && identical(beats[k - 1].page, before)) { k--; }
    }
    _halt();
    setState(() { i = k; playing = true; blocked = false; });
    keepAwake(true);
    _play();
  }

  KeyEventResult _key(FocusNode _, KeyEvent e) {
    if (ended || e is! KeyDownEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (!_node.hasPrimaryFocus) {
      if (k != LogicalKeyboardKey.arrowDown) return KeyEventResult.ignored;
      _node.requestFocus();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowUp && !reviewing) { _top.requestFocus(); return KeyEventResult.handled; }
    if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.numpadEnter || k == LogicalKeyboardKey.select || k == LogicalKeyboardKey.space ||
        k == LogicalKeyboardKey.mediaPlayPause || k == LogicalKeyboardKey.mediaPlay || k == LogicalKeyboardKey.mediaPause) { toggle(); return KeyEventResult.handled; }
    if (k == LogicalKeyboardKey.arrowRight) { jump(1); return KeyEventResult.handled; }
    if (k == LogicalKeyboardKey.arrowLeft) { jump(-1); return KeyEventResult.handled; }
    return KeyEventResult.ignored;
  }

  void again() {
    setState(() { if (reviewing) beats = _make(); ended = false; playing = true; i = 0; });
    _node.requestFocus();
    keepAwake(true);
    _play();
  }
  void home() => Navigator.of(context).popUntil((r) => r.isFirst);
  /// Bấm "Đã học" giữa chừng: tính bài đang dạy là đã học, sang bài kế tiếp của buổi hoặc kết thúc.
  void learnedNow() {
    final l = beats[i].page.lesson, next = beats.indexWhere((b) => b.page.lesson.id != l.id, i);
    _halt();
    Progress.instance.markLearned(l);
    Sound.sfx('win');
    setState(() { playing = true; blocked = false; if (next < 0) { ended = true; } else { i = next; } });
    if (ended) { _node.unfocus(); keepAwake(false); return; }
    _node.requestFocus();
    keepAwake(true);
    _play();
  }
  /// Mở bảng mọi bài để chọn bài khác cho cô dạy; đang mở từ bảng thì quay về bảng đó.
  void pick() {
    final n = Navigator.of(context), s = beats.isEmpty ? Subject.toan : beats[i].page.lesson.subject;
    var found = false;
    _halt();
    n.popUntil((r) => r.isFirst || (found = r.settings.name?.startsWith('/teachlist') ?? false));
    if (!found) n.pushNamed('/teachlist/${s.name}');
  }
  void learned() {
    for (final l in widget.lessons) { Progress.instance.markLearned(l); }
    Sound.sfx('win');
    home();
  }

  Widget _tool(String key, String text, IconData icon, Color color, double unit, VoidCallback go, {FocusNode? node}) => Squishy(
        key: ValueKey(key), node: node, label: text, color: color, radius: unit, padding: EdgeInsets.symmetric(horizontal: unit * .6, vertical: unit * .2), onTap: go,
        child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, color: Colors.white, size: unit), SizedBox(width: unit * .25),
          Text(text, maxLines: 1, style: TextStyle(fontSize: unit * .85, fontWeight: FontWeight.w800, color: Colors.white)),
        ]),
      );
  /// Hai nút luôn có sẵn từ đầu bài.
  List<Widget> _tools(Lesson l, double unit) {
    final done = Progress.instance.isLearned(l.id);
    return [
      if (done) Row(mainAxisSize: MainAxisSize.min, children: [Art('star', unit * 1.2), SizedBox(width: unit * .2), Text('Bài đã học', style: TextStyle(fontSize: unit * .8, fontWeight: FontWeight.w700, color: ink))])
      else _tool('teach-learned', 'Đã học', Icons.check_rounded, const Color(0xFF2E8B57), unit, learnedNow, node: _top),
      SizedBox(width: unit * .6),
      _tool('teach-pick', 'Chọn bài', Icons.grid_view_rounded, const Color(0xFF8E6BE8), unit, pick, node: done ? _top : null),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context), b = beats.isEmpty ? null : beats[i], l = b?.page.lesson;
    final color = l == null ? pink : subjectColor[l.subject]!, unit = (size.width < size.height ? min(size.width / 19, size.height / 30) : min(size.width / 30, size.height / 21)).clamp(13.0, 52.0);
    return Scaffold(
      body: Focus(
        focusNode: _node, autofocus: true, onKeyEvent: _key,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque, onTap: toggle, excludeFromSemantics: true,
          // Nền tĩnh, không có hình bay: tivi thường yếu.
          child: Container(
            decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                colors: [Color.lerp(Colors.white, color, .42)!, const Color(0xFFFFEAF4), const Color(0xFFF1E6FF)])),
            child: SafeArea(child: Padding(
              padding: EdgeInsets.all(unit * .6),
              child: Column(children: [
                Row(children: [
                  Squishy(label: 'Quay lại', radius: 40, padding: EdgeInsets.all(unit * .25), onTap: () { final n = Navigator.of(context); n.canPop() ? n.pop() : n.pushReplacementNamed('/'); },
                      child: Icon(Icons.arrow_back_rounded, color: pink, size: unit * 1.3)),
                  SizedBox(width: unit * .6),
                  Expanded(child: Text(reviewing ? 'Tự ôn tập' : l?.title ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: unit, fontWeight: FontWeight.w800, color: ink))),
                  if (b != null && !ended) Text(b.page.label, style: TextStyle(fontSize: unit * .8, color: ink)),
                  if (l != null && !ended && !reviewing && size.width >= size.height) ...[SizedBox(width: unit * .8), ..._tools(l, unit)],
                ]),
                if (l != null && !ended && !reviewing && size.width < size.height) Padding(padding: EdgeInsets.only(top: unit * .5), child: Row(mainAxisAlignment: MainAxisAlignment.center, children: _tools(l, unit))),
                SizedBox(height: unit * .5),
                ClipRRect(borderRadius: BorderRadius.circular(9), child: LinearProgressIndicator(value: ended ? 1 : beats.isEmpty ? 0 : i / beats.length, minHeight: unit * .3, color: color, backgroundColor: Colors.white)),
                SizedBox(height: unit * .5),
                Expanded(child: ended || b == null ? _end(unit) : Container(
                  width: double.infinity, padding: EdgeInsets.all(unit * .6),
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: .9), borderRadius: BorderRadius.circular(unit)),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 350),
                    child: LayoutBuilder(key: ObjectKey(b.page), builder: (_, box) => SizedBox.expand(child: FittedBox(
                      fit: BoxFit.contain,
                      child: SizedBox(width: box.maxWidth > box.maxHeight * 1.1 ? ((b.page.tip?.fig ?? b.page.q?.fig) is StoryFig ? 720 : b.page.q != null ? 640 : 540) : max(300, min(box.maxWidth, 520)), child: ValueListenableBuilder(valueListenable: live, builder: (_, v, _) => _page(b, v))),
                    ))),
                  ),
                )),
                if (!ended && b != null) ...[SizedBox(height: unit * .5), _teacher(b, unit)],
              ]),
            )),
          ),
        ),
      ),
    );
  }

  /// Khung lời của cô ở dưới cùng; khi tạm dừng thì chỉ cách học tiếp.
  Widget _teacher(t.Beat b, double unit) => Container(
        height: unit * 3.6, padding: EdgeInsets.symmetric(horizontal: unit * .5),
        decoration: BoxDecoration(color: playing ? const Color(0xFFFFF3C4) : const Color(0xFF8E6BE8), borderRadius: BorderRadius.circular(unit)),
        child: Row(children: [
          if (playing) Art('princess', unit * 2.6) else Icon(Icons.play_circle_fill_rounded, color: Colors.white, size: unit * 2.6),
          SizedBox(width: unit * .5),
          Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Flexible(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: max(200, MediaQuery.sizeOf(context).width - unit * 6)),
              child: playing && b.show.isNotEmpty ? ValueListenableBuilder(valueListenable: live, builder: (_, v, _) => _karaoke(b.show, b.say, v.$1, TextStyle(fontFamily: 'Andika', fontSize: unit * .95, height: 1.3, color: ink), align: TextAlign.start)) : Text(!playing ? (blocked ? 'Bấm OK hoặc chạm màn hình để bắt đầu' : 'Tạm dừng. Bấm OK hoặc chạm để học tiếp') : b.show.isEmpty ? 'Bé nghe cô giảng nhé' : b.show,
                  style: TextStyle(fontFamily: 'Andika', fontSize: unit * .95, height: 1.3, color: playing ? ink : Colors.white)),
            ))),
            if (playing && b.think) Padding(
              padding: EdgeInsets.only(top: unit * .2),
              child: TweenAnimationBuilder<double>(
                key: ValueKey(i), tween: Tween(begin: 1, end: 0), duration: Duration(seconds: thinkTimes[Progress.instance.think] + 2),
                builder: (_, v, _) => ClipRRect(borderRadius: BorderRadius.circular(9), child: LinearProgressIndicator(value: v, minHeight: unit * .3, color: const Color(0xFFE89B00), backgroundColor: Colors.white)),
              ),
            ),
          ])),
        ]),
      );

  TextStyle _big(double s) => TextStyle(fontFamily: 'Andika', fontSize: s, height: 1.35, color: ink);

  Widget _page(t.Beat b, (int, int?, int) v) {
    final p = b.page;
    return switch (p.part) {
      t.Part.hello || t.Part.bye => Column(mainAxisSize: MainAxisSize.min, children: [
          Art(p.part == t.Part.bye ? 'trophy' : p.title == null ? p.lesson.art : 'crown', 150), const SizedBox(height: 8),
          Text(p.part == t.Part.hello ? p.title ?? p.lesson.title : 'Bé giỏi lắm!', textAlign: TextAlign.center, style: const TextStyle(fontSize: 42, height: 1.2, fontWeight: FontWeight.w800, color: pink)),
          if (!reviewing) Text('${subjectAt(p.lesson.subject, p.lesson.grade)} lớp ${p.lesson.grade}', style: const TextStyle(fontSize: 24, color: ink)),
        ]),
      t.Part.tip || t.Part.recap => Column(mainAxisSize: MainAxisSize.min, children: [
          if (p.tip!.fig case StoryFig f) _story(f, b, v.$1) else FigView(p.tip!.fig, height: 220, shown: v.$2, hot: v.$3),
          if (p.tip!.fig is! StoryFig) ...[const SizedBox(height: 14), _karaoke(p.tip!.text, b.say, v.$1, _big(32))],
        ]),
      t.Part.ask => _ask(p.q!, b, v),
    };
  }

  /// Bài đọc, chữ sáng theo giọng cô.
  Widget _story(StoryFig f, t.Beat b, int word) {
    final n = f.title.split(' ').length, whole = b.say.trim().split(RegExp(r'\s+')).length, body = f.text.trim().split(RegExp(r'\s+')).length;
    final on = word >= 0 && whole == n + body, rest = List.filled(body, 'x').join(' '), head = List.filled(n, 'x').join(' ');
    return Container(
      width: 620, padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: const Color(0xFFFFF8E1), borderRadius: BorderRadius.circular(22)),
      child: Column(children: [
        _karaoke(f.title, head, on && word < n ? word : -1, const TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: pink)),
        _karaoke(f.text, rest, on && word >= n ? word - n : -1, _big(23), align: TextAlign.start),
      ]),
    );
  }

  Widget _ask(Q q, t.Beat b, (int, int?, int) v) { final open = b.answer; return Column(mainAxisSize: MainAxisSize.min, children: [
        _karaoke(q.text, b.say, v.$1, _big(29)),
        if (q.fig != null) ...[const SizedBox(height: 10), if (q.fig case StoryFig f) _story(f, b, v.$1) else FigView(q.fig!, height: 170, hot: v.$3)],
        const SizedBox(height: 14),
        if (q.kind == Kind.number)
          _chip(open ? '${q.answer}${q.unit.isEmpty ? '' : ' ${q.unit}'}' : '?${q.unit.isEmpty ? '' : ' ${q.unit}'}', open, 40)
        else ...[
          Wrap(spacing: 12, runSpacing: 12, alignment: WrapAlignment.center, children: [
            for (final o in q.options) Opacity(opacity: open && (q.kind == Kind.order || o != q.answer) ? .35 : 1, child: _chip(o, open && o == q.answer, 27)),
          ]),
          if (q.kind == Kind.order && open) ...[const SizedBox(height: 12), _chip(q.answer, true, 27)],
        ],
      ]); }

  Widget _chip(String s, bool right, double size) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 6),
        decoration: BoxDecoration(color: right ? const Color(0xFF8EE6A8) : Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: right ? green : const Color(0xFFD9C7E6), width: 3)),
        child: Text(s, textAlign: TextAlign.center, style: _big(size)),
      );

  Widget _end(double unit) {
    final fresh = !reviewing && widget.lessons.any((l) => !Progress.instance.isLearned(l.id));
    return Center(child: FittedBox(fit: BoxFit.scaleDown, child: Column(mainAxisSize: MainAxisSize.min, children: [
      Art('trophy', unit * 7),
      Text(reviewing ? (beats.isEmpty ? 'Bé học xong một bài rồi mình ôn nhé!' : 'Bé đã ôn tập xong!') : beats.isEmpty ? 'Bé đã học hết các bài rồi!' : 'Bé đã học xong buổi hôm nay!', style: TextStyle(fontSize: unit * 1.6, fontWeight: FontWeight.w800, color: pink)),
      if (beats.isNotEmpty && fresh) Text('Bé thuộc bài thì bấm “Đã học” để có bài mới. Chưa thuộc thì mai mình học lại nhé.', style: TextStyle(fontSize: unit * .8, color: ink)),
      SizedBox(height: unit),
      Row(mainAxisSize: MainAxisSize.min, children: [
        BigButton('Về trang chính', autofocus: true, onTap: home),
        if (beats.isNotEmpty) ...[const SizedBox(width: 18), BigButton(reviewing ? 'Ôn câu khác' : 'Nghe lại', color: const Color(0xFF8E6BE8), onTap: again)],
        if (!reviewing) ...[const SizedBox(width: 18), BigButton('Chọn bài khác', color: const Color(0xFF8E6BE8), onTap: pick)],
        if (beats.isNotEmpty && fresh) ...[const SizedBox(width: 18), BigButton('Đã học', art: 'star', color: const Color(0xFF3BAA6B), onTap: learned)],
      ]),
    ])));
  }
}
