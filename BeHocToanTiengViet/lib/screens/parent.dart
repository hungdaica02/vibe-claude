import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../data/lessons.dart';
import '../data/model.dart';
import '../state.dart';
import '../sync.dart';
import '../ui.dart';

/// Trang phụ huynh: chỉnh tốc độ dạy, xem kết quả, chép tiến độ sang máy khác.
class ParentScreen extends StatefulWidget {
  final String? code; // mở từ mã QR của máy khác
  const ParentScreen({super.key, this.code});
  @override
  State<ParentScreen> createState() => _ParentScreenState();
}

class _ParentScreenState extends State<ParentScreen> {
  final field = TextEditingController();
  String note = '';
  @override
  void initState() {
    super.initState();
    if (widget.code != null) { field.text = widget.code!; WidgetsBinding.instance.addPostFrameCallback((_) => _import()); }
  }
  @override
  void dispose() { field.dispose(); super.dispose(); }

  Future<void> _import() async {
    final (d, why) = syncDecode(field.text);
    if (d == null) { setState(() => note = why); return; }
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
          title: const Text('Gộp tiến độ vào máy này?'),
          content: Text('Máy kia đã học ${d.learned.length} bài, có ${d.stars} sao. Bài đã học ở cả hai máy được gộp lại, không mất bài nào. Bài hôm nay sẽ theo máy kia.', style: const TextStyle(fontSize: 17)),
          actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Thôi')), TextButton(autofocus: true, onPressed: () => Navigator.pop(c, true), child: const Text('Gộp'))],
        ));
    if (ok != true || !mounted) return;
    Progress.instance.merge(d);
    setState(() => note = 'Xong! Máy này giờ có ${Progress.instance.learned.length} bài đã học.');
  }

  Widget _head(String s) => Padding(padding: const EdgeInsets.only(top: 22, bottom: 10), child: Text(s, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: ink)));
  Widget _card(List<Widget> c) => Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: Colors.white.withValues(alpha: .85), borderRadius: BorderRadius.circular(24)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: c));
  Widget _pick(String label, List<String> names, int now, void Function(int) set) => Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
        SizedBox(width: MediaQuery.sizeOf(context).width < 560 ? double.infinity : 150, child: Text(label, style: const TextStyle(fontSize: 18, color: ink))),
        for (final (i, n) in names.indexed) Squishy(key: ValueKey('$label-$i'), label: n, radius: 18, color: i == now ? const Color(0xFFD9C6FF) : Colors.white, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6), onTap: () => set(i),
            child: Text(n, style: TextStyle(fontSize: 18, fontWeight: i == now ? FontWeight.w800 : FontWeight.w500, color: ink))),
      ]));

  @override
  Widget build(BuildContext context) => Scene(
        title: 'Dành cho phụ huynh', tint: const Color(0xFF8E6BE8),
        child: ListenableBuilder(listenable: Progress.instance, builder: (context, _) {
          final g = Progress.instance, code = syncEncode(g.pack()), all = g.results(), weak = all.where((x) => x.$2 >= 3 && x.$3 / x.$2 < .8).toList()..sort((a, b) => (a.$3 / a.$2).compareTo(b.$3 / b.$2));
          final link = '${Uri.base.removeFragment()}#/nhap/$code', done = all.fold(0, (a, x) => a + x.$2), good = all.fold(0, (a, x) => a + x.$3);
          return Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 680), child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 36), children: [
            _head('Tự dạy và Tự ôn tập'),
            _card([
              _pick('Giọng cô đọc', const ['Chậm', 'Vừa', 'Nhanh'], g.pace, (v) => g.setTeaching(pace: v)),
              _pick('Chờ bé nghĩ', [for (final s in thinkTimes) '$s giây'], g.think, (v) => g.setTeaching(think: v)),
            ]),
            _head('Kết quả của bé'),
            _card([
              for (final s in Subject.values) ...[
                Text('${subjectName[s]}: đã học ${g.learnedOf({s}).length}/${lessonsOf(s).length} bài', style: const TextStyle(fontSize: 18, color: ink)), const SizedBox(height: 5),
                ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: g.learnedOf({s}).length / lessonsOf(s).length, minHeight: 12, color: subjectColor[s], backgroundColor: const Color(0xFFEDE4F5))), const SizedBox(height: 12),
              ],
              Text(done == 0 ? 'Bé chưa tự làm câu nào.' : 'Bé tự làm $done câu, đúng ngay lần đầu $good câu (${(good * 100 / done).round()}%).', style: const TextStyle(fontSize: 18, color: ink)),
              const Text('Chỉ tính phần Luyện tập và Ôn tập bé tự bấm. Tự dạy và Tự ôn tập không biết bé trả lời đúng hay sai.', style: TextStyle(fontSize: 15, color: Color(0xFF7A5E88))),
            ]),
            if (weak.isNotEmpty) ...[
              _head('Bài bé hay sai, nên ôn lại'),
              for (final (l, n, ok) in weak.take(8)) Padding(padding: const EdgeInsets.only(bottom: 12), child: Squishy(
                label: l.title, radius: 22, onTap: () => Navigator.pushNamed(context, '/lesson/${l.id}'),
                child: Row(children: [Art(l.art, 40), const SizedBox(width: 12), Expanded(child: Text(l.title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: ink))), const SizedBox(width: 8), Text('đúng $ok/$n', style: const TextStyle(fontSize: 17, color: Color(0xFFB3541E)))]),
              )),
            ],
            _head('Chép tiến độ sang máy khác'),
            _card([
              const Text('Từ máy này sang điện thoại: dùng camera điện thoại quét mã, rồi bấm “Gộp”.', style: TextStyle(fontSize: 17, color: ink)),
              const SizedBox(height: 12),
              Center(child: Container(color: Colors.white, padding: const EdgeInsets.all(10), child: QrImageView(data: link, size: 220))),
              const SizedBox(height: 12),
              const Text('Hoặc gõ mã này ở máy kia:', style: TextStyle(fontSize: 17, color: ink)),
              SelectableText(code, style: const TextStyle(fontSize: 20, height: 1.5, fontWeight: FontWeight.w700, color: ink)),
              const SizedBox(height: 8),
              BigButton('Chép mã', color: const Color(0xFF4DBFA5), onTap: () async { await Clipboard.setData(ClipboardData(text: code)); if (mounted) setState(() => note = 'Đã chép mã.'); }),
              const SizedBox(height: 20),
              const Text('Nhập mã của máy kia vào đây:', style: TextStyle(fontSize: 17, color: ink)), const SizedBox(height: 8),
              RemoteField(child: TextField(controller: field, autocorrect: false, textCapitalization: TextCapitalization.characters, style: const TextStyle(fontSize: 18, color: ink), onSubmitted: (_) => _import(),
                  decoration: InputDecoration(filled: true, fillColor: const Color(0xFFF6F0FB), border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none)))),
              const SizedBox(height: 12),
              BigButton('Gộp vào máy này', onTap: _import),
              if (note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text(note, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: ink))),
            ]),
          ])));
        }),
      );
}
