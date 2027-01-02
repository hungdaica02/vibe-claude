import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:be_hoc_toan_tv/data/lessons.dart';
import 'package:be_hoc_toan_tv/teach.dart';
void main() => test('t', () {
  final c = <int, int>{}, out = StringBuffer();
  for (final l in lessons) {
    c.update(lessonQs(l).$1.length, (x) => x + 1, ifAbsent: () => 1);
    for (final q in bankQs(l)) { out.writeln('${l.id}|${q.key}|${q.say}|${q.why}|${q.unit}|${q.choices}'); }
    for (final b in teachLesson(l)) { out.writeln('${b.page.label}|${b.say}|${b.show}'); }
  }
  File(Platform.environment['OUT'] ?? 'build/before.txt').writeAsStringSync('$out');
  print('so vi du: $c');
});
