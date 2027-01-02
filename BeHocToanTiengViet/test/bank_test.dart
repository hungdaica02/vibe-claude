import 'dart:io';
import 'dart:math';
import 'package:be_hoc_toan_tv/data/lessons.dart';
import 'package:be_hoc_toan_tv/data/math.dart';
import 'package:be_hoc_toan_tv/data/math_book.dart';
import 'package:be_hoc_toan_tv/data/math_more.dart';
import 'package:be_hoc_toan_tv/data/model.dart';
import 'package:be_hoc_toan_tv/data/viet.dart';
import 'package:be_hoc_toan_tv/data/viet_word.dart';
import 'package:be_hoc_toan_tv/state.dart';
import 'package:flutter_test/flutter_test.dart';

/// Tính lại phép tính viết trong câu hỏi, độc lập với bộ sinh đề.
int? calc(String e) {
  final t = e.replaceAll(RegExp(r' (cm|dm)'), '').replaceAllMapped(RegExp(r'(?<=\d) (?=\d{3}(?!\d))'), (_) => '').split(' ');
  if (t.length.isEven || t.any((x) => !RegExp(r'^(\d+|[+−])$').hasMatch(x))) return null;
  var v = int.parse(t[0]);
  for (var i = 1; i < t.length; i += 2) { v += (t[i] == '+' ? 1 : -1) * int.parse(t[i + 1]); }
  return v;
}

List<String> arts(Fig? f) => switch (f) { ArtFig f => [f.art], CountFig f => [f.art, ?f.art2], PosFig f => [f.first, f.second], PictoFig f => [for (final x in f.rows) x.$1], _ => [] };

double area(List<(double, double)> p) { var s = 0.0; for (var i = 0; i < p.length; i++) { final a = p[i], b = p[(i + 1) % p.length]; s += a.$1 * b.$2 - b.$1 * a.$2; } return s.abs() / 2; }
/// Bao lồi, bỏ các điểm nằm giữa cạnh.
List<(double, double)> hull(List<(double, double)> pts) {
  final p = pts.toSet().toList()..sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2));
  List<(double, double)> half(Iterable<(double, double)> l) { final h = <(double, double)>[]; for (final c in l) { while (h.length > 1 && (h.last.$1 - h[h.length - 2].$1) * (c.$2 - h.last.$2) - (h.last.$2 - h[h.length - 2].$2) * (c.$1 - h.last.$1) <= 1e-6) { h.removeLast(); } h.add(c); } return h..removeLast(); }
  return [...half(p), ...half(p.reversed)];
}

