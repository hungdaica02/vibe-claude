import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../daily.dart';
import '../data.dart';
import '../remote.dart';
import '../speech.dart' as speech;
import '../state.dart';
import '../teach.dart';
import '../ui.dart';

/// Có [review] thì là "Tự ôn tập" với số câu đó.
/// "Tự dạy": bấm một lần, app tự giảng Bài Học Hôm Nay từ đầu đến hết.
class TeachScreen extends StatefulWidget {
  final Grade g;
  final int? past;
  final int? review;
  /// Buổi học liền mạch dài chừng này phút: ôn bài cũ, học bài mới, đố lại.
  final int? minutes;
  const TeachScreen(this.g, {super.key, this.past, this.review, this.minutes});
  @override
  State<TeachScreen> createState() => TeachScreenState();
}

class TeachScreenState extends State<TeachScreen> {
  late final day = Daily.open(widget.g);
  late final Lesson lesson = widget.past == null ? day.current : day.lesson(widget.past!);
  bool get reviewing => widget.review != null;
  bool get empty => reviewing && day.learned.isEmpty;
  late Review? quiz = _newQuiz();
  late List<TeachStep> steps = quiz?.steps ?? (empty ? const [] : TeachWriter(widget.g).script(lesson));
  Set<int> get _due => Srs.due(widget.g.no, day.learned);
  Review? _newQuiz() => empty ? null
      : widget.minutes != null ? TeachWriter(widget.g).session(lesson, day.learned, widget.minutes!, {..._seen}, _due, Random())
      : reviewing ? TeachWriter(widget.g).review(day.learned, widget.review!, {..._seen}, Random(), due: _due) : null;
  final _clock = Stopwatch();
  void _log() {
    _clock.stop();
    final m = _clock.elapsed.inSeconds / 60;
    if (m >= .5) DayLog.add(widget.g.no, 'm', m.round().clamp(1, 600));
    _clock.reset();
  }
  void _finish() {
    DayLog.add(widget.g.no, reviewing ? 'review' : 'teach');
    if (quiz == null) return;
    _remember();
    Srs.done(widget.g.no, quiz!.lessons.intersection(_due));
  }
  String get _seenKey => 'teachSeen/${widget.g.no}';
  List<String> get _seen => List<String>.from(Progress.instance.read(_seenKey) as List? ?? []);
  void _remember() {
    final ids = quiz!.ids.toSet(), l = [..._seen.where((x) => !ids.contains(x)), ...ids];
    Progress.instance.write(_seenKey, l.sublist(max(0, l.length - 1000)));
  }
  /// Đề ôn khác, chạy luôn.
  void another() {
    _run++; _cancel(); Sound.stop();
    quiz = _newQuiz(); steps = quiz!.steps; step = line = 0; ended = false;
    _load();
  }
  final _fetched = <String>{};
  int step = 0, line = 0, _run = 0;
  bool loading = true, silent = false, paused = false, ended = false;
  late bool waiting = !Remote.touched; // trình duyệt chỉ cho phát tiếng sau lần bấm đầu tiên
  late bool fast = Progress.instance.read('teachFast') == true;
  Timer? _timer;
  Completer<void>? _sleep;

  Say get say => steps[step].says[line];

