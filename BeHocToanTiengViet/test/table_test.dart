import 'package:be_hoc_toan_tv/data/lessons.dart';
import 'package:be_hoc_toan_tv/data/model.dart';
import 'package:be_hoc_toan_tv/screens/lesson.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers.dart';

void main() {
  setUpApp();
  TextStyle style(WidgetTester w, String id) => w.widget<Text>(find.descendant(of: find.byKey(ValueKey('cell-$id')), matching: find.text(lessonById[id]!.title))).style!;

  testWidgets('bảng theo lớp: đủ bài, đã học thì đậm, chưa học thì mờ, chọn ô mở bài', (w) async {
    w.view.physicalSize = const Size(1000, 2400); w.view.devicePixelRatio = 1; addTearDown(w.view.reset);
    g.markLearned(lessonById['m-dem5']!);
    await open(w, '/path/toan');
    expect(style(w, 'm-dem5').fontWeight, FontWeight.w800); expect(style(w, 'm-dem10').fontWeight, FontWeight.w500);
    for (var k = 1; k <= 9; k++) {
      await tap(w, find.byKey(ValueKey('grade-$k')));
      for (final s in Subject.values) {
        await tap(w, find.byKey(ValueKey('tab-${s.name}')));
        for (final l in lessons.where((l) => l.subject == s)) { expect(find.byKey(ValueKey('cell-${l.id}')), l.grade == k ? findsOneWidget : findsNothing, reason: l.id); }
      }
    }
    expect(find.text('Ngữ văn'), findsOneWidget);
    await tap(w, find.text('Học lớp 9 từ hôm nay')); await tap(w, find.text('Chọn lớp 9'));
    expect(g.today(Subject.tv)!.grade, 9); expect(g.today(Subject.toan)!.grade, 1); expect(g.learned, ['m-dem5']);
    await tap(w, find.byKey(const ValueKey('cell-v9-danloi')));
    expect(w.widget<LessonScreen>(find.byType(LessonScreen)).lesson.id, 'v9-danloi');
  });

  testWidgets('học lại: bài thành bài hôm nay', (w) async {
    g.markLearned(lessonById['m-dem5']!);
    await open(w, '/lesson/m-dem5');
    await tap(w, find.text('Học lại')); await tap(w, find.widgetWithText(TextButton, 'Học lại'));
    expect(g.learned, isEmpty); expect(g.today(Subject.toan)!.id, 'm-dem5');
  });

  testWidgets('remote: từ trang chính đi vào bảng, chọn lớp và mở một bài', (w) async {
    w.view.physicalSize = const Size(1920, 1080); w.view.devicePixelRatio = 1; addTearDown(w.view.reset);
    await open(w, '/path/toan');
    String? at() { String? s; FocusManager.instance.primaryFocus?.context?.visitAncestorElements((e) { final k = e.widget.key; if (k is ValueKey<String>) { s = k.value; return false; } return true; }); return s; }
    Future<void> key(LogicalKeyboardKey k) async { await w.sendKeyEvent(k); await settle(w); }
    expect(at(), 'grade-1'); // vào màn là đứng sẵn ở hàng chọn lớp
    for (var i = 0; i < 9 && at() != 'grade-5'; i++) { await key(int.parse(at()!.split('-')[1]) < 5 ? LogicalKeyboardKey.arrowRight : LogicalKeyboardKey.arrowLeft); }
    await key(LogicalKeyboardKey.enter);
    for (var i = 0; i < 6 && !(at() ?? '').startsWith('cell'); i++) { await key(LogicalKeyboardKey.arrowDown); }
    final cell = at()!; expect(cell, startsWith('cell-m5-'));
    await key(LogicalKeyboardKey.arrowRight); expect(at(), isNot(cell)); expect(at(), startsWith('cell-'));
    await key(LogicalKeyboardKey.enter); expect(find.byType(LessonScreen), findsOneWidget);
  });

  for (final size in const [Size(320, 568), Size(390, 844), Size(740, 360), Size(820, 1180), Size(1280, 720)]) {
    testWidgets('bảng không tràn, chữ không bị cắt: $size', (w) async {
      w.view.physicalSize = size; w.view.devicePixelRatio = 1; addTearDown(w.view.reset);
      await open(w, '/path/toan');
      for (var k = 1; k <= 9; k++) {
        for (final s in Subject.values) {
          await w.drag(find.byType(ListView), const Offset(0, 9000)); await w.pump(const Duration(seconds: 1));
          await tap(w, find.byKey(ValueKey('grade-$k'))); await tap(w, find.byKey(ValueKey('tab-${s.name}')));
          expect(w.takeException(), isNull);
          for (final e in find.byType(RichText).evaluate()) { final p = (e.widget as RichText), r = e.renderObject as dynamic; if (p.maxLines == 3) expect(r.didExceedMaxLines, isFalse, reason: p.text.toPlainText()); }
        }
      }
    });
  }
}
