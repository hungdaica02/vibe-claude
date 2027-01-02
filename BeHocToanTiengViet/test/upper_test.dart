import 'dart:math';
import 'package:be_hoc_toan_tv/data/lessons.dart';
import 'package:be_hoc_toan_tv/data/model.dart';
import 'package:flutter_test/flutter_test.dart';

/// Tính lại biểu thức số (phân số, số thập phân, số âm, luỹ thừa, ngoặc, căn), độc lập với bộ sinh đề.
class Calc {
  final String s; var i = 0;
  Calc(String e) : s = e.replaceAll(' ', '').replaceAll(',', '.');
  double run() { final v = sum(); if (i != s.length) throw FormatException(s, s, i); return v; }
  bool eat(String c) { if (s.startsWith(c, i)) { i += c.length; return true; } return false; }
  double sum() { var v = prod(); while (true) { if (eat('+')) { v += prod(); } else if (eat('−')) { v -= prod(); } else { return v; } } }
  double prod() { var v = frac(); while (true) { if (eat('×')) { v *= frac(); } else if (eat(':')) { v /= frac(); } else { return v; } } }
  double frac() { var v = atom(); while (eat('/')) { v /= atom(); } return v; }
  double atom() {
    if (eat('−')) return -frac();
    if (eat('³√')) { final x = atom(); return pow(x, 1 / 3).toDouble(); }
    if (eat('√')) return sqrt(atom());
    double v;
    if (eat('(')) { v = sum(); if (!eat(')')) throw FormatException(s); }
    else if (eat('|')) { v = sum().abs(); if (!eat('|')) throw FormatException(s); }
    else { final m = RegExp(r'\d+(\.\d+)?').matchAsPrefix(s, i); if (m == null) throw FormatException(s, s, i); i = m.end; v = double.parse(m[0]!); }
    while (i < s.length && '⁰¹²³⁴⁵⁶⁷⁸⁹'.contains(s[i])) { v = pow(v, '⁰¹²³⁴⁵⁶⁷⁸⁹'.indexOf(s[i++])).toDouble(); }
    return v;
  }
}

void main() {
  test('toán lớp 3–9: tính lại đáp án, đáp án sai không trùng giá trị đúng', () {
    var n = 0; final seen = <String>{}, bad = <String>{};
    for (final l in lessons.where((l) => l.subject == Subject.toan && l.grade >= 3)) {
      for (final g in l.gens) {
        for (var k = 0; k < 400; k++) {
          final q = g(Random(k));
          final all = '${l.id}: ${q.text} → ${q.answer} ${q.options} ${q.why}';
          if (RegExp(r'−−|− −|\b1x|NaN|null|\(−-').hasMatch(all)) bad.add(all);
          if (q.kind == Kind.pick && ({...q.options}.length != q.options.length || q.options.length < 2)) bad.add('TRÙNG $all');
          final m = RegExp(r'^(?:Tính nhanh: )?(.+) = \?$').firstMatch(q.text);
          if (m == null || m[1]!.contains(RegExp(r'[a-zA-Z]'))) continue;
          final v = Calc(m[1]!).run(), why = '${l.id}: ${q.text} → ${q.answer} ${q.options}';
          if ((Calc(q.answer).run() - v).abs() > 1e-9) bad.add('SAI $why'); n++; seen.add(l.id);
          for (final o in q.options.where((o) => o != q.answer)) { if ((Calc(o).run() - v).abs() < 1e-9) bad.add('HAI ĐÁP ÁN $why'); }
        }
      }
    }
    expect(bad.length, 0, reason: bad.take(25).join('\n'));
    expect(n, greaterThan(8000)); expect(seen.length, greaterThanOrEqualTo(15));
  });

  test('phương trình, hệ phương trình: thế nghiệm vào là đúng', () {
    for (var k = 0; k < 300; k++) {
      for (final g in lessonById['m8-phuongtrinh']!.gens.take(2)) {
        final q = g(Random(k)), x = q.answer, p = RegExp(r'phương trình (.+) = (.+)\.$').firstMatch(q.text)!;
        double at(String e) => Calc(e.replaceAllMapped(RegExp(r'(\d+)x'), (m) => '${m[1]}×$x')).run();
        expect(at(p[1]!), at(p[2]!), reason: q.text);
      }
      final q = lessonById['m9-bachai']!.gens[0](Random(k)), c = RegExp(r'− (\d+)x \+ (\d+) = 0').firstMatch(q.text)!;
      bool root(String o) => o.split(' và ').every((s) { final x = Calc(s).run(); return x * x - int.parse(c[1]!) * x + int.parse(c[2]!) == 0; });
      expect(q.options.where(root).toList(), [q.answer], reason: '${q.text} ${q.options}');
    }
  });

  test('đọc kí hiệu thành lời', () {
    expect(speakable('3/4'), '3 phần 4'); expect(speakable('12 345 + 1'), '12345 cộng 1'); expect(speakable('5²'), '5 bình phương');
    expect(speakable('20 cm²'), '20 xăng ti mét vuông'); expect(speakable('x = −3'), 'x bằng âm 3'); expect(speakable('(−5) + 3'), contains('âm 5)'));
  });
}