  @override
  void initState() { super.initState(); speech.awake(true); }
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (loading && _run == 0 && !empty) { _run = 1; _load(); }
  }
  @override
  void dispose() { _log(); _run++; _cancel(); Sound.stop(); speech.awake(false); super.dispose(); }

  Future<void> _load() async {
    setState(() { loading = true; silent = false; });
    _ahead(0, 0);
    await Future<void>.value();
    if (!mounted) return;
    setState(() => loading = false);
    if (!waiting) _play();
  }

  /// Tải sẵn vài lời sắp đọc.
  void _ahead(int s, int l) {
    if (!Sound.enabled) return;
    var n = 0;
    for (; s < steps.length && n < 4; s++, l = 0) {
      for (; l < steps[s].says.length && n < 4; l++) {
        final x = steps[s].says[l];
        if (x.text.isNotEmpty) { n++; if (_fetched.add(x.id)) speech.fetchAhead(Voices.url(x.id)); }
      }
    }
  }

  void _cancel() {
    _timer?.cancel();
    final s = _sleep; _sleep = null;
    if (s != null && !s.isCompleted) s.complete();
  }
  Future<void> _rest(int ms) {
    _cancel();
    final c = _sleep = Completer<void>();
    _timer = Timer(Duration(milliseconds: ms), () { if (!c.isCompleted) c.complete(); });
    return c.future;
  }

  int pauseOf(Say s) => fast ? s.wait * 7 ~/ 10 : s.wait;

  Future<void> _play() async {
    final my = ++_run;
    _clock.start();
    _cancel();
    paused = waiting = ended = false;
    while (true) {
      if (!mounted) return;
      setState(() {});
      final s = say;
      if (s.text.isNotEmpty) await _speak(s);
      if (my != _run) return;
      await _rest(pauseOf(s));
      if (my != _run || !mounted) return;
      if (line + 1 < steps[step].says.length) { line++; }
      else if (step + 1 < steps.length) { step++; line = 0; }
      else { _finish(); _log(); return setState(() => ended = true); }
    }
  }

  /// Đọc một lời. Không phát được bản thu thì nhờ giọng của máy, máy im thì vẫn chờ đủ lâu để đọc chữ trên màn hình.
  Future<void> _speak(Say s) async {
    final rate = s.rate * (fast ? 1.15 : 1), my = _run;
    if (Sound.enabled) {
      _ahead(step, line);
      final ok = await Sound.clip(Voices.url(s.id), rate);
      if (my != _run || !mounted) return;
      if (ok) { silent = false; return; }
      if (speech.blocked) { // trình duyệt đòi bấm một lần rồi mới cho phát tiếng
        _run++; _clock.stop();
        setState(() => waiting = true);
        return;
      }
      setState(() => silent = true);
      speech.say(s.text, .85 * rate, () {}, s.lang);
    }
    await _rest(500 + s.text.length * (Sound.enabled ? 90 : 60));
    if (my == _run && Sound.enabled) speech.hush();
  }

  void toggle() {
    if (empty) return;
    if (ended) return again();
    if (loading) return;
    if (waiting || paused) { _play(); return; }
    _run++; _cancel(); Sound.stop();
    _clock.stop();
    setState(() => paused = true);
  }
  void go(int d) {
    if (loading || empty) return;
    _run++; _cancel(); Sound.stop();
    setState(() {
      // Bấm lùi khi màn đang chạy dở thì dạy lại màn đó trước.
      if (d < 0 && (ended || line > 1)) { line = 0; } else { step = (step + d).clamp(0, steps.length - 1); line = 0; }
      ended = false;
    });
    _play();
  }
  /// Nhảy thẳng tới màn [to], từ thanh kéo.
  void seek(int to) {
    if (loading || empty) return;
    _run++; _cancel(); Sound.stop();
    setState(() { step = to.clamp(0, steps.length - 1); line = 0; ended = false; });
    _play();
  }
  void again() { step = line = 0; _play(); }
  void speed() {
    setState(() => fast = !fast);
    Progress.instance.write('teachFast', fast);
  }
  void learned() {
    Sound.stop(); Sound.sfx('win');
    Progress.instance.complete('day/${widget.g.no}/${lesson.no}');
    day.markLearned();
    if (widget.minutes != null) { final n = Navigator.of(context); n.canPop() ? n.pop() : n.pushReplacementNamed('/g/${widget.g.no}'); return; }
    Navigator.pushReplacementNamed(context, '/g/${widget.g.no}/teach');
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.mediaPlayPause): toggle,
          const SingleActivator(LogicalKeyboardKey.mediaPlay): () { if (paused || waiting) toggle(); },
          const SingleActivator(LogicalKeyboardKey.mediaPause): () { if (!paused) toggle(); },
          const SingleActivator(LogicalKeyboardKey.mediaTrackNext): () => go(1),
          const SingleActivator(LogicalKeyboardKey.mediaTrackPrevious): () => go(-1),
        },
        child: Scene(
          title: widget.minutes != null ? 'Học hôm nay' : reviewing ? 'Tự ôn tập' : 'Tự dạy: Bài số ${lesson.no}', tint: reviewing ? const Color(0xFFA8E6CF) : const Color(0xFFFFC98A),
          child: empty ? _nothing() : loading ? _message('headphone', 'Đang chuẩn bị giọng giảng...', const [CircularProgressIndicator(color: pink)])
              : waiting ? _message('sun_with_face', reviewing ? 'Bài ôn đã sẵn sàng' : 'Bài số ${lesson.no} đã sẵn sàng', [BigButton('Bấm OK để bắt đầu', key: const ValueKey('start'), art: 'star', autofocus: true, onTap: _play)])
              : ended ? _end() : _lesson(),
        ),
      );

  Widget _message(String art, String text, List<Widget> more) => Center(child: SingleChildScrollView(child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Art(art, 120), const SizedBox(height: 12),
          Text(text, textAlign: TextAlign.center, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: pink)),
          const SizedBox(height: 20), ...more,
        ]))));

  Widget _nothing() => _message('books', 'Chưa có bài nào để ôn', [
        const Text('Học xong một bài rồi bấm "Đã học", bài đó sẽ có trong phần ôn.', textAlign: TextAlign.center, style: TextStyle(fontSize: 20, color: ink)),
        const SizedBox(height: 18),
        BigButton('Học bài với Tự dạy', key: const ValueKey('toTeach'), art: 'microphone', autofocus: true,
            onTap: () => Navigator.pushReplacementNamed(context, '/g/${widget.g.no}/teach')),
      ]);

  Widget _end() => reviewing ? _message('glowing_star', 'Ôn xong ${quiz!.ids.length} câu rồi!', [
        Wrap(spacing: 16, runSpacing: 16, alignment: WrapAlignment.center, children: [
          BigButton('Ôn tiếp câu khác', key: const ValueKey('more'), art: 'star', autofocus: true, onTap: another),
          BigButton('Nghe lại các câu này', key: const ValueKey('again'), art: 'magic_wand', color: const Color(0xFFB388FF), onTap: again),
        ]),
      ]) : _message('glowing_star', 'Học xong bài số ${lesson.no} rồi!', [
        Wrap(spacing: 16, runSpacing: 16, alignment: WrapAlignment.center, children: [
          BigButton('Dạy lại bài này', key: const ValueKey('again'), art: 'magic_wand', color: const Color(0xFFB388FF), autofocus: true, onTap: again),
          if (widget.past == null) BigButton(widget.minutes != null ? 'Đã học xong bài này' : 'Đã học, sang bài mới', key: const ValueKey('learned'), art: 'star', onTap: learned),
        ]),
        if (widget.past == null) const Padding(padding: EdgeInsets.only(top: 14),
            child: Text('Chưa thuộc thì để mai học lại, bài vẫn còn ở đây.', textAlign: TextAlign.center, style: TextStyle(fontSize: 18, color: ink))),
      ]);

  Widget _lesson() => LayoutBuilder(builder: (context, b) {
        final wide = b.maxWidth > b.maxHeight * 1.1, tiny = b.maxHeight < 360;
        final s = steps[step];
        return Column(children: [
          if (silent) Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Flexible(child: Text('Chưa tải được giọng giảng.', style: TextStyle(fontSize: 16, color: ink))),
              TextButton(onPressed: () { _run++; _cancel(); Sound.stop(); _load(); }, child: const Text('Tải lại')),
            ]),
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: wide ? 24 : 10, vertical: 4),
              child: SizedBox.expand(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 350),
                  layoutBuilder: (now, old) => Stack(fit: StackFit.expand, children: [...old, ?now]),
                  child: FittedBox(
                    key: ValueKey(step),
                    child: Container(
                      width: wide ? 1040 : 460,
                      constraints: BoxConstraints(minHeight: wide ? 440 : 400),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: .93), borderRadius: BorderRadius.circular(36)),
                      child: _Stage(s, say, wide, pauseOf(say), paused),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(16, tiny ? 2 : 8, 16, tiny ? 6 : 14),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SeekBar(steps: steps, at: step, value: (step + line / s.says.length) / steps.length, tiny: tiny, onSeek: seek, onOk: toggle),
              SizedBox(height: tiny ? 2 : 6),
              FittedBox(child: Row(mainAxisSize: MainAxisSize.min, children: [
                _button('Lùi lại', Icons.skip_previous_rounded, () => go(-1)),
                const SizedBox(width: 14),
                Squishy(
                  key: const ValueKey('pause'), label: paused ? 'Dạy tiếp' : 'Tạm dừng', color: pink, radius: 26, autofocus: true,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6), onTap: toggle,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(paused ? Icons.play_arrow_rounded : Icons.pause_rounded, color: Colors.white, size: 38), const SizedBox(width: 6),
                    Text(paused ? 'Dạy tiếp' : 'Tạm dừng', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Colors.white)),
                  ]),
                ),
                const SizedBox(width: 14),
                _button('Qua phần sau', Icons.skip_next_rounded, () => go(1)),
                const SizedBox(width: 14),
                Squishy(
                  key: const ValueKey('speed'), label: 'Tốc độ', radius: 26, padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10), onTap: speed,
                  child: Text(fast ? 'Nhanh' : 'Chậm', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: ink)),
                ),
              ])),
            ]),
          ),
        ]);
      });

  Widget _button(String label, IconData icon, VoidCallback f) => Squishy(
      label: label, radius: 26, padding: const EdgeInsets.all(6), onTap: f, child: Icon(icon, color: pink, size: 38));
}