void main() {
  test('mã bài không trùng, hình có đủ', () {
    expect(lessonById.length, lessons.length);
    final need = {...stickers, ...artOf.values, for (final l in lessons) ...[l.art, for (final t in l.tips) ...arts(t.fig)]};
    expect([for (final a in need) if (!File('assets/art/$a.png').existsSync()) a], isEmpty);
    for (final s in Subject.values) {
      for (var g = 1; g <= 9; g++) { expect(lessonsOf(s).where((l) => l.grade == g).length, greaterThanOrEqualTo(6), reason: '$s lớp $g'); expect(gradeOf(firstStage(g)), g); }
    }
  });

  test('đọc số', () {
    expect([10, 15, 20, 21, 24, 36, 55, 91].map(readNumber).toList(), ['mười', 'mười lăm', 'hai mươi', 'hai mươi mốt', 'hai mươi tư', 'ba mươi sáu', 'năm mươi lăm', 'chín mươi mốt']);
  });

  test('đọc số có ba chữ số', () {
    expect([704, 805, 541, 320, 900, 415].map(readNumber3).toList(), ['bảy trăm linh tư', 'tám trăm linh năm', 'năm trăm bốn mươi mốt', 'ba trăm hai mươi', 'chín trăm', 'bốn trăm mười lăm']);
  });

  test('đếm hình ghép và xem lịch: tính lại bằng cách khác', () {
    final l = lessonById['m-demhinh']!, c = lessonById['m-tolich']!; var shapes = 0, dates = 0;
    for (var i = 0; i < 300; i++) {
      for (final g in l.gens) {
        final q = g(Random(i)), f = q.fig;
        if (f is! LinesFig || f.id.length == 4 && f.id.startsWith('half')) continue;
        // Gộp thử mọi nhóm mảnh: nhóm là tam giác/hình chữ nhật/hình vuông khi diện tích bao lồi bằng tổng diện tích và đúng số góc.
        final want = q.text.contains('tam giác') ? 3 : 4, square = q.text.contains('hình vuông'); var n = 0;
        for (var m = 1; m < 1 << f.polys.length; m++) {
          final ps = [for (var k = 0; k < f.polys.length; k++) if (m >> k & 1 == 1) f.polys[k]], h = hull([for (final p in ps) ...p]);
          if (h.length != want || (area(h) - ps.fold(0.0, (a, p) => a + area(p))).abs() > .5) continue;
          if (square) { double d(int i) { final a = h[i], b = h[(i + 1) % 4]; return sqrt(pow(a.$1 - b.$1, 2) + pow(a.$2 - b.$2, 2)); } if ((d(0) - d(1)).abs() > .5) continue; }
          n++;
        }
        expect(q.answer, '$n', reason: f.id); shapes++;
      }
      for (final g in c.gens) {
        final q = g(Random(i)), f = q.fig as CalFig;
        final first = DateTime.utc(2024, 1, 1 + f.start); // 1/1/2024 là thứ Hai
        int wd(int d) => first.add(Duration(days: d - 1)).weekday - 1;
        final a = RegExp(r'^Ngày (\d+) là').firstMatch(q.text), b = RegExp(r'^(.+) đầu tiên').firstMatch(q.text), e = RegExp(r'có mấy ngày (.+)\?').firstMatch(q.text);
        if (a != null) { expect(q.answer, days[wd(int.parse(a[1]!))]); dates++; }
        if (b != null) { expect(days[wd(int.parse(q.answer))], b[1]); expect(int.parse(q.answer), inInclusiveRange(1, 7)); dates++; }
        if (e != null) { expect(int.parse(q.answer), [for (var d = 1; d <= f.days; d++) if (days[wd(d)].toLowerCase() == e[1]!.toLowerCase()) d].length); dates++; }
      }
    }
    expect(shapes, greaterThan(900)); expect(dates, 900);
  });

  test('tách tiếng', () {
    String f(String w) { final s = Syl.of(w); return '${s.onset}|${s.rhyme}|${s.tone}'; }
    expect([f('nghé'), f('giường'), f('quà'), f('ong'), f('khoẻ'), f('chuối')], ['ngh|e|2', 'gi|ương|1', 'qu|a|1', '|ong|0', 'kh|oe|3', 'ch|uôi|2']);
  });

  test('mọi câu hỏi hợp lệ, phép tính đúng', () {
    var total = 0, computed = 0;
    final report = <String>[], samples = <String>[];
    for (final l in lessons) {
      final keys = <String>{};
      for (final (gi, g) in l.gens.indexed) {
        for (var i = 0; i < 700; i++) {
          final q = g(Random(i * 7 + gi)), why = '${l.id}/$gi: ${q.text} → ${q.answer} ${q.options}';
          if (i < 3) samples.add(why);
          if (!keys.add(q.key)) continue;
          expect(q.why, isNotEmpty, reason: why);
          for (final a in arts(q.fig)) { expect(File('assets/art/$a.png').existsSync(), isTrue, reason: a); }
          switch (q.kind) {
            case Kind.pick:
              expect(q.options.length, greaterThanOrEqualTo(2), reason: why);
              expect(q.options.toSet().length, q.options.length, reason: why);
              expect(q.options, contains(q.answer), reason: why);
            case Kind.number:
              expect(int.parse(q.answer), inInclusiveRange(0, l.grade < 3 ? 999 : 99999), reason: why);
            case Kind.order:
              expect([...q.options]..sort(), [...q.order]..sort(), reason: why);
              expect(q.options.join('|'), isNot(q.order.join('|')), reason: why);
          }
          final m = RegExp(r'^(?:Điền dấu: )?(.+?) (= \?|…) ?(\d+)?$').firstMatch(q.text), v = m == null ? null : calc(m[1]!);
          if (v != null) {
            computed++;
            if (m![3] == null) { expect(q.answer.replaceAll(' ', '').replaceAll('−', '-'), '$v', reason: why); }
            else { final b = int.parse(m[3]!); expect(q.answer, v > b ? '>' : v < b ? '<' : '=', reason: why); }
          }
          final md = RegExp(r'^(\d+) ([×:]) (\d+) = \?$').firstMatch(q.text);
          if (md != null && !q.answer.contains(',')) { final a = int.parse(md[1]!), b = int.parse(md[3]!); expect(int.parse(q.answer.replaceAll(' ', '').replaceAll('−', '-')), md[2] == '×' ? a * b : a / b, reason: why); computed++; }
          final gap = RegExp(r'^(\d+|\?) ([×:]) (\d+|\?) = (\d+)$').firstMatch(q.text);
          if (gap != null) { int at(int i) => int.parse(gap[i] == '?' ? q.answer : gap[i]!); expect(gap[2] == '×' ? at(1) * at(3) : at(1) / at(3), at(4), reason: why); computed++; }
          final train = RegExp(r'^Bắt đầu từ (\d+), (.+)\. Được số nào').firstMatch(q.text);
          if (train != null) { var v = int.parse(train[1]!); for (final x in RegExp(r'(cộng|trừ) (\d+)').allMatches(train[2]!)) { v += (x[1] == 'cộng' ? 1 : -1) * int.parse(x[2]!); } expect(q.answer, '$v', reason: why); computed++; }
          final best = RegExp(r'^Phép tính nào có kết quả (lớn|bé) nhất').firstMatch(q.text);
          if (best != null) { final v = [for (final o in q.options) calc(o)!]; expect(v.toSet().length, v.length, reason: why); expect(calc(q.answer), v.reduce(best[1] == 'lớn' ? max : min), reason: why); computed++; }
          if (q.text.contains('số tròn chục?') && q.kind == Kind.pick) { expect([for (final o in q.options) if (calc(o)! % 10 == 0) o], [q.answer], reason: why); computed++; }
          final two = RegExp(r'^Điền dấu: (.+) … (\d+ [+−] \d+)$').firstMatch(q.text);
          if (two != null) { final d = calc(two[1]!)! - calc(two[2]!)!; expect(q.answer, d > 0 ? '>' : d < 0 ? '<' : '=', reason: why); computed++; }
          final tf = RegExp(r'^(.+) = (\d+)\. Đúng hay sai\?$').firstMatch(q.text);
          if (tf != null) { expect(q.answer, calc(tf[1]!) == int.parse(tf[2]!) ? 'Đúng' : 'Sai', reason: why); computed++; }
          final op = RegExp(r'^Điền dấu \+ hay −: (\d+) … (\d+) = (\d+)$').firstMatch(q.text);
          if (op != null) { expect(calc('${op[1]} ${q.answer} ${op[2]}'), int.parse(op[3]!), reason: why); computed++; }
          if (q.text.contains('?') && RegExp(r'^[\d?] *[+−]|^\d+ [+−] \?').hasMatch(q.text) && q.text.contains('= ') && !q.text.endsWith('?')) {
            final p = q.text.replaceFirst('?', q.answer).split(' = '); expect(calc(p[0]), int.parse(p[1]), reason: why); computed++;
          }
        }
      }
      expect(keys.length, greaterThanOrEqualTo(8), reason: l.id);
      total += keys.length;
      report.add('${l.id}:${keys.length}');
    }
    File('build/samples.txt')..createSync(recursive: true)..writeAsStringSync(samples.join('\n'));
    // ignore: avoid_print
    print('${lessons.length} bài, $total câu khác nhau, $computed phép tính đã tính lại\n${report.join(' ')}');
    expect(computed, greaterThan(500));
  });

  test('câu âm vần chỉ có một đáp án đúng', () {
    for (final l in vietLessons) {
      for (final g in l.gens) {
        for (var i = 0; i < 400; i++) {
          final q = g(Random(i));
          final m = RegExp(r'^Tiếng nào (có vần|bắt đầu bằng âm|có chữ) “(.+)”\?$').firstMatch(q.text);
          if (m == null) continue;
          bool fits(String w) => switch (m[1]) { 'có vần' => Syl.of(w).rhyme == m[2], 'có chữ' => stripTone(w).$1.contains(m[2]!), _ => Syl.of(w).onset == m[2] };
          expect(q.options.where(fits).toList(), [q.answer], reason: '${q.text} ${q.options}');
        }
      }
    }
  });

  test('bài mới luôn ở chặng thấp nhất, ngẫu nhiên, không lặp', () {
    for (final s in Subject.values) {
      final done = <String>{}; var stage = 1;
      while (true) {
        final l = pickNext(s, done, 1, Random(done.length));
        if (l == null) break;
        expect(l.stage, greaterThanOrEqualTo(stage)); stage = l.stage;
        expect(done.add(l.id), isTrue);
      }
      expect(done.length, lessonsOf(s).length);
      expect({for (var i = 0; i < 40; i++) pickNext(s, {}, 1, Random(i))!.id}.length, greaterThan(1));
      expect(pickNext(s, {}, 5, Random(1))!.stage, 5);
    }
  });

  test('đề ôn đủ số câu, chỉ lấy từ bài đã học, không trùng, dễ trước khó sau', () {
    for (final n in [1, 5, 10, 50]) {
      final ls = [lessonById['m-dem10']!, lessonById['m-cong10']!, lessonById['v-an']!, lessonById['v-b']!];
      final set = reviewSet(ls, n, (_) => 1, Random(n));
      expect(set.length, n);
      expect(set.every((x) => ls.contains(x.lesson)), isTrue);
      expect(set.map((x) => x.q.key).toSet().length, n);
      if (n >= 4) expect(set.map((x) => x.lesson).toSet().length, 4);
      for (var i = 1; i < n; i++) { expect(set[i].lesson.stage, greaterThanOrEqualTo(set[i - 1].lesson.stage)); }
    }
    expect(reviewSet([lessonById['m-lich']!], 50, (_) => 1, Random(1)).length, 50);
    for (final l in lessons) { expect(practiceSet(l, 10, Random(3)).length, greaterThanOrEqualTo(8), reason: l.id); }
  });
}
