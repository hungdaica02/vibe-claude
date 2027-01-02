import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:be_hoc_toan_tv/data/bank_seeds.dart';
import 'package:be_hoc_toan_tv/data/lessons.dart';
import 'package:be_hoc_toan_tv/data/model.dart';
import 'package:be_hoc_toan_tv/teach.dart';

/// Đổi nội dung bài thì chạy: flutter test test/seeds_test.dart --dart-define=WRITE=1
void main() {
  test('công thức kho câu khớp với nội dung bài', () {
    final want = {for (final l in lessons) l.id: makeSeeds(l)};
    if (const bool.hasEnvironment('WRITE')) {
      File('lib/data/bank_seeds.dart').writeAsStringSync('// Tạo tự động bởi test/seeds_test.dart, đừng sửa tay.\nconst bankSeeds = <String, List<int>>{\n${[for (final e in want.entries) "  '${e.key}': [${e.value.join(',')}],\n"].join()}};\n');
      return;
    }
    expect(bankSeeds, want);
  });

  test('mở bảng và mở bài nhanh, không phải chọn lại kho câu', () {
    final w = Stopwatch()..start();
    for (final l in lessons) { tipsHeard(l); }
    expect(w.elapsedMilliseconds, lessThan(1500));
    w.reset();
    for (final l in lessonsOf(Subject.tv)) { teachLesson(l); }
    expect(w.elapsedMilliseconds, lessThan(4000));
  });
}
