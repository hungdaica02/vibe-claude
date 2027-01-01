import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import '../data.dart';
import '../state.dart';
import '../ui.dart';
import 'papers.dart';

/// Một đề hoặc phiếu trong kho, nội dung nằm ở file riêng.
class Exam {
  final int grade, unit, questions, answers;
  final String id, title, note;
  final List<Track> tracks;
  final int pages; // > 0: phiếu dạng trang ảnh, mở bằng màn hình vẽ
  const Exam(this.grade, this.id, this.title, this.note, this.unit, this.questions, this.answers, this.tracks, [this.pages = 0]);
  PaperSet get paper => PaperSet(title, title, [for (var i = 0; i < pages; i++) 'g$grade/p/${id}_$i'], doneKey: doneKey, tracks: tracks);
  String get asset => 'assets/book/g$grade/t/$id.json';
  String get doneKey => 'exam/$grade/$id';
  String get route => '/g/$grade/exams/$id';
}

class ExamGroup {
  final String title, art;
  final List<Exam> exams;
  const ExamGroup(this.title, this.art, this.exams);
}

final _groups = <int, List<ExamGroup>>{};
Future<List<ExamGroup>> loadExams(AssetBundle bundle, int g) async => _groups[g] ??= [
      for (final c in jsonDecode(await bundle.loadString('assets/book/g$g/exams.json')) as List)
        ExamGroup(c['title'] as String, c['art'] as String, [
          for (final e in c['exams'] as List)
            Exam(g, e['id'] as String, e['title'] as String, e['note'] as String? ?? '', e['unit'] as int? ?? 0, e['q'] as int? ?? 0, e['a'] as int? ?? 0, [
              for (final t in e['tracks'] as List? ?? const []) Track(0, t[0] as String, 'headphone', 'book/g$g/a/${t[1]}.mp3'),
            ], e['p'] as int? ?? 0),
        ]),
    ];

/// Kho đề và phiếu của một lớp; có [unit] thì chỉ hiện phiếu của bài đó.
class ExamsScreen extends StatefulWidget {
  final int grade;
  final int? unit;
  const ExamsScreen(this.grade, {super.key, this.unit});
  @override
  State<ExamsScreen> createState() => _ExamsScreenState();
}

