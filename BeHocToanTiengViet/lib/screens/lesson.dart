import 'package:flutter/material.dart';
import '../data/model.dart';
import '../figs.dart';
import '../state.dart';
import '../teach.dart';
import '../ui.dart';

/// Giảng bài bằng từng thẻ, rồi luyện tập, rồi bấm "đã học".
class LessonScreen extends StatefulWidget {
  final Lesson lesson;
  const LessonScreen(this.lesson, {super.key});
  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen> {
  int i = 0;
  Lesson get l => widget.lesson;

  @override
  void initState() { super.initState(); Sound.tell(tipSay(l, l.tips[0])); }
  @override
  void dispose() { Sound.stop(); super.dispose(); }

  /// Sau các thẻ giảng là các ví dụ có lời giải.
  late final List<Q> examples = lessonQs(l).$1;
  int get total => l.tips.length + examples.length;
  void speak() {
    if (i < l.tips.length) { Sound.tell(tipSay(l, l.tips[i])); return; }
    final q = examples[i - l.tips.length], parts = [askSay(l, q), answerSay(l, q)];
    Sound.say(parts.join('. '), parts);
  }
  void go(int k) { setState(() => i = k); Sound.sfx('pop'); speak(); }

  Widget _example(Q q, bool low) => Column(key: ValueKey(i), children: [
        if (q.fig != null) ...[FigView(q.fig!, height: low ? 120 : 170), const SizedBox(height: 10)],
        Text(q.text, textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Andika', fontSize: low ? 20 : 23, height: 1.35, color: ink)),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
          decoration: BoxDecoration(color: const Color(0xFFD6F7DF), borderRadius: BorderRadius.circular(18), border: Border.all(color: green, width: 2)),
          child: Text('${q.answer}${q.unit.isEmpty ? '' : ' ${q.unit}'}', textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Andika', fontSize: low ? 21 : 25, height: 1.3, fontWeight: FontWeight.w700, color: ink)),
        ),
        if (q.why.isNotEmpty && !q.why.startsWith('Đáp án')) Padding(padding: const EdgeInsets.only(top: 8), child: Text(q.why, textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Andika', fontSize: low ? 17 : 19, height: 1.35, color: ink))),
      ]);

  /// Bỏ dấu đã học (bấm nhầm hoặc bé quên bài): bài này thành bài học hôm nay.
  Future<void> again() async {
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
          title: const Text('Học lại bài này?'),
          content: Text('“${l.title}” sẽ thành bài học hôm nay và không còn được tính là đã học.', style: const TextStyle(fontSize: 18)),
          actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Thôi')), TextButton(autofocus: true, onPressed: () => Navigator.pop(c, true), child: const Text('Học lại'))],
        ));
    if (ok == true) Progress.instance.unlearn(l);
  }

  Future<void> done() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Bé học xong bài này rồi chứ?'),
        content: const Text('Bấm “Đã học” thì bé sẽ có bài mới. Chưa thuộc thì mai mình học tiếp bài này nhé.', style: TextStyle(fontSize: 18)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Học tiếp', style: TextStyle(fontSize: 18))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Đã học', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final g = Progress.instance, sticker = g.markLearned(l), next = g.today(l.subject);
    final openNext = await party(context, title: 'Bé giỏi quá!', text: next == null ? 'Bé đã học hết các bài ${subjectName[l.subject]}!' : 'Bài mới của bé: ${next.title}', sticker: sticker, again: next == null ? null : 'Học bài mới', go: 'Về trang chủ');
    if (!mounted) return;
    final n = Navigator.of(context);
    n.popUntil((r) => r.isFirst);
    if (openNext && next != null) n.pushNamed('/lesson/${next.id}');
  }

  @override
  Widget build(BuildContext context) {
    final low = MediaQuery.sizeOf(context).height < 820, t = i < l.tips.length ? l.tips[i] : null, color = subjectColor[l.subject]!;
    return Scene(
      title: l.title, tint: color,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 30), children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 18), constraints: BoxConstraints(minHeight: low ? 0 : 340),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: .88), borderRadius: BorderRadius.circular(34)),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(t != null ? 'Bài giảng ${i + 1}/${l.tips.length}' : 'Ví dụ ${i - l.tips.length + 1}/${examples.length}', style: const TextStyle(fontSize: 16, color: Color(0xFF7A5E88))),
                const SizedBox(height: 8),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: t == null ? _example(examples[i - l.tips.length], low) : Column(key: ValueKey(i), children: [
                    FigView(t.fig, height: low ? 150 : 210), const SizedBox(height: 14),
                    Text(t.text, textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Andika', fontSize: low ? 21 : 25, height: 1.4, color: ink)),
                  ]),
                ),
                const SizedBox(height: 16),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  _arrow('Thẻ trước', Icons.arrow_back_rounded, i == 0 ? null : () => go(i - 1)), const SizedBox(width: 20),
                  SpeakerButton(onTap: speak, size: 66), const SizedBox(width: 20),
                  _arrow('Thẻ sau', Icons.arrow_forward_rounded, i == total - 1 ? null : () => go(i + 1)),
                ]),
              ]),
            ),
            const SizedBox(height: 20),
            ListenableBuilder(
              listenable: Progress.instance,
              builder: (_, _) => Wrap(alignment: WrapAlignment.center, spacing: 14, runSpacing: 16, children: [
                BigButton('Tự dạy', art: 'princess', color: const Color(0xFF8E6BE8), autofocus: true, onTap: () { Sound.stop(); Navigator.pushNamed(context, '/teach/${l.id}'); }),
                BigButton('Luyện tập', art: 'pencil', color: color, onTap: () { Sound.stop(); Navigator.pushNamed(context, '/practice/${l.id}'); }),
                if (Progress.instance.isLearned(l.id)) ...[
                  const Padding(padding: EdgeInsets.all(10), child: Row(mainAxisSize: MainAxisSize.min, children: [Art('star', 30), SizedBox(width: 6), Text('Bé đã học bài này', style: TextStyle(fontSize: 19, color: ink))])),
                  BigButton('Học lại', color: const Color(0xFF9C86C9), onTap: again),
                ]
                else
                  BigButton('Đã học', art: 'star', color: const Color(0xFF3BAA6B), onTap: done),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _arrow(String label, IconData icon, VoidCallback? onTap) => Opacity(
      opacity: onTap == null ? .3 : 1, child: Squishy(label: label, color: softPink, radius: 40, onTap: onTap, child: Icon(icon, size: 34, color: pink)));
}
