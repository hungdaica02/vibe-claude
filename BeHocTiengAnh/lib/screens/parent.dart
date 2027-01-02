import 'package:flutter/material.dart';
import '../daily.dart';
import '../data.dart';
import '../state.dart';
import '../teach.dart';
import '../ui.dart';

/// Trang cho bố mẹ: đã học những gì, ngày nào học, bài nào đến hạn ôn.
class ParentScreen extends StatelessWidget {
  final Grade g;
  const ParentScreen(this.g, {super.key});

  @override
  Widget build(BuildContext context) {
    final day = Daily.open(g), log = DayLog.read(g.no), now = DateTime.now();
    final today = DateTime.utc(now.year, now.month, now.day);
    int sum(String k) => log.values.fold(0, (a, d) => a + ((d[k] as num?)?.toInt() ?? 0));
    final words = {for (final l in day.learned) ...l.words}.length, sents = {for (final l in day.learned) ...l.sents}.length;
    final due = Srs.due(g.no, day.learned);
    var streak = 0;
    // Hôm nay chưa học thì chuỗi ngày vẫn tính tới hôm qua.
    for (var d = log.containsKey(dayText(today)) ? today : today.subtract(const Duration(days: 1)); log.containsKey(dayText(d)); d = d.subtract(const Duration(days: 1))) { streak++; }
    final start = today.subtract(Duration(days: 27 + today.weekday - 1));
    Widget box(Widget child) => Container(width: double.infinity, margin: const EdgeInsets.only(bottom: 16), padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(28)), child: child);
    Widget title(String t) => Text(t, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: pink));
    Widget number(String n, String t, Color c) => Container(
        width: 148, padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(22)),
        child: Column(children: [
          Text(n, style: const TextStyle(fontSize: 34, height: 1.1, fontWeight: FontWeight.w800, color: ink)),
          Text(t, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, height: 1.2, color: ink))]));
    return Scene(
      title: 'Bố mẹ xem: lớp ${g.no}', tint: const Color(0xFFBFD9FF),
      child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 860),
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 30), children: [
          box(Wrap(spacing: 12, runSpacing: 12, alignment: WrapAlignment.center, children: [
            number('${day.learned.length}', 'bài đã học', const Color(0xFFFFE3F0)),
            number('$words', 'từ', const Color(0xFFFFF3C4)),
            number('$sents', 'mẫu câu', const Color(0xFFDDF6E8)),
            number('${log.length}', 'ngày có học', const Color(0xFFE6DDFF)),
            number('$streak', 'ngày liên tiếp', const Color(0xFFFFE0CC)),
            number('${sum('m')}', 'phút tự dạy, tự ôn', const Color(0xFFD5ECFA)),
            number('${sum('task')}', 'câu đã tự làm', const Color(0xFFFFE3F0)),
          ])),
          box(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            title('5 tuần gần đây'), const SizedBox(height: 10),
            Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: Table(children: [
              TableRow(children: [for (final t in const ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN']) Center(child: Text(t, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: ink)))]),
              for (var w = 0; w < 5; w++) TableRow(children: [for (var i = 0; i < 7; i++) _day(start.add(Duration(days: w * 7 + i)), today, log)]),
            ]))),
            const SizedBox(height: 6),
            const Text('Ô hồng là ngày có học. Việc học trước ngày 2/1/2027 chưa được ghi lại theo ngày.', style: TextStyle(fontSize: 15, color: ink)),
          ])),
          box(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            title('Ôn theo lịch nhớ'), const SizedBox(height: 4),
            Text(day.learned.isEmpty ? 'Chưa có bài nào bấm "Đã học".' : due.isEmpty ? 'Hôm nay không có bài nào đến hạn ôn.'
                : 'Đến hạn ôn: ${[for (final l in day.learned) if (due.contains(l.no)) 'bài ${l.no}'].join(', ')}.', style: const TextStyle(fontSize: 18, color: ink)),
            const Text('Mỗi bài được ôn lại sau 1, 3, 7, 14, 30 rồi 60 ngày.', style: TextStyle(fontSize: 15, color: ink)),
            if (due.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: BigButton('Tự ôn tập', art: 'headphone', color: const Color(0xFF2E9E6B),
                onTap: () => Navigator.pushNamed(context, '/g/${g.no}/teach/review'))),
          ])),
          if (day.learned.isNotEmpty) box(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            title('Các bài đã học'),
            for (final l in day.learned.reversed.take(30)) Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Squishy(label: 'Xem bài ${l.no}', radius: 18, color: softPink, onTap: () => Navigator.pushNamed(context, '/g/${g.no}/today/${l.no}'),
                  child: SizedBox(width: double.infinity, child: Text('Bài ${l.no}: ${l.words.join(', ')}', style: const TextStyle(fontSize: 17, color: ink)))),
            ),
          ])),
          box(const SpeakerTest()),
          const Text('Số liệu chỉ tính trên máy này.', textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: ink)),
        ]),
      )),
    );
  }

  Widget _day(DateTime d, DateTime today, Map<String, dynamic> log) {
    final on = log.containsKey(dayText(d)), later = d.isAfter(today);
    return Padding(padding: const EdgeInsets.all(3), child: Container(
        height: 38, alignment: Alignment.center,
        decoration: BoxDecoration(color: on ? pink : later ? Colors.transparent : softPink, borderRadius: BorderRadius.circular(12),
            border: d == today ? Border.all(color: ink, width: 2) : null),
        child: Text('${d.day}', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: on ? Colors.white : later ? const Color(0x555B3A6B) : ink))));
  }
}

/// Phát cùng một câu bằng bốn cách, để biết tivi nghe được cách nào.
class SpeakerTest extends StatefulWidget {
  const SpeakerTest({super.key});
  @override
  State<SpeakerTest> createState() => _SpeakerTestState();
}

class _SpeakerTestState extends State<SpeakerTest> {
  String note = 'Bấm từng nút. Nút nào không nghe thấy tiếng thì nhớ số của nút đó.';
  Future<void> _try(int n, String how, double rate) async {
    setState(() => note = 'Nút $n: đang phát...');
    final ok = await Sound.clip(Voices.url(clipId('vi', TeachWriter.testLine)), rate, how: how);
    if (mounted) setState(() => note = ok ? 'Nút $n: máy báo đã phát xong.' : 'Nút $n: máy báo không phát được.');
  }

  @override
  void dispose() { Sound.stop(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Thử loa', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: pink)),
        const SizedBox(height: 4),
        Text(note, style: const TextStyle(fontSize: 18, color: ink)),
        const SizedBox(height: 12),
        Wrap(spacing: 12, runSpacing: 12, children: [
          for (final (i, x) in const [('Giọng giảng', '', 1.0), ('Giọng giảng chậm', '', .85), ('Bài hát', 'blob', 1.0), ('Bài hát, cách 2', 'wa', 1.0)].indexed)
            Squishy(label: 'Thử loa ${i + 1}', radius: 18, color: softPink, onTap: () => _try(i + 1, x.$2, x.$3),
                child: Text('${i + 1}. ${x.$1}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: ink))),
        ]),
      ]);
}
