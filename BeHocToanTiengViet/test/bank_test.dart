import 'dart:io';
import 'dart:math';
import 'package:be_hoc_toan_tv/data/lessons.dart';
import 'package:be_hoc_toan_tv/data/math_more.dart';
import 'package:be_hoc_toan_tv/data/model.dart';
import 'package:be_hoc_toan_tv/data/viet.dart';
import 'package:be_hoc_toan_tv/data/viet_word.dart';
import 'package:be_hoc_toan_tv/state.dart';
import 'package:flutter_test/flutter_test.dart';

/// Tính lại phép tính viết trong câu hỏi, độc lập với bộ sinh đề.
int? calc(String e) {
  final t = e.replaceAll(' cm', '').split(' ');
  if (t.length.isEven || t.any((x) => !RegExp(r'^(\d+|[+−])$').hasMatch(x))) return null;
  var v = int.parse(t[0]);
  for (var i = 1; i < t.length; i += 2) { v += (t[i] == '+' ? 1 : -1) * int.parse(t[i + 1]); }
  return v;
}

List<String> arts(Fig? f) => switch (f) { ArtFig f => [f.art], CountFig f => [f.art, ?f.art2], PosFig f => [f.first, f.second], _ => [] };

void main() {
  test('mã bài không trùng, hình có đủ', () {
    expect(lessonById.length, lessons.length);
    final need = {...stickers, ...artOf.values, for (final l in lessons) ...[l.art, for (final t in l.tips) ...arts(t.fig)]};
    expect([for (final a in need) if (!File('assets/art/$a.png').existsSync()) a], isEmpty);
    for (final s in Subject.values) {
      for (var st = 1; st <= lastStage(s); st++) { expect(lessonsOf(s).where((l) => l.stage == st), isNotEmpty, reason: '$s $st'); }
    }
  });

  test('đọc số', () {
    expect([10, 15, 20, 21, 24, 36, 55, 91].map(readNumber).toList(), ['mười', 'mười lăm', 'hai mươi', 'hai mươi mốt', 'hai mươi tư', 'ba mươi sáu', 'năm mươi lăm', 'chín mươi mốt']);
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
              expect(int.parse(q.answer), inInclusiveRange(0, 100), reason: why);
            case Kind.order:
              expect([...q.options]..sort(), [...q.order]..sort(), reason: why);
              expect(q.options.join('|'), isNot(q.order.join('|')), reason: why);
          }
          final m = RegExp(r'^(?:Điền dấu: )?(.+?) (= \?|…) ?(\d+)?$').firstMatch(q.text), v = m == null ? null : calc(m[1]!);
          if (v != null) {
            computed++;
            if (m![3] == null) { expect(q.answer, '$v', reason: why); }
            else { final b = int.parse(m[3]!); expect(q.answer, v > b ? '>' : v < b ? '<' : '=', reason: why); }
          }
          final md = RegExp(r'^(\d+) ([×:]) (\d+) = \?$').firstMatch(q.text);
          if (md != null) { final a = int.parse(md[1]!), b = int.parse(md[3]!); expect(int.parse(q.answer), md[2] == '×' ? a * b : a / b, reason: why); computed++; }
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
