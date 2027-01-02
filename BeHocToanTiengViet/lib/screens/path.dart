import 'package:flutter/material.dart';
import '../data/lessons.dart';
import '../data/model.dart';
import '../state.dart';
import '../teach.dart' as t;
import '../ui.dart';

/// Bảng bài học theo lớp: ô caro, bài đã học tô đậm, bài chưa học để mờ. Chọn ô nào thì mở bài đó.
class PathScreen extends StatefulWidget {
  final Subject subject;
  final bool teach; // chọn bài để cô tự dạy thay vì mở bài
  const PathScreen(this.subject, {super.key, this.teach = false});
  @override
  State<PathScreen> createState() => _PathScreenState();
}

class _PathScreenState extends State<PathScreen> {
  late Subject s = widget.subject;
  late int grade = Progress.instance.today(s)?.grade ?? 1;

  @override
  void initState() {
    super.initState();
    if (widget.teach) Sound.marksReady?.then((_) { if (mounted) setState(() {}); }); // danh sách tiếng có thể tải xong sau khi mở bảng
  }

  Future<void> _follow() async {
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
          title: Text('Học $_name lớp $grade từ hôm nay?'),
          content: const Text('Dành cho phụ huynh: bài học hôm nay của môn này sẽ lấy từ lớp đã chọn trở đi. Các bài đã học vẫn giữ nguyên.', style: TextStyle(fontSize: 17)),
          actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Thôi')), TextButton(autofocus: true, onPressed: () => Navigator.pop(c, true), child: Text('Chọn lớp $grade'))],
        ));
    if (ok == true) Progress.instance.setStart(s, firstStage(grade));
  }

  /// Bài đã thu đủ lời giảng chưa (trên tivi, bài chưa thu chỉ có chữ và hình).
  final _voice = <String, bool>{};
  bool _hasVoice(Lesson l) => t.recorded != null && (_voice[l.id] ??= t.teachLesson(l).where((b) => b.page.part == t.Part.tip).every((b) => t.heard(b.say)));

  String get _name => subjectAt(s, grade);

  Widget _tab(String key, String text, bool on, VoidCallback go, {double size = 18, EdgeInsets pad = const EdgeInsets.symmetric(horizontal: 14, vertical: 7), bool first = false}) =>
      Squishy(key: ValueKey(key), label: text, autofocus: first, radius: 18, padding: pad, color: on ? subjectColor[s]! : Colors.white, onTap: go,
          child: Text(text, textAlign: TextAlign.center, style: TextStyle(fontSize: size, fontWeight: FontWeight.w700, color: on ? Colors.white : ink)));

  @override
  Widget build(BuildContext context) => Scene(
        title: widget.teach ? 'Chọn bài Tự dạy' : 'Các bài học', tint: subjectColor[s]!,
        child: ListenableBuilder(listenable: Progress.instance, builder: (context, _) {
          final g = Progress.instance, all = lessonsOf(s).where((l) => l.grade == grade).toList()..sort((a, b) => a.stage - b.stage), done = all.where((l) => g.isLearned(l.id)).length;
          return Center(child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 30), children: [
              Wrap(alignment: WrapAlignment.center, spacing: 9, runSpacing: 11, children: [
                for (var k = 1; k <= 9; k++) _tab('grade-$k', 'Lớp $k', k == grade, () => setState(() => grade = k), size: 17, first: k == grade),
              ]),
              const SizedBox(height: 14),
              Wrap(alignment: WrapAlignment.center, spacing: 12, runSpacing: 11, children: [
                for (final x in Subject.values) _tab('tab-${x.name}', subjectAt(x, grade), x == s, () => setState(() => s = x), size: 20, pad: const EdgeInsets.symmetric(horizontal: 26, vertical: 9)),
              ]),
              const SizedBox(height: 14),
              Text('$_name lớp $grade: đã học $done/${all.length} bài${widget.teach ? '. Bấm vào bài nào cô dạy bài đó' : ''}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: ink)),
              const SizedBox(height: 10),
              LayoutBuilder(builder: (_, b) {
                final cols = b.maxWidth < 460 ? 2 : b.maxWidth < 700 ? 3 : b.maxWidth < 900 ? 4 : 5;
                return Container(
                  decoration: BoxDecoration(border: Border.all(color: subjectColor[s]!, width: 2)),
                  child: Column(children: [
                    for (var row = 0; row * cols < all.length; row++) Row(children: [
                      for (var c = 0; c < cols; c++) Expanded(child: row * cols + c < all.length
                          ? _cell(all[row * cols + c], row * cols + c + 1, (row + c).isEven)
                          : Container(height: 104, color: _shade(false, (row + c).isEven))),
                    ]),
                  ]),
                );
              }),
              const SizedBox(height: 16),
              if (widget.teach) const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.volume_up_rounded, size: 22, color: ink), SizedBox(width: 6),
                Flexible(child: Text('Bài có hình loa là đã có tiếng cô giảng', style: TextStyle(fontSize: 17, color: ink))),
              ])
              else if (gradeOf(g.startOf(s)) == grade) Text('Bài học hôm nay đang lấy từ lớp này', textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, color: ink))
              else Center(child: _tab('follow', 'Học lớp $grade từ hôm nay', false, _follow)),
            ]),
          ));
        }),
      );

  Color _shade(bool learned, bool even) => learned ? Color.lerp(subjectColor[s]!, Colors.black, even ? .12 : .24)! : even ? Colors.white : Color.lerp(Colors.white, subjectColor[s]!, .13)!;

  Widget _cell(Lesson l, int no, bool even) {
    final g = Progress.instance, learned = g.isLearned(l.id), today = g.isToday(l), color = learned ? Colors.white : const Color(0xFF756C80);
    return Squishy(
      key: ValueKey('cell-${l.id}'), label: '${l.title}, ${learned ? 'đã học' : 'chưa học'}', radius: 0, flat: true, padding: EdgeInsets.zero, color: _shade(learned, even),
      onTap: () => Navigator.pushNamed(context, '/${widget.teach ? 'teach' : 'lesson'}/${l.id}'),
      child: Container(
        height: 104, width: double.infinity, padding: const EdgeInsets.all(8),
        decoration: today ? BoxDecoration(border: Border.all(color: const Color(0xFFF09A1A), width: 4)) : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text('$no', style: TextStyle(fontSize: 15, height: 1.2, fontWeight: FontWeight.w700, color: color)), const Spacer(),
            if (today) const Text('Hôm nay', style: TextStyle(fontSize: 13, height: 1.2, fontWeight: FontWeight.w700, color: Color(0xFF9A5200))),
            if (widget.teach && _hasVoice(l)) Icon(Icons.volume_up_rounded, size: 18, color: color),
            if (learned) const Art('star', 19),
          ]),
          Expanded(child: Center(child: Text(l.title, textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, height: 1.2, fontWeight: learned ? FontWeight.w800 : FontWeight.w500, color: color)))),
        ]),
      ),
    );
  }
}
