import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import '../data.dart';
import '../state.dart';
import '../ui.dart';

/// Một câu hỏi: chọn chữ cái hoặc chọn hình.
class Question {
  final String? text, image; // câu đọc; hình gợi ý cho câu điền chữ
  final List<String> letters, pics;
  final int answer;
  const Question({this.text, this.image, this.letters = const [], this.pics = const [], required this.answer});
}

class Exam {
  final int no;
  final List<Question> listen, read;
  const Exam(this.no, this.listen, this.read);
  bool get isFinal => no > 16;
  String get title => isFinal ? 'Kiểm tra học kì ${no - 16}' : 'Kiểm tra bài $no';
  String get audio => 'book/audio/test$no.mp3';
  String get doneKey => isFinal ? 'final/${no - 16}' : '$no/test';
  int get total => listen.length + read.length;
}

List<Exam> tests = const [];

Future<void> loadTests(AssetBundle bundle) async => tests = parseTests(await bundle.loadString('assets/book/tests.json'));

List<Exam> parseTests(String json) {
  Question pic(dynamic q) => Question(text: q['text'] as String?, pics: List<String>.from(q['pics'] as List), answer: q['k'] as int);
  Question letter(dynamic q) {
    final o = List<String>.from(q['o'] as List);
    return Question(letters: o, answer: o.indexOf(q['k'] as String));
  }
  Question write(dynamic q) {
    final w = q['word'] as String;
    final o = [w[0], ...['b', 'm', 't', 'c'].where((c) => c != w[0]).take(2)]..sort();
    return Question(text: '_${w.substring(1)}', image: q['pic'] as String?, letters: o, answer: o.indexOf(w[0]));
  }
  return [
    for (final t in jsonDecode(json) as List)
      Exam(t['no'] as int, [...(t['letters'] as List).map(letter), ...(t['listen'] as List).map(pic)],
          [...(t['read'] as List).map(pic), ...(t['write'] as List).map(write)]),
  ];
}

