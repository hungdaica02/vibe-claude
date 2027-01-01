import 'package:flutter/material.dart';
import '../data.dart';
import '../state.dart';
import '../ui.dart';

/// Trang sách thật kèm nút nghe. Không có [unit] thì mở cả cuốn.
class BookScreen extends StatefulWidget {
  final Unit? unit;
  const BookScreen({super.key, this.unit});
  @override
  State<BookScreen> createState() => _BookScreenState();
}

class _BookScreenState extends State<BookScreen> {
  late final int from = widget.unit?.page ?? firstPage;
  late final int to = widget.unit == null ? lastPage : from + 2;
  late int page = from;
  void go(int d) { Sound.stop(); setState(() => page += d); }

  @override
  Widget build(BuildContext context) {
    final last = page == to;
    final u = widget.unit;
    return Scene(
      title: u == null ? 'Cuốn sách' : 'Sách của bé', tint: u?.color ?? const Color(0xFF4DB6E8),
      child: Column(children: [
        ValueListenableBuilder(
          valueListenable: Sound.playing,
          builder: (_, now, _) => Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: [
            for (final t in tracksOn(page))
              Squishy(
                radius: 22, label: t.label, padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                color: now == t.asset ? const Color(0xFFFFD6E8) : Colors.white,
                onTap: () => now == t.asset ? Sound.stop() : Sound.play(t.asset),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Art(t.art, 28), const SizedBox(width: 6),
                  Text(t.label, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: ink)),
                  Icon(now == t.asset ? Icons.stop_rounded : Icons.play_arrow_rounded, color: pink, size: 28),
                ]),
              ),
          ]),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: InteractiveViewer(
              maxScale: 4,
              child: Center(
                child: ClipRRect(borderRadius: BorderRadius.circular(18),
                    child: Image.asset('assets/book/pages/p$page.jpg', fit: BoxFit.contain, semanticLabel: 'Trang $page')),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 18),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Squishy(label: 'Trang trước', padding: const EdgeInsets.all(8), onTap: page == from ? null : () => go(-1),
                child: Icon(Icons.chevron_left_rounded, size: 36, color: page == from ? Colors.black12 : pink)),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 22),
                child: Text('Trang $page', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: ink))),
            if (last && u != null)
              BigButton('Xong', art: 'star', onTap: () => celebrate(context, '${u.no}/book'))
            else
              Squishy(label: 'Trang sau', padding: const EdgeInsets.all(8), onTap: last ? null : () => go(1),
                  child: Icon(Icons.chevron_right_rounded, size: 36, color: last ? Colors.black12 : pink)),
          ]),
        ),
      ]),
    );
  }
}
