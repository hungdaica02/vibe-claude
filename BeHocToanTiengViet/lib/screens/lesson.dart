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

  void go(int k) { setState(() => i = k); Sound.sfx('pop'); Sound.tell(tipSay(l, l.tips[k])); }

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
    final low = MediaQuery.sizeOf(context).height < 820, t = l.tips[i], color = subjectColor[l.subject]!;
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
                Text('${i + 1}/${l.tips.length}', style: const TextStyle(fontSize: 16, color: Color(0xFF7A5E88))),
                const SizedBox(height: 8),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: Column(key: ValueKey(i), children: [
                    FigView(t.fig, height: low ? 150 : 210), const SizedBox(height: 14),
                    Text(t.text, textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Andika', fontSize: low ? 21 : 25, height: 1.4, color: ink)),
                  ]),
                ),
                const SizedBox(height: 16),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  _arrow('Thẻ trước', Icons.arrow_back_rounded, i == 0 ? null : () => go(i - 1)), const SizedBox(width: 20),
                  SpeakerButton(onTap: () => Sound.tell(tipSay(l, t)), size: 66), const SizedBox(width: 20),
                  _arrow('Thẻ sau', Icons.arrow_forward_rounded, i == l.tips.length - 1 ? null : () => go(i + 1)),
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
