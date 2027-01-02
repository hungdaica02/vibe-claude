import 'dart:math';
import 'package:flutter/material.dart';
import '../data/model.dart';
import '../speech/speech.dart';
import '../state.dart';
import '../ui.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});
  @override
  Widget build(BuildContext context) => Scene(
        title: '', home: true,
        child: ListenableBuilder(
          listenable: Progress.instance,
          builder: (context, _) => LayoutBuilder(builder: (context, b) {
            final side = max(16.0, (b.maxWidth - 900) / 2), narrow = b.maxWidth < 620;
            final cards = [for (final s in Subject.values) _TodayCard(s)];
            return ListView(padding: EdgeInsets.fromLTRB(side, 14, side, 36), children: [
              Row(children: [
                const Bobbing(child: Art('hatching_chick', 80)), const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Bé Học Toán và Tiếng Việt', style: TextStyle(fontSize: narrow ? 24 : 36, height: 1.1, fontWeight: FontWeight.w800, color: pink)),
                  Text('Hôm nay mình học gì nào?', style: TextStyle(fontSize: narrow ? 16 : 20, color: ink)),
                ])),
                const StarBadge(),
              ]),
              const SizedBox(height: 16),
              if (Subject.values.any((s) => Progress.instance.today(s) != null)) ...[const _AutoCard('teach', 'Tự dạy', 'Bấm một lần, cô giảng hết bài hôm nay', '/teach', autofocus: true), const SizedBox(height: 22)],
              const _Heading('sun_with_face', 'Bài học hôm nay'),
              if (narrow) ...[cards[0], const SizedBox(height: 16), cards[1]]
              else IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(child: cards[0]), const SizedBox(width: 16), Expanded(child: cards[1])])),
              const SizedBox(height: 22),
              const _Heading('magic_wand', 'Ôn tập hôm nay'),
              if (Progress.instance.learned.isNotEmpty) ...[_AutoCard('selfreview', 'Tự ôn tập', 'Bấm một lần, cô hỏi ${Progress.instance.reviewSize} câu rồi đọc đáp án', '/selfreview/all/${Progress.instance.reviewSize}'), const SizedBox(height: 16)],
              const _ReviewCard(),
              const SizedBox(height: 20),
              Row(children: [
                Expanded(child: _Quick('Các bài học', 'rainbow', const Color(0xFF4DBFA5), '/path/toan')), const SizedBox(width: 14),
                Expanded(child: _Quick('Sticker của bé', 'ribbon', const Color(0xFFFF9E80), '/stickers')),
              ]),
              const _VoiceNote(),
            ]);
          }),
        ),
      );
}

class _Heading extends StatelessWidget {
  final String art, text;
  const _Heading(this.art, this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [Art(art, 34), const SizedBox(width: 8), Text(text, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: ink))]),
      );
}

class _TodayCard extends StatelessWidget {
  final Subject s;
  const _TodayCard(this.s);
  @override
  Widget build(BuildContext context) {
    final g = Progress.instance, l = g.today(s), color = subjectColor[s]!, day = g.dayNo(s);
    return Squishy(
      key: ValueKey('today-${s.name}'), label: '${subjectName[s]}: ${l?.title ?? 'đã học hết'}',
      onTap: () => Navigator.pushNamed(context, l == null ? '/path/${s.name}' : '/lesson/${l.id}'),
      child: Row(children: [
        Container(
          width: 104, height: 112, alignment: Alignment.center,
          decoration: BoxDecoration(color: color.withValues(alpha: .18), borderRadius: BorderRadius.circular(22)),
          child: Art(l?.art ?? 'trophy', 78),
        ),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 1), decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(14)),
            child: Text(subjectName[s]!, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white)),
          ),
          const SizedBox(height: 4),
          Text(l?.title ?? 'Bé đã học hết rồi!', style: const TextStyle(fontSize: 21, height: 1.2, fontWeight: FontWeight.w800, color: ink)),
          Text(l == null ? 'Bé ôn tập mỗi ngày nhé' : 'Chặng ${l.stage}${day > 1 ? ' · học ngày thứ $day' : ''}', style: const TextStyle(fontSize: 16, color: Color(0xFF7A5E88))),
        ])),
        const Icon(Icons.play_circle_fill_rounded, color: pink, size: 44),
      ]),
    );
  }
}