class _ExamsScreenState extends State<ExamsScreen> {
  List<ExamGroup>? all;
  int? open;
  bool failed = false;
  late int unit = widget.unit ?? 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (all == null && !failed) _load();
  }

  Future<void> _load() async {
    try {
      final v = await loadExams(DefaultAssetBundle.of(context), widget.grade);
      if (mounted) setState(() => all = v);
    } catch (_) { if (mounted) setState(() => failed = true); }
  }

  @override
  Widget build(BuildContext context) {
    final groups = all, pad = max(14.0, (MediaQuery.sizeOf(context).width - 860) / 2);
    final shown = groups == null ? const <(int, ExamGroup, List<Exam>)>[] : [
      for (final (i, g) in groups.indexed)
        if (g.exams.where((e) => unit == 0 || e.unit == unit).toList() case final l when l.isNotEmpty) (i, g, l),
    ];
    final cur = shown.any((s) => s.$1 == open) ? open : shown.isEmpty ? null : shown.first.$1;
    final list = [for (final s in shown) if (s.$1 == cur) ...s.$3];
    return Scene(
      title: unit > 0 ? 'Kho đề, phiếu bài $unit' : 'Kho đề, phiếu lớp ${widget.grade}', tint: const Color(0xFFFFC98A),
      child: groups == null ? Center(child: failed ? BigButton('Chưa tải được, thử lại', art: 'star', onTap: () { setState(() => failed = false); _load(); }) : const CircularProgressIndicator(color: pink)) : ListenableBuilder(
        listenable: Progress.instance,
        builder: (context, _) => CustomScrollView(slivers: [
          SliverToBoxAdapter(child: _chips(pad, [
              for (final (i, g, l) in shown)
                Squishy(
                  label: g.title, radius: 18, color: i == cur ? pink : Colors.white, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  onTap: () => setState(() => open = i),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Art(g.art, 24), const SizedBox(width: 6),
                    Flexible(child: Text('${g.title} (${l.length})', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: i == cur ? Colors.white : ink))),
                  ]),
                ),
            ])),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(pad, 0, pad, 30),
            sliver: SliverList.builder(itemCount: list.length, itemBuilder: (context, i) => _row(context, list[i])),
          ),
        ]),
      ),
    );
  }

  /// Màn hẹp: một hàng vuốt ngang để danh sách đề không bị đẩy xuống dưới.
  Widget _chips(double pad, List<Widget> l) => MediaQuery.sizeOf(context).width < 600 || MediaQuery.sizeOf(context).height < 480
      ? SizedBox(height: 58, child: ListView.separated(
          scrollDirection: Axis.horizontal, padding: EdgeInsets.fromLTRB(pad, 4, pad, 12), itemCount: l.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8), itemBuilder: (_, i) => l[i]))
      : Padding(padding: EdgeInsets.fromLTRB(pad, 4, pad, 14), child: Wrap(spacing: 8, runSpacing: 10, children: l));

  Widget _row(BuildContext context, Exam e) {
    final p = Progress.instance, best = p.read('mark/${e.doneKey}');
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Squishy(
        label: e.title, radius: 20, padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        onTap: () => Navigator.pushNamed(context, e.route),
        child: Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(e.title, style: const TextStyle(fontSize: 18, height: 1.2, fontWeight: FontWeight.w800, color: ink)),
            Text([if (e.note.isNotEmpty) e.note, if (e.pages > 0) '${e.pages} trang, viết thẳng lên trang', if (e.questions > 0) '${e.questions} câu trắc nghiệm', if (e.answers > 0) 'chấm được ${e.answers} câu'].join(' · '),
                maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, height: 1.25, color: ink)),
          ])),
          if (e.tracks.isNotEmpty) const Padding(padding: EdgeInsets.only(left: 8), child: Icon(Icons.headphones_rounded, color: pink)),
          if (best != null) Padding(padding: const EdgeInsets.only(left: 8), child: Text('$best', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: pink))),
          if (p.has(e.doneKey)) const Padding(padding: EdgeInsets.only(left: 6), child: Art('star', 26)),
        ]),
      ),
    );
  }
}

/// Làm một đề dạng chữ: bấm phương án, gõ vào chỗ trống, chấm, xem đáp án.
class ExamScreen extends StatefulWidget {
  final int grade;
  final String id;
  const ExamScreen(this.grade, this.id, {super.key});
  @override
  State<ExamScreen> createState() => ExamScreenState();
}

class ExamScreenState extends State<ExamScreen> {
  Exam? exam;
  List body = const [], key_ = const [];
  Map<String, dynamic> mine = {}; // 'q3' -> phương án, 'b12/0' -> chữ bé gõ
  final shown = <String>{}; // đáp án in sẵn đã chạm mở
  bool marked = false, showKey = false, missing = false, failed = false;

  @override
  void didChangeDependencies() { super.didChangeDependencies(); if (exam == null && !missing && !failed) _load(); }

  Future<void> _load() async {
    try { await _read(); } catch (_) { if (mounted) setState(() => failed = true); }
  }

  Future<void> _read() async {
    final b = DefaultAssetBundle.of(context);
    final e = [for (final g in await loadExams(b, widget.grade)) ...g.exams].where((e) => e.id == widget.id).firstOrNull;
    if (e == null) { if (mounted) setState(() => missing = true); return; }
    if (e.pages > 0) { if (mounted) setState(() => exam = e); return; }
    final d = jsonDecode(await b.loadString(e.asset, cache: false)) as Map<String, dynamic>;
    if (!mounted) return;
    setState(() { exam = e; body = d['b'] as List; key_ = d['k'] as List? ?? const []; mine = Map<String, dynamic>.from(Progress.instance.read('work/${e.doneKey}') as Map? ?? {}); });
  }