const _en = TextStyle(fontFamily: 'Andika', height: 1.3, color: ink);
const _vi = TextStyle(fontSize: 30, height: 1.25, fontWeight: FontWeight.w600, color: Color(0xFF8A5FA0));

/// Phần nội dung to ở giữa màn hình, đổi theo lời đang đọc.
class _Stage extends StatelessWidget {
  final TeachStep s;
  final Say say;
  final bool wide, paused;
  final int rest;
  const _Stage(this.s, this.say, this.wide, this.rest, this.paused);

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        if (s.show != Show.title && s.show != Show.quiz) Text(s.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: pink)),
        switch (s.show) { Show.title => _title(), Show.word => _word(), Show.recap => _recap(), Show.sentence => _sentence(), Show.reading => _reading(), Show.quiz => _quiz() },
        if (s.show != Show.title) SizedBox(height: 66, child: Center(child: _turn())),
      ]);

  /// Nhắc đến lượt học sinh, hoặc lời cô đang nói.
  Widget _turn() => switch (say.cue) {
        Cue.turn => const Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.mic_rounded, color: Color(0xFFF0307F), size: 42), SizedBox(width: 8),
            Text('Đọc theo nào!', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: Color(0xFFF0307F)))]),
        Cue.think => say.text.isNotEmpty || paused ? const Text('Nghĩ xem nào...', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: pink))
            : TweenAnimationBuilder<double>(
                tween: Tween(begin: 1, end: 0), duration: Duration(milliseconds: rest),
                builder: (_, v, _) => Row(mainAxisSize: MainAxisSize.min, children: [
                  SizedBox(width: 44, height: 44, child: CircularProgressIndicator(value: v, strokeWidth: 7, color: pink, backgroundColor: softPink)),
                  const SizedBox(width: 12),
                  Text('${max(1, (v * rest / 1000).ceil())}', style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: pink)),
                ])),
        _ => say.lang == 'vi'
            ? SizedBox(width: wide ? 980 : 410, child: Text(say.text, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 21, height: 1.25, color: ink)))
            : const Icon(Icons.volume_up_rounded, color: pink, size: 40),
      };

  Widget _title() => Column(mainAxisSize: MainAxisSize.min, children: [
        Art(s.art, 170), const SizedBox(height: 10),
        Text(s.title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 56, height: 1.2, fontWeight: FontWeight.w800, color: pink)),
        Text(s.sub, textAlign: TextAlign.center, style: _vi),
        const SizedBox(height: 16),
        Text(say.text, textAlign: TextAlign.center, style: const TextStyle(fontSize: 24, color: ink)),
      ]);

  Widget _word() {
    final w = s.word!, size = wide ? 330.0 : 230.0;
    final width = !wide ? 410.0 : w.drawing == null ? 940.0 : 600.0;
    final spelling = say.mark >= 0 && say.mark < 100;
    final text = Column(mainAxisSize: MainAxisSize.min, children: [
      SizedBox(width: width, child: FittedBox(fit: BoxFit.scaleDown, child: Text.rich(TextSpan(style: _en.copyWith(fontSize: wide ? 104 : 76), children: [
        if (!spelling) TextSpan(text: w.en)
        else for (var i = 0; i < w.say.length; i++)
          TextSpan(text: w.say[i], style: TextStyle(color: i == say.mark ? const Color(0xFFF0307F) : i < say.mark ? ink : const Color(0x555B3A6B))),
      ])))),
      if (w.ipa.isNotEmpty) Text('/${w.ipa.replaceAll('/', '')}/', textAlign: TextAlign.center, style: _en.copyWith(fontSize: 26, color: const Color(0xFFAB8BBB))),
      SizedBox(width: width, child: Text(w.vi, textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis, style: _vi.copyWith(fontSize: w.vi.length > 40 ? 28 : 38))),
      if (s.lines.isNotEmpty) AnimatedOpacity(
        opacity: say.mark == 100 ? 1 : 0, duration: const Duration(milliseconds: 300),
        child: Container(
          width: width, margin: const EdgeInsets.only(top: 10), padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: const Color(0xFFFFF3C4), borderRadius: BorderRadius.circular(22)),
          child: Column(children: [
            Text(s.lines[0], textAlign: TextAlign.center, style: _en.copyWith(fontSize: 28)),
            Text(s.lines[1], textAlign: TextAlign.center, style: _vi.copyWith(fontSize: 21)),
          ]),
        ),
      ),
    ]);
    if (w.drawing == null) return text;
    final pic = SizedBox(width: size, height: size, child: WordPicture(w, hint: true));
    return wide ? Row(mainAxisAlignment: MainAxisAlignment.center, children: [pic, const SizedBox(width: 30), text]) : Column(children: [pic, const SizedBox(height: 8), text]);
  }

  Widget _recap() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Wrap(spacing: 12, runSpacing: 12, alignment: WrapAlignment.center, children: [
          for (final (i, w) in s.words.indexed)
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: wide ? 236 : 200, height: 104, padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(color: i == say.mark ? const Color(0xFFFFE08A) : softPink, borderRadius: BorderRadius.circular(22)),
              child: Row(children: [
                if (w.drawing != null) ...[SizedBox(width: 74, height: 74, child: WordPicture(w, hint: true)), const SizedBox(width: 8)],
                Expanded(child: FittedBox(fit: BoxFit.scaleDown, child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 230),
                  child: Column(children: [
                    Text(w.en, textAlign: TextAlign.center, style: _en.copyWith(fontSize: 30)),
                    Text(w.vi, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: _vi.copyWith(fontSize: 18)),
                  ]),
                ))),
              ]),
            ),
        ]),
      );

  Widget _sentence() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 26),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (s.word?.drawing != null) SizedBox(width: wide ? 170 : 150, height: wide ? 170 : 150, child: WordPicture(s.word!, hint: true)) else const Art('speech_balloon', 90),
          const SizedBox(height: 14),
          // Bài ôn: câu tiếng Anh giấu tới khi hiện đáp án, vẫn giữ chỗ để màn không nhảy.
          Opacity(opacity: s.answer == 0 && (say.cue == Cue.talk || say.cue == Cue.think) ? 0 : 1, child: Text.rich(_marked(s.lines[0]), textAlign: TextAlign.center, style: _en.copyWith(fontSize: wide ? 54 : 38))),
          const SizedBox(height: 12),
          Text(s.lines[1], textAlign: TextAlign.center, style: _vi),
        ]),
      );

  /// Tô màu từ mới trong mẫu câu.
  TextSpan _marked(String t) {
    final m = s.word == null ? null : RegExp('\\b${RegExp.escape(s.word!.say)}', caseSensitive: false).firstMatch(t);
    return m == null ? TextSpan(text: t) : TextSpan(children: [
      TextSpan(text: t.substring(0, m.start)),
      TextSpan(text: m[0], style: const TextStyle(color: Color(0xFFF0307F), fontWeight: FontWeight.w700)),
      TextSpan(text: t.substring(m.end)),
    ]);
  }

  Widget _reading() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Text.rich(TextSpan(children: [
          for (final (i, x) in s.lines.indexed)
            TextSpan(text: s.sub == 'list' ? '${i + 1}. $x${i + 1 < s.lines.length ? '\n' : ''}' : '$x ', style: TextStyle(
                color: say.mark < 0 || i == say.mark ? ink : const Color(0x775B3A6B),
                backgroundColor: i == say.mark ? const Color(0xFFFFE08A) : null)),
        ]), style: _en.copyWith(fontSize: wide ? 36 : 25, height: 1.45)),
      );

  Widget _quiz() {
    final open = say.cue == Cue.reveal;
    final long = s.lines.any((o) => o.length > 26);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (s.word?.drawing != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: SizedBox(width: 190, height: 190, child: WordPicture(s.word!, hint: true))),
      Text(open && s.sub.isNotEmpty ? s.sub : s.title, textAlign: TextAlign.center, style: _en.copyWith(fontSize: wide ? 44 : 31)),
      const SizedBox(height: 20),
      Wrap(spacing: 16, runSpacing: 14, alignment: WrapAlignment.center, children: [
        for (final (i, o) in s.lines.indexed)
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            width: long || !wide ? (wide ? 760 : 400) : 300, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: open && i == s.answer ? const Color(0xFFB9F0CF) : !open && i == say.mark ? const Color(0xFFFFE08A) : softPink,
              borderRadius: BorderRadius.circular(24)),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              if (open && i == s.answer) const Padding(padding: EdgeInsets.only(right: 8), child: Icon(Icons.check_circle_rounded, color: Color(0xFF1B8A4B), size: 34)),
              Flexible(child: Text(o, textAlign: TextAlign.center, style: _en.copyWith(fontSize: 31, color: open && i != s.answer ? const Color(0x775B3A6B) : ink))),
            ]),
          ),
      ]),
      const SizedBox(height: 10),
    ]);
  }
}