/// Một lần bấm là app tự chạy: dạy hai bài hôm nay, hoặc ôn các bài đã học.
class _AutoCard extends StatelessWidget {
  final String id, title, text, to;
  final bool autofocus;
  const _AutoCard(this.id, this.title, this.text, this.to, {this.autofocus = false});
  @override
  Widget build(BuildContext context) => Squishy(
        key: ValueKey(id), autofocus: autofocus, color: const Color(0xFF8E6BE8), label: title, onTap: () => Navigator.pushNamed(context, to),
        child: Row(children: [
          const Art('princess', 72), const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 28, height: 1.15, fontWeight: FontWeight.w800, color: Colors.white)),
            Text(text, style: const TextStyle(fontSize: 18, height: 1.25, color: Colors.white)),
          ])),
          const Icon(Icons.play_circle_fill_rounded, color: Colors.white, size: 52),
        ]),
      );
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard();
  @override
  Widget build(BuildContext context) {
    final n = Progress.instance.learned.length;
    return Squishy(
      key: const ValueKey('review'), color: const Color(0xFFFFF3C4), label: 'Ôn tập hôm nay', onTap: () => Navigator.pushNamed(context, '/review'),
      child: Row(children: [
        const Art('crown', 70), const SizedBox(width: 14),
        Expanded(child: Text(n == 0 ? 'Học xong bài đầu tiên là bé có bài ôn tập' : 'Bé đã học $n bài. Mình cùng ôn lại nhé!',
            style: const TextStyle(fontSize: 20, height: 1.25, fontWeight: FontWeight.w700, color: ink))),
        const Icon(Icons.play_circle_fill_rounded, color: Color(0xFFE89B00), size: 44),
      ]),
    );
  }
}

class _Quick extends StatelessWidget {
  final String text, art, to;
  final Color color;
  const _Quick(this.text, this.art, this.color, this.to);
  @override
  Widget build(BuildContext context) => Squishy(
        color: color, label: text, onTap: () => Navigator.pushNamed(context, to), padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
        child: FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Art(art, 36), const SizedBox(width: 8),
          Text(text, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700)),
        ])),
      );
}

/// Báo cho phụ huynh khi máy không có giọng đọc tiếng Việt.
class _VoiceNote extends StatefulWidget {
  const _VoiceNote();
  @override
  State<_VoiceNote> createState() => _VoiceNoteState();
}

class _VoiceNoteState extends State<_VoiceNote> {
  bool show = false;
  @override
  void initState() {
    super.initState();
    // Trình duyệt nạp danh sách giọng hơi trễ.
    if (Sound.enabled) Future.delayed(const Duration(seconds: 3), () { if (mounted) setState(() => show = !hasVietnameseVoice()); });
  }
  @override
  Widget build(BuildContext context) => !show ? const SizedBox.shrink() : const Padding(
        padding: EdgeInsets.only(top: 22),
        child: Text('Phụ huynh: máy này chưa có giọng đọc tiếng Việt nên nút loa trong phần luyện tập sẽ im lặng (Tự dạy và Tự ôn tập vẫn có tiếng). Mở bằng Microsoft Edge, hoặc cài giọng tiếng Việt trong phần cài đặt của máy.',
            textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: ink)),
      );
}

class Bobbing extends StatefulWidget {
  final Widget child;
  const Bobbing({super.key, required this.child});
  @override
  State<Bobbing> createState() => _BobbingState();
}

class _BobbingState extends State<Bobbing> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..repeat(reverse: true);
  @override
  void dispose() { c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: c, child: widget.child,
        builder: (_, child) => Transform.translate(offset: Offset(0, -7 * Curves.easeInOut.transform(c.value)), child: Transform.rotate(angle: (c.value - .5) * .1, child: child)),
      );
}
