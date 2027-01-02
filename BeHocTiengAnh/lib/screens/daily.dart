import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../daily.dart';
import '../data.dart';
import '../state.dart';
import '../tasks.dart';
import '../teach.dart';
import '../ui.dart';
import 'task.dart';

const _andika = TextStyle(fontFamily: 'Andika', fontSize: 22, height: 1.35, color: ink);

/// "Bài Học Hôm Nay". Có [past] thì xem lại bài đã học số đó.
class DailyScreen extends StatefulWidget {
  final Grade g;
  final int? past;
  const DailyScreen(this.g, {super.key, this.past});
  @override
  State<DailyScreen> createState() => DailyScreenState();
}

class DailyScreenState extends State<DailyScreen> {
  late final day = Daily.open(widget.g);
  final scroll = ScrollController();
  Lesson get lesson => widget.past == null ? day.current : day.lesson(widget.past!);
  bool get old => widget.past != null;
  @override
  void didChangeDependencies() { super.didChangeDependencies(); _voices(); }
  @override
  void dispose() { scroll.dispose(); super.dispose(); }

  /// Tải sẵn bản thu của bài, để bấm vào từ là nghe ngay.
  void _voices() {
    if (Sound.enabled) Voices.load(DefaultAssetBundle.of(context), Voices.map(widget.g).of(lesson)).catchError((Object e) => debugPrint('Chưa tải được bản thu: $e'));
  }