/// Chọn độ dài buổi học liền mạch; lần sau con trỏ đứng sẵn ở lựa chọn cũ.
class SessionScreen extends StatelessWidget {
  final Grade g;
  const SessionScreen(this.g, {super.key});
  @override
  Widget build(BuildContext context) {
    final last = max(20, Progress.instance.read('sessionMinutes') as int? ?? 20); // trước có lựa chọn 10 phút
    return Scene(
      title: 'Học hôm nay', tint: const Color(0xFFFFC98A),
      child: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(20), child: Column(children: [
        const Art('glowing_star', 120),
        const Text('Hôm nay học bao lâu?', textAlign: TextAlign.center, style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: pink)),
        const Text('Bấm một lần, app tự ôn bài cũ, dạy bài mới rồi đố lại.', textAlign: TextAlign.center, style: TextStyle(fontSize: 20, color: ink)),
        const SizedBox(height: 22),
        Wrap(spacing: 18, runSpacing: 18, alignment: WrapAlignment.center, children: [
          for (final (m, c) in const [(20, Color(0xFF4DBFA5)), (30, Color(0xFFFF8A3D)), (40, Color(0xFF8E5BE8))])
            Squishy(
              key: ValueKey('min-$m'), label: '$m phút', color: c, radius: 34, autofocus: m == last, padding: const EdgeInsets.symmetric(horizontal: 34, vertical: 18),
              onTap: () { Progress.instance.write('sessionMinutes', m); Navigator.pushReplacementNamed(context, '/g/${g.no}/teach/day/$m'); },
              child: Text('$m phút', style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: Colors.white)),
            ),
        ]),
        const SizedBox(height: 16),
        const Text('Bài mới dài khoảng 9 đến 15 phút, thời gian còn lại để ôn và đố. Thời gian chỉ là ước chừng.', textAlign: TextAlign.center, style: TextStyle(fontSize: 16, color: ink)),
      ]))),
    );
  }
}