class TestListScreen extends StatelessWidget {
  const TestListScreen({super.key});
  @override
  Widget build(BuildContext context) => Scene(
        title: 'Bài kiểm tra', tint: const Color(0xFFFFC98A),
        child: ListenableBuilder(
          listenable: Progress.instance,
          builder: (context, _) => Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 940),
              child: GridView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 30),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 230, mainAxisExtent: 150, crossAxisSpacing: 14, mainAxisSpacing: 16),
                children: [for (final t in tests) _card(context, t)],
              ),
            ),
          ),
        ),
      );

  Widget _card(BuildContext context, Exam t) {
    final s = Progress.instance.score(t.no);
    return Squishy(
      label: t.title, color: t.isFinal ? const Color(0xFFFFF3C4) : Colors.white,
      onTap: () => Navigator.pushNamed(context, '/test/${t.no}'),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Art(t.isFinal ? 'crown' : units[t.no - 1].art, 56),
        FittedBox(child: Text(t.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: ink))),
        Text(s == null ? 'Chưa làm' : 'Đúng $s/${t.total}',
            style: TextStyle(fontSize: 16, color: s == null ? const Color(0xFF8A6F98) : const Color(0xFF1F8A4D), fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

class TestScreen extends StatefulWidget {
  final Exam exam;
  const TestScreen(this.exam, {super.key});
  @override
  State<TestScreen> createState() => TestScreenState();
}

class TestScreenState extends State<TestScreen> {
  int part = 0; // 0 nghe, 1 đọc, 2 kết quả
  final picked = <Question, int>{};
  final scroll = ScrollController();
  Exam get t => widget.exam;
  List<Question> get shown => part == 0 ? t.listen : part == 1 ? t.read : [...t.listen, ...t.read];
  int get score => [...t.listen, ...t.read].where((q) => picked[q] == q.answer).length;

  @override
  void dispose() { scroll.dispose(); super.dispose(); }

  void next() {
    if (part == 2) { celebrate(context, t.doneKey); return; }
    Sound.stop();
    setState(() => part++);
    if (scroll.hasClients) scroll.jumpTo(0);
    if (part == 2) { Progress.instance.setScore(t.no, score); Sound.sfx('win'); }
  }

  @override
  Widget build(BuildContext context) {
    final left = shown.where((q) => !picked.containsKey(q)).length;
    return Scene(
      title: t.title, tint: const Color(0xFFFFC98A),
      child: Column(children: [
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(controller: scroll, padding: const EdgeInsets.fromLTRB(14, 0, 14, 20), children: [
                if (part == 0) _player() else if (part == 1)
                  _note('pencil', 'Đọc rồi chọn đáp án đúng nhé!')
                else
                  _result(),
                for (final (i, q) in shown.indexed) _question(i, q),
              ]),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 20),
          child: BigButton(
            left > 0 ? 'Còn $left câu' : part == 0 ? 'Sang phần đọc' : part == 1 ? 'Nộp bài' : 'Nhận sao',
            art: left > 0 ? null : 'star', onTap: left > 0 ? null : next),
        ),
      ]),
    );
  }

  Widget _note(String art, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Art(art, 46), const SizedBox(width: 10),
          Flexible(child: Text(text, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: ink))),
        ]),
      );

  Widget _player() => ListenableBuilder(
        listenable: Listenable.merge([Sound.playing, Sound.paused]),
        builder: (_, _) {
          final on = Sound.playing.value == t.audio;
          return Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Squishy(
                label: 'Nghe bài', color: pink, radius: 60, padding: const EdgeInsets.all(12), onTap: () => Sound.toggle(t.audio),
                child: Icon(on && !Sound.paused.value ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 50, color: Colors.white)),
              const SizedBox(width: 12),
              Squishy(label: 'Nghe lại từ đầu', radius: 40, padding: const EdgeInsets.all(9), onTap: () => Sound.play(t.audio),
                  child: const Icon(Icons.replay_rounded, size: 32, color: pink)),
              const SizedBox(width: 14),
              const Flexible(child: Text('Nghe rồi chọn đáp án đúng nhé!', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: ink))),
            ]),
          );
        },
      );

  Widget _result() {
    final good = score / t.total;
    return Column(children: [
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (var i = 0; i < 3; i++) Opacity(opacity: i == 0 || good >= (i == 1 ? .6 : .9) ? 1 : .22, child: const Art('glowing_star', 74)),
      ]),
      Text('Bé đúng $score/${t.total} câu', style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: pink)),
      Text(score == t.total ? 'Tuyệt vời, đúng hết luôn!' : 'Xem lại đáp án màu xanh nhé!', style: const TextStyle(fontSize: 19, color: ink)),
      const SizedBox(height: 14),
    ]);
  }

  Widget _question(int i, Question q) => Container(
        margin: const EdgeInsets.only(bottom: 16), padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: .7), borderRadius: BorderRadius.circular(30)),
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            CircleAvatar(radius: 17, backgroundColor: pink, child: Text('${i + 1}', style: const TextStyle(color: Colors.white, fontSize: 18, height: 1, fontWeight: FontWeight.w800))),
            if (q.text != null) ...[
              const SizedBox(width: 10),
              Flexible(child: Text(q.text!, style: const TextStyle(fontFamily: 'Andika', fontSize: 27, height: 1.3, color: ink))),
            ],
          ]),
          if (q.letters.isNotEmpty && q.text != null)
            Padding(padding: const EdgeInsets.only(top: 6), child: q.image == null
                ? const Text('9', style: TextStyle(fontSize: 64, height: 1.1, fontWeight: FontWeight.w800, color: Color(0xFFB388FF)))
                : SizedBox(height: 110, child: ClipRRect(borderRadius: BorderRadius.circular(18), child: Image.asset('assets/book/words/${q.image}.jpg')))),
          const SizedBox(height: 10),
          LayoutBuilder(builder: (_, b) {
            final n = max(q.letters.length, q.pics.length);
            final cols = n == 4 && b.maxWidth < 520 ? 2 : n;
            final w = min((b.maxWidth - 12 * (cols - 1)) / cols - .01, q.pics.isEmpty ? 100.0 : 230.0);
            return Wrap(spacing: 12, runSpacing: 14, alignment: WrapAlignment.center, children: [
              for (var k = 0; k < n; k++) SizedBox(key: ValueKey('q$part-$i-$k'), width: w, child: _option(q, k, w)),
            ]);
          }),
        ]),
      );

  Widget _option(Question q, int k, double w) {
    final mine = picked[q] == k;
    final color = part == 2
        ? (k == q.answer ? const Color(0xFF8EE6A8) : mine ? const Color(0xFFFFC1B8) : Colors.white)
        : mine ? const Color(0xFFFFB3D4) : Colors.white;
    return Squishy(
      label: q.letters.isEmpty ? 'Đáp án ${'abcd'[k]}' : q.letters[k], color: color, radius: 22, padding: const EdgeInsets.all(7),
      onTap: part == 2 ? null : () { setState(() => picked[q] = k); },
      child: q.letters.isNotEmpty
          ? Center(child: Text(q.letters[k], style: const TextStyle(fontFamily: 'Andika', fontSize: 40, height: 1.3, color: ink)))
          : ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(color: Colors.white, height: (w - 14) * .68, width: double.infinity,
                  child: Image.asset('assets/book/test/${q.pics[k]}.jpg', fit: BoxFit.contain))),
    );
  }
}