  Future<void> learned() async {
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      title: Text('Đã học xong bài ${lesson.no}?'),
      content: const Text('Bài này sẽ vào danh sách ôn tập và app soạn bài mới. Chưa thuộc thì cứ để lại, mai học tiếp.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Học tiếp bài này')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Đã học xong')),
      ]));
    if (ok != true || !mounted) return;
    Sound.stop(); Sound.sfx('win');
    Progress.instance.complete('day/${widget.g.no}/${lesson.no}');
    setState(day.markLearned);
    _voices();
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final l = lesson, s = l.source(widget.g), d = l.since.split('-');
    return Scene(
      title: old ? 'Bài đã học số ${l.no}' : 'Bài Học Hôm Nay', tint: const Color(0xFFFFC98A),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: ListView(controller: scroll, padding: const EdgeInsets.fromLTRB(16, 4, 16, 30), children: [
            _box(const Color(0xFFFFF3C4), Row(children: [
              const Art('sun_with_face', 62), const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Bài số ${l.no}', style: const TextStyle(fontSize: 27, height: 1.2, fontWeight: FontWeight.w800, color: pink)),
                Text('${s.words.length} từ, ${s.sents.length} mẫu câu${s.reads.isEmpty ? '' : ', 1 bài đọc'}. Bắt đầu ngày ${d[2]}/${d[1]}.', style: const TextStyle(fontSize: 16, color: ink)),
              ])),
            ])),
            const SizedBox(height: 16),
            Center(child: BigButton('Tự dạy bài này', art: 'microphone', color: const Color(0xFF8E5BE8), onTap: () {
              Sound.stop();
              Navigator.pushNamed(context, '/g/${widget.g.no}/teach${old ? '/${l.no}' : ''}').then((_) { if (mounted && !old) setState(day.reload); });
            })),
            if (!old) Padding(padding: const EdgeInsets.only(top: 14), child: Center(child: BigButton('Chọn bài khác', art: 'books', color: const Color(0xFF4DB6E8), onTap: () {
              Sound.stop();
              Navigator.pushNamed(context, '/g/${widget.g.no}/lessons');
            }))),
            _title('books', '1. Từ mới', 'Chạm vào từ để nghe'),
            LayoutBuilder(builder: (_, b) {
              final cols = b.maxWidth > 560 ? 2 : 1;
              return Wrap(spacing: 12, runSpacing: 14, children: [for (final w in s.words) SizedBox(width: (b.maxWidth - 12 * (cols - 1)) / cols - .01, child: _word(w))]);
            }),
            _title('speech_balloon', '2. Mẫu câu', 'Nghe rồi đọc theo'),
            for (final (en, vi) in s.sents) _line(en, vi),
            if (s.reads.isNotEmpty) ...[
              _title('blue_book', '3. Bài đọc', 'Nghe, rồi tự đọc to cả đoạn'),
              for (final r in s.reads) _line(r.text, null),
            ],
            _title('pencil', '${s.reads.isEmpty ? 3 : 4}. Luyện tập', 'Đủ nghe, nói, đọc, viết'),
            Center(child: BigButton('Làm bài tập', art: 'magic_wand', color: const Color(0xFFB388FF), onTap: () {
              Sound.stop();
              Navigator.push(context, MaterialPageRoute<void>(builder: (_) => TaskScreen(
                title: 'Luyện tập bài ${l.no}', make: () => lessonTasks(day, l), onFinish: (t) { day.markSeen(t); DayLog.add(widget.g.no, 'task', t.length); })));
            })),
            const SizedBox(height: 30),
            if (!old) _box(Colors.white, Column(children: [
              const Text('Đã thuộc hết bài này chưa?', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: ink)),
              const Text('Chưa thuộc thì mai mở lại vẫn là bài này.', textAlign: TextAlign.center, style: TextStyle(fontSize: 16, color: ink)),
              const SizedBox(height: 12),
              BigButton('Đã học', art: 'star', onTap: learned),
            ])),
            if (!old && day.learned.isNotEmpty) ...[
              _title('trophy', 'Các bài đã học', '${day.learned.length} bài'),
              Wrap(spacing: 10, runSpacing: 12, children: [
                for (final x in day.learned.reversed)
                  Squishy(label: 'Bài đã học ${x.no}', radius: 18, color: const Color(0xFF4DBFA5), padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                      onTap: () => Navigator.pushNamed(context, '/g/${widget.g.no}/today/${x.no}'),
                      child: Text('Bài ${x.no}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white))),
              ]),
            ],
          ]),
        ),
      ),
    );
  }

  Widget _box(Color c, Widget child) => Container(
      width: double.infinity, padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(28)), child: child);

  Widget _title(String art, String a, String b) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 24, 4, 12),
        child: Row(children: [
          Art(art, 40), const SizedBox(width: 10),
          Expanded(child: Text.rich(TextSpan(text: a, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: ink),
              children: [TextSpan(text: '   $b', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500))]))),
        ]),
      );

  Widget _word(Word w) => Squishy(
        label: w.en, radius: 22, padding: const EdgeInsets.all(10), onTap: () => Sound.play(w.sound),
        child: Row(children: [
          if (w.drawing != null) ...[SizedBox(width: 72, height: 72, child: WordPicture(w, hint: true)), const SizedBox(width: 12)],
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(w.en, style: _andika.copyWith(fontSize: 24, height: 1.2)),
            if (w.ipa.isNotEmpty) Text('/${w.ipa.replaceAll('/', '')}/', style: _andika.copyWith(fontSize: 15, color: const Color(0xFFAB8BBB))),
            Text(w.vi, style: const TextStyle(fontSize: 18, height: 1.2, fontWeight: FontWeight.w600, color: ink)),
          ])),
          const Icon(Icons.volume_up_rounded, color: pink, size: 30),
        ]),
      );

  Widget _line(String en, String? vi) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Squishy(
          label: en, radius: 22, padding: const EdgeInsets.all(14), onTap: () => Sound.play('tts:$en'),
          child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(en, style: _andika), if (vi != null) Text(vi, style: const TextStyle(fontSize: 17, color: Color(0xFF8A6F98))),
            ])),
            const SizedBox(width: 10), const Icon(Icons.volume_up_rounded, color: pink, size: 30),
          ]),
        ),
      );
}