/// Thanh thời gian của bài: chạm hoặc kéo tới đoạn muốn học. Trên remote: đi lên thanh này, bấm trái phải.
class SeekBar extends StatefulWidget {
  final List<TeachStep> steps;
  final int at;
  final double value;
  final bool tiny;
  final ValueChanged<int> onSeek;
  final VoidCallback onOk;
  const SeekBar({super.key, required this.steps, required this.at, required this.value, required this.tiny, required this.onSeek, required this.onOk});
  @override
  State<SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<SeekBar> {
  int? to; // đoạn đang chọn, chưa nhảy tới
  bool lit = false;
  Timer? wait;
  int get count => widget.steps.length;
  @override
  void dispose() { wait?.cancel(); super.dispose(); }

  void _pick(double x, double w) => setState(() => to = (x / w * count).floor().clamp(0, count - 1));
  void _go() {
    wait?.cancel();
    final t = to;
    if (t == null) return;
    setState(() => to = null);
    widget.onSeek(t);
  }
  KeyEventResult _key(FocusNode _, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    final k = e.logicalKey, d = k == LogicalKeyboardKey.arrowRight ? 1 : k == LogicalKeyboardKey.arrowLeft ? -1 : 0;
    if (d != 0) { // bấm liền nhiều lần rồi mới nhảy, để khỏi đọc ngắt quãng
      setState(() => to = ((to ?? widget.at) + d).clamp(0, count - 1));
      wait?.cancel(); wait = Timer(const Duration(milliseconds: 900), _go);
      return KeyEventResult.handled;
    }
    if (e is KeyDownEvent && const [LogicalKeyboardKey.enter, LogicalKeyboardKey.select, LogicalKeyboardKey.gameButtonA, LogicalKeyboardKey.space].contains(k)) {
      to == null ? widget.onOk() : _go();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  String _name(int i) {
    final s = widget.steps[i];
    final what = switch (s.show) { Show.title => s.sub, Show.word => s.word!.en, Show.sentence => s.answer == 0 ? s.title : s.lines[0], Show.quiz => 'Câu đố', _ => s.title };
    return '${s.part}: $what';
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, b) {
        final w = b.maxWidth, high = widget.tiny ? 26.0 : 40.0, bar = widget.tiny ? 8.0 : 12.0;
        final v = to == null ? widget.value.clamp(0.0, 1.0) : (to! + .5) / count, knob = widget.tiny ? 18.0 : 26.0;
        const tip = 300.0;
        final wide = min(tip, w);
        return Semantics(
          slider: true, label: 'Thanh bài học', value: _name(to ?? widget.at),
          child: Focus(
            onKeyEvent: _key,
            onFocusChange: (f) { setState(() => lit = f); if (!f) _go(); },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => _pick(d.localPosition.dx, w),
              onTapUp: (_) => _go(),
              onTapCancel: () { if (mounted) setState(() => to = null); },
              onHorizontalDragStart: (d) => _pick(d.localPosition.dx, w),
              onHorizontalDragUpdate: (d) => _pick(d.localPosition.dx, w),
              onHorizontalDragEnd: (_) => _go(),
              onHorizontalDragCancel: () { if (mounted) setState(() => to = null); },
              child: SizedBox(
                width: w, height: high,
                child: Stack(clipBehavior: Clip.none, children: [
                  Positioned(left: 0, right: 0, top: (high - bar) / 2, height: bar, child: ClipRRect(borderRadius: BorderRadius.circular(bar / 2), child: LinearProgressIndicator(value: v, color: pink, backgroundColor: Colors.white))),
                  // Vạch ở đầu mỗi phần: từ mới, mẫu câu, bài đọc, luyện tập.
                  for (final (i, s) in widget.steps.indexed)
                    if (i > 0 && s.show == Show.title) Positioned(left: w * i / count - 2, top: (high - bar) / 2 - 3, child: Container(width: 4, height: bar + 6, decoration: BoxDecoration(color: const Color(0xFF8E5BE8), borderRadius: BorderRadius.circular(2)))),
                  Positioned(left: (w * v - knob / 2).clamp(0, w - knob), top: (high - knob) / 2, child: Container(
                    width: knob, height: knob,
                    decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: lit ? const Color(0xFF2962FF) : pink, width: lit ? 7 : 5),
                        boxShadow: const [BoxShadow(color: Color(0x44000000), blurRadius: 4, offset: Offset(0, 2))]))),
                  if (to != null || lit) Positioned(
                    left: (w * v - wide / 2).clamp(0.0, w - wide), bottom: high, width: wide,
                    child: IgnorePointer(child: Center(child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(16)),
                      child: Text(_name(to ?? widget.at), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Andika', fontSize: 18, color: Colors.white)))))),
                ]),
              ),
            ),
          ),
        );
      });
}
