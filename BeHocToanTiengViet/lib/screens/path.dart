import 'package:flutter/material.dart';
import '../data/lessons.dart';
import '../data/model.dart';
import '../state.dart';
import '../ui.dart';

/// Tất cả bài theo chặng: xem lại bài đã học, và phụ huynh chọn chặng bắt đầu.
class PathScreen extends StatefulWidget {
  final Subject subject;
  const PathScreen(this.subject, {super.key});
  @override
  State<PathScreen> createState() => _PathScreenState();
}

class _PathScreenState extends State<PathScreen> {
  late Subject s = widget.subject;

  Future<bool> _ask(String title, String text, String yes) async => await showDialog<bool>(context: context, builder: (c) => AlertDialog(
        title: Text(title), content: Text(text, style: const TextStyle(fontSize: 17)),
        actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Thôi')), TextButton(onPressed: () => Navigator.pop(c, true), child: Text(yes))],
      )) == true;

  @override
  Widget build(BuildContext context) => Scene(
        title: 'Các bài học', tint: subjectColor[s]!,
        child: ListenableBuilder(listenable: Progress.instance, builder: (context, _) {
          final g = Progress.instance, all = lessonsOf(s), done = all.where((l) => g.isLearned(l.id)).length;
          return Center(child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 30), children: [
              Row(children: [
                for (final x in Subject.values) ...[
                  if (x.index > 0) const SizedBox(width: 12),
                  Expanded(child: Squishy(key: ValueKey('tab-${x.name}'), label: subjectName[x], color: s == x ? subjectColor[x]! : Colors.white, radius: 22, onTap: () => setState(() => s = x),
                      child: Center(child: Text(subjectName[x]!, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: s == x ? Colors.white : ink))))),
                ],
              ]),
              const SizedBox(height: 14),
              Text('Bé đã học $done/${all.length} bài', textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, color: ink)),
              for (var st = 1; st <= lastStage(s); st++) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 16, bottom: 8),
                  child: Row(children: [
                    Expanded(child: Text(st >= 11 ? 'Chặng $st · làm quen lớp 2' : 'Chặng $st', style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: ink))),
                    if (g.startOf(s) == st && st > 1) const Text('Bắt đầu từ đây', style: TextStyle(fontSize: 15, color: ink))
                    else if (g.startOf(s) != st) TextButton(
                      key: ValueKey('start-$st'),
                      onPressed: () async {
                        if (await _ask('Bắt đầu từ chặng $st?', 'Dành cho phụ huynh: bài học hôm nay môn ${subjectName[s]} sẽ được chọn lại từ chặng $st trở đi. Các bài đã học vẫn giữ nguyên.', 'Chọn chặng $st')) g.setStart(s, st);
                      },
                      child: const Text('Học từ chặng này'),
                    ),
                  ]),
                ),
                for (final l in all.where((l) => l.stage == st)) Padding(padding: const EdgeInsets.only(bottom: 12), child: Squishy(
                  label: l.title, color: g.isToday(l) ? const Color(0xFFFFF3C4) : Colors.white, radius: 22, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  onTap: () => Navigator.pushNamed(context, '/lesson/${l.id}'),
                  child: Row(children: [
                    Art(l.art, 42), const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(l.title, style: const TextStyle(fontSize: 18, height: 1.25, fontWeight: FontWeight.w700, color: ink)),
                      if (g.isToday(l)) const Text('Bài hôm nay', style: TextStyle(fontSize: 14, color: Color(0xFF8A5300))),
                    ])),
                    if (g.isLearned(l.id)) ...[
                      const Art('star', 30),
                      IconButton(tooltip: 'Học lại bài này', icon: const Icon(Icons.replay_rounded, color: pink), onPressed: () async {
                        if (await _ask('Học lại bài này?', '“${l.title}” sẽ thành bài học hôm nay và không còn trong danh sách đã học.', 'Học lại')) g.unlearn(l);
                      }),
                    ],
                  ]),
                )),
              ],
            ]),
          ));
        }),
      );
}