/// Bài luyện của một bài học: dài và khó dần theo số bài.
List<Task> lessonTasks(Daily d, Lesson l, [Random? random]) {
  final r = random ?? Random();
  return pickTasks(buildBank(l.source(d.g), d.g.words, r), min(8 + l.no ~/ 2, 20), levelFor(d.g.no, l.no - 1), r, seen: d.seen);
}

List<Task> reviewTasks(Daily d, int count, [Random? random]) {
  final r = random ?? Random();
  return pickTasks(buildBank(d.learnedSource, d.g.words, r), count, d.level, r, seen: d.seen);
}

/// "Ôn Tập Hôm Nay": chọn số câu, đề rút từ các bài đã học.
class ReviewScreen extends StatefulWidget {
  final Grade g;
  const ReviewScreen(this.g, {super.key});
  @override
  State<ReviewScreen> createState() => ReviewScreenState();
}

class ReviewScreenState extends State<ReviewScreen> {
  static const most = 200;
  late final day = Daily.open(widget.g);
  late final bankSize = buildBank(day.learnedSource, widget.g.words, Random()).length;
  final box = TextEditingController(text: '10');
  int get count => (int.tryParse(box.text) ?? 0);
  @override
  void dispose() { box.dispose(); super.dispose(); }

  void start() => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => TaskScreen(
      title: 'Ôn Tập Hôm Nay', tint: const Color(0xFFA8E6CF), make: () => reviewTasks(day, count), doneKey: 'review${widget.g.no}/${day.learned.length}', onFinish: (t) { day.markSeen(t); DayLog.add(widget.g.no, 'task', t.length); })));

  @override
  Widget build(BuildContext context) {
    final ok = count >= 1 && count <= most;
    return Scene(
      title: 'Ôn Tập Hôm Nay', tint: const Color(0xFFA8E6CF),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Container(
              width: double.infinity, padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(34)),
              child: Column(children: day.learned.isEmpty ? [
                const Art('books', 110), const SizedBox(height: 10),
                const Text('Chưa có bài nào để ôn', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: pink)),
                const Text('Học xong Bài Học Hôm Nay rồi bấm "Đã học", bài đó sẽ có trong phần ôn tập.', textAlign: TextAlign.center, style: TextStyle(fontSize: 18, color: ink)),
                const SizedBox(height: 18),
                BigButton('Mở Bài Học Hôm Nay', onTap: () => Navigator.pushReplacementNamed(context, '/g/${widget.g.no}/today')),
              ] : [
                const Art('crown', 90),
                Text('Ôn ${day.learned.length} bài đã học', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: pink)),
                Text('Ngân hàng đang có $bankSize câu từ các bài này.', textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, color: ink)),
                const SizedBox(height: 18),
                const Text('Muốn làm bao nhiêu câu?', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: ink)),
                const SizedBox(height: 10),
                SizedBox(width: 150, child: TextField(
                  key: const ValueKey('count'), controller: box, keyboardType: TextInputType.number, textAlign: TextAlign.center, onChanged: (_) => setState(() {}),
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
                  style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: ink),
                  decoration: InputDecoration(filled: true, fillColor: softPink, border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none)))),
                const SizedBox(height: 12),
                Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: [
                  for (final n in const [5, 10, 20, 30, 50])
                    Squishy(label: '$n câu', radius: 18, color: count == n ? const Color(0xFFFFD6E8) : softPink, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                        onTap: () => setState(() => box.text = '$n'), child: Text('$n', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: ink))),
                ]),
                const SizedBox(height: 20),
                if (!ok) const Text('Nhập số từ 1 đến $most nhé.', style: TextStyle(fontSize: 16, color: Color(0xFFC62828))),
                Wrap(spacing: 14, runSpacing: 14, alignment: WrapAlignment.center, children: [
                  BigButton('Bắt đầu', art: 'star', onTap: ok ? start : null),
                  BigButton('Tự ôn tập', art: 'headphone', color: const Color(0xFF2E9E6B), onTap: ok ? () => Navigator.pushNamed(context, '/g/${widget.g.no}/teach/review/$count') : null),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