  void _save() => Progress.instance.write('work/${exam!.doneKey}', mine);
  void pick(int i, int k) {
    if (marked) return;
    setState(() => mine['q$i'] = k); _save();
  }

  void toggleKey() => setState(() => showKey = !showKey);

  void finish() {
    final e = exam!;
    var right = 0, all = 0;
    for (final (i, b) in body.indexed) {
      if (b is List && b[0] == 'q' && (b[3] as int) >= 0) { all++; if (mine['q$i'] == b[3]) right++; }
    }
    if (all > 0) {
      final old = Progress.instance.read('mark/${e.doneKey}') as String?;
      if (old == null || int.parse(old.split('/')[0]) < right) Progress.instance.write('mark/${e.doneKey}', '$right/$all');
      setState(() => marked = true);
      Sound.sfx(right * 2 >= all ? 'yes' : 'no');
      showDialog<void>(context: context, builder: (c) => AlertDialog(
        title: Text('Đúng $right/$all câu'),
        content: Text(right == all ? 'Giỏi quá, đúng hết rồi!' : 'Xem lại các câu tô đỏ nhé. Câu đúng được tô xanh.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Xem bài làm')),
          FilledButton(onPressed: () { Navigator.pop(c); celebrate(context, e.doneKey); }, child: const Text('Xong')),
        ]));
    } else {
      celebrate(context, e.doneKey);
    }
  }

  Future<void> again() async {
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      title: const Text('Làm lại từ đầu?'), content: const Text('Các câu đã chọn và chữ đã gõ trong đề này sẽ bị xoá.'),
      actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Giữ lại')), TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Làm lại'))]));
    if (ok == true && mounted) { setState(() { mine = {}; shown.clear(); marked = showKey = false; }); _save(); }
  }

  @override
  Widget build(BuildContext context) {
    if (exam case final e? when e.pages > 0) return InkScreen(e.paper);
    final e = exam, w = MediaQuery.sizeOf(context).width, side = max(12.0, (w - 820) / 2);
    final n = body.length, extra = showKey ? key_.length : 0;
    return Scene(
      title: e?.title ?? 'Kho đề', tint: const Color(0xFFFFC98A),
      child: e == null
          ? Center(child: missing ? const Text('Không tìm thấy đề này.', style: TextStyle(fontSize: 20, color: ink))
              : failed ? BigButton('Chưa tải được, thử lại', art: 'star', onTap: () { setState(() => failed = false); _load(); }) : const CircularProgressIndicator(color: pink))
          : Column(children: [
              if (e.tracks.isNotEmpty)
                Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 8), child: e.tracks.length <= 2 ? TrackButtons(e.tracks)
                    : BigButton('Bài nghe (${e.tracks.length})', art: 'headphone', onTap: () => showTracks(context, e.title, e.tracks))),
              Expanded(child: Container(
                margin: EdgeInsets.symmetric(horizontal: side),
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: .94), borderRadius: BorderRadius.circular(22)),
                clipBehavior: Clip.antiAlias,
                child: ListView.builder(
                  key: ValueKey('exam-${e.id}-${mine.isEmpty}'), padding: const EdgeInsets.fromLTRB(14, 14, 14, 20),
                  itemCount: n + 1 + extra,
                  itemBuilder: (_, i) => i < n ? _block(body[i], 'b$i', i, w - side * 2 - 28) : i == n ? _foot(e) : _block(key_[i - n - 1], 'k$i', -1, w - side * 2 - 28),
                ),
              )),
              const SizedBox(height: 12),
            ]),
    );
  }

  Widget _foot(Exam e) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Wrap(spacing: 12, runSpacing: 14, alignment: WrapAlignment.center, children: [
          BigButton(marked ? 'Xong' : e.answers > 0 ? 'Chấm điểm' : 'Làm xong', art: 'star', onTap: marked ? () => celebrate(context, e.doneKey) : finish),
          if (key_.isNotEmpty)
            Squishy(label: 'Đáp án', radius: 22, padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10), onTap: toggleKey,
                child: Text(showKey ? 'Ẩn đáp án' : 'Đáp án (bố mẹ xem)', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: ink))),
          Squishy(label: 'Làm lại', radius: 22, padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10), onTap: again,
              child: const Text('Làm lại', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: ink))),
        ]),
      );

  static const _style = TextStyle(fontFamily: 'Andika', fontSize: 17, height: 1.5, color: Color(0xFF3F2A4C));

  Widget _block(dynamic b, String id, int i, double width) {
    if (b is String) {
      if (b.isEmpty) return const SizedBox(height: 10);
      return Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Text.rich(_rich(b, id, width), style: _style));
    }
    final l = b as List;
    return switch (l[0]) {
      'i' => Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Align(alignment: Alignment.centerLeft, child: _image(l[1] as String, min(width, 520)))),
      't' => _table(l[1] as List, id, width),
      _ => _question(l, id, i, width),
    };
  }

  Widget _image(String n, double w) => ConstrainedBox(
      constraints: BoxConstraints(maxWidth: w, maxHeight: 420),
      child: Image.asset('assets/book/g${widget.grade}/i/$n.webp', fit: BoxFit.scaleDown, errorBuilder: (_, _, _) => const SizedBox()));

  Widget _question(List q, String id, int i, double width) {
    final ops = (q[2] as List).cast<String>(), ans = q[3] as int, me = i < 0 ? null : mine['q$i'];
    final long = ops.map((o) => o.length).reduce(max), cols = long <= 14 && width > 560 ? 4 : long <= (width > 560 ? 36 : 15) ? 2 : 1;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if ((q[1] as String).isNotEmpty) Text.rich(_rich(q[1] as String, id, width, blanks: false), style: _style),
        const SizedBox(height: 4),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (k, o) in ops.indexed)
            SizedBox(width: (width - 8 * (cols - 1)) / cols - .5, child: _option(k, o, me == k, marked && ans == k, marked && me == k && ans >= 0 && ans != k, () => pick(i, k))),
        ]),
      ]),
    );
  }

  Widget _option(int k, String o, bool on, bool right, bool wrong, VoidCallback tap) => Semantics(
        button: true, selected: on,
        child: InkWell(
          key: ValueKey('op$k'), borderRadius: BorderRadius.circular(14), onTap: tap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: right ? const Color(0xFFBDF2CB) : wrong ? const Color(0xFFFFC9C9) : on ? const Color(0xFFFFD6E8) : const Color(0xFFFFF5FA),
              border: Border.all(color: on ? pink : const Color(0xFFF3D9E6), width: on ? 2 : 1.3), borderRadius: BorderRadius.circular(14)),
            child: Text.rich(TextSpan(children: [
              TextSpan(text: '${String.fromCharCode(65 + k)}. ', style: const TextStyle(fontWeight: FontWeight.w800, color: pink)), _rich(o, '', 200, blanks: false)]), style: _style.copyWith(height: 1.3)),
          ),
        ),
      );

  Widget _table(List rows, String id, double width) {
    final n = rows.map((r) => (r as List).length).reduce(max);
    // độ rộng cột theo lượng chữ dài nhất, màn hẹp thì cuộn ngang
    final need = [for (var c = 0; c < n; c++) rows.map((r) {
      final cell = c < (r as List).length ? r[c] as String : '';
      final len = cell.split('\n').map((l) => l.contains('\x06') ? 12 : l.length).fold(0, max);
      return len.clamp(3, 46) * 8.2 + 18;
    }).reduce(max)];
    final sum = need.reduce((a, b) => a + b);
    final floor = [for (final v in need) min(v, 128.0)], low = floor.reduce((a, b) => a + b);
    final cols = sum <= width ? [for (final v in need) v * width / sum]
        : low >= width ? floor : [for (final (c, v) in need.indexed) floor[c] + (width - low) * (v - floor[c]) / max(1, sum - low)];
    final t = Table(
      border: TableBorder.all(color: const Color(0xFFEBCFDD), borderRadius: BorderRadius.circular(10)),
      columnWidths: {for (final (c, v) in cols.indexed) c: FixedColumnWidth(v)},
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        for (final (r, row) in rows.indexed)
          TableRow(children: [
            for (var c = 0; c < n; c++)
              Padding(padding: const EdgeInsets.all(6), child: c < (row as List).length ? Text.rich(_rich(row[c] as String, '$id.$r.$c', cols[c] - 12), style: _style.copyWith(fontSize: 16, height: 1.35)) : const SizedBox()),
          ]),
      ],
    );
    final all = cols.reduce((a, b) => a + b);
    return Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: all > width + 1 ? SingleChildScrollView(scrollDirection: Axis.horizontal, child: SizedBox(width: all, child: t)) : t);
  }

  static final _blank = RegExp(r'_{3,}|(?:_ ){2,}_?|\.{5,}|…{2,}[.…]*|(?:\. ){4,}\.?');

  /// Chữ có kiểu; chỗ trống thành ô gõ, đáp án in sẵn thành ô che.
  InlineSpan _rich(String s, String id, double width, {bool blanks = true}) {
    final out = <InlineSpan>[];
    var b = false, u = false, it = false, hide = false, n = 0;
    final buf = StringBuffer();
    void flush() {
      if (buf.isEmpty) return;
      final t = buf.toString(); buf.clear();
      final st = TextStyle(fontWeight: b ? FontWeight.w700 : null, fontStyle: it ? FontStyle.italic : null, decoration: u ? TextDecoration.underline : null, decorationThickness: 2);
      if (hide) {
        final k = '$id/h${n++}';
        if (shown.contains(k) || id.startsWith('k') || id.isEmpty) { out.add(TextSpan(text: t, style: st.copyWith(color: const Color(0xFFD81B60)))); return; }
        out.add(WidgetSpan(alignment: PlaceholderAlignment.middle, child: GestureDetector(
          onTap: () => setState(() => shown.add(k)),
          child: Container(margin: const EdgeInsets.symmetric(horizontal: 3), padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
              decoration: BoxDecoration(color: const Color(0xFFFFE08A), borderRadius: BorderRadius.circular(9)),
              child: const Text('chạm xem', style: TextStyle(fontSize: 13, height: 1.3, fontWeight: FontWeight.w700, color: ink))))));
        return;
      }
      var at = 0;
      if (blanks && id.startsWith('b')) {
        for (final m in _blank.allMatches(t)) {
          if (m.start > at) out.add(TextSpan(text: t.substring(at, m.start), style: st));
          out.add(_field('$id/${n++}', m[0]!.length, width)); at = m.end;
        }
      }
      if (at < t.length) out.add(TextSpan(text: t.substring(at), style: st));
    }
    for (final (i, part) in s.split('\x06').indexed) {
      if (i.isOdd) { flush(); out.add(WidgetSpan(child: _image(part, width))); continue; }
      for (final c in part.split('')) {
        switch (c) {
          case '\x02': flush(); b = !b;
          case '\x03': flush(); u = !u;
          case '\x04': flush(); it = !it;
          case '\x05': flush(); hide = !hide;
          case '\t': buf.write('    ');
          default: buf.write(c);
        }
      }
    }
    flush();
    return TextSpan(children: out);
  }

  WidgetSpan _field(String k, int len, double width) {
    final w = min(width, len > 40 ? width : (len * 8.0).clamp(76.0, 200.0));
    return WidgetSpan(alignment: PlaceholderAlignment.middle, child: SizedBox(
      width: max(40, w - 4), height: 34,
      child: TextFormField(
        key: ValueKey(k), initialValue: mine[k] as String?, autocorrect: false, enableSuggestions: false,
        style: _style.copyWith(height: 1.2, color: const Color(0xFF1565C0)), maxLines: 1,
        decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 7),
            enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFFE29BBC), width: 1.5)), focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: pink, width: 2))),
        onChanged: (v) { v.isEmpty ? mine.remove(k) : mine[k] = v; _save(); },
      ),
    ));
  }
}
