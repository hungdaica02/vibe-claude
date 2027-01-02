import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/model.dart';
import '../state.dart';
import '../ui.dart';

const maxReview = 50;

/// Chọn môn và số câu, rồi tạo đề ngẫu nhiên từ các bài đã học.
class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key});
  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  String subject = 'all';
  late final field = TextEditingController(text: '${Progress.instance.reviewSize}');
  int get count => (int.tryParse(field.text) ?? 0).clamp(0, maxReview);
  @override
  void dispose() { field.dispose(); super.dispose(); }
  void setCount(int n) => setState(() => field.text = '${n.clamp(1, maxReview)}');

  @override
  Widget build(BuildContext context) => Scene(
        title: 'Ôn tập hôm nay', tint: const Color(0xFFB388FF),
        child: ListenableBuilder(listenable: Progress.instance, builder: (context, _) {
          final g = Progress.instance;
          int learned(String k) => g.learnedOf({for (final s in Subject.values) if (k == 'all' || k == s.name) s}).length;
          if (learned('all') == 0) {
            return Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Art('hatching_chick', 130),
              const Text('Bé học xong một bài rồi bấm “Đã học” nhé. Bài ôn tập sẽ lấy từ các bài bé đã học.', textAlign: TextAlign.center, style: TextStyle(fontSize: 22, color: ink)),
              const SizedBox(height: 18),
              BigButton('Đi học bài', onTap: () => Navigator.pushNamedAndRemoveUntil(context, '/', (_) => false)),
            ])));
          }
          return Center(child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(padding: const EdgeInsets.all(18), children: [
              const Text('Bé muốn ôn môn gì?', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: ink)), const SizedBox(height: 10),
              for (final (k, name, art) in [('all', 'Cả hai môn', 'rainbow'), for (final s in Subject.values) (s.name, subjectName[s]!, subjectArt[s]!)])
                Padding(padding: const EdgeInsets.only(bottom: 14), child: Opacity(opacity: learned(k) == 0 ? .45 : 1, child: Squishy(
                  key: ValueKey('subject-$k'), label: name, color: subject == k ? const Color(0xFFD9C6FF) : Colors.white, onTap: learned(k) == 0 ? null : () => setState(() => subject = k),
                  child: Row(children: [
                    Art(art, 40), const SizedBox(width: 12), Expanded(child: Text(name, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: ink))),
                    Text('${learned(k)} bài đã học', style: const TextStyle(fontSize: 16, color: Color(0xFF7A5E88))),
                  ]),
                ))),
              const SizedBox(height: 8),
              const Text('Bé muốn làm bao nhiêu câu?', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: ink)), const SizedBox(height: 12),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Squishy(label: 'Bớt câu', radius: 30, onTap: () => setCount(count - 1), child: const Icon(Icons.remove_rounded, size: 32, color: pink)), const SizedBox(width: 14),
                SizedBox(width: 120, child: RemoteField(child: TextField(
                  controller: field, textAlign: TextAlign.center, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)],
                  onChanged: (_) => setState(() {}), style: const TextStyle(fontSize: 36, height: 1.1, fontWeight: FontWeight.w800, color: ink),
                  decoration: InputDecoration(filled: true, fillColor: Colors.white, semanticCounterText: '', border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none)),
                ))), const SizedBox(width: 14),
                Squishy(label: 'Thêm câu', radius: 30, onTap: () => setCount(count + 1), child: const Icon(Icons.add_rounded, size: 32, color: pink)),
              ]),
              const SizedBox(height: 14),
              Wrap(alignment: WrapAlignment.center, spacing: 12, runSpacing: 12, children: [
                for (final n in [5, 10, 15, 20]) Squishy(key: ValueKey('n-$n'), label: '$n câu', radius: 20, color: count == n ? const Color(0xFFD9C6FF) : Colors.white, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6), onTap: () => setCount(n), child: Text('$n câu', style: const TextStyle(fontSize: 18, color: ink))),
              ]),
              const SizedBox(height: 8),
              const Text('Tối đa $maxReview câu. Từ 5 câu trở lên được thưởng sao.', textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: Color(0xFF7A5E88))),
              const SizedBox(height: 18),
              Wrap(alignment: WrapAlignment.center, spacing: 14, runSpacing: 14, children: [
                BigButton('Tự ôn tập', art: 'princess', color: const Color(0xFF8E6BE8), autofocus: true, onTap: count == 0 ? null : () { g.setReviewSize(count); Navigator.pushNamed(context, '/selfreview/$subject/$count'); }),
                BigButton('Bắt đầu', art: 'star', onTap: count == 0 ? null : () { g.setReviewSize(count); Navigator.pushNamed(context, '/quiz/$subject/$count'); }),
              ]),
            ]),
          ));
        }),
      );
}
