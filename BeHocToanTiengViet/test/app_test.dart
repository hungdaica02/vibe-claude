import 'dart:convert';
import 'package:be_hoc_toan_tv/data/lessons.dart';
import 'package:be_hoc_toan_tv/data/model.dart';
import 'package:be_hoc_toan_tv/state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

void main() {
  setUpApp();

  test('chưa bấm đã học thì giữ bài cũ qua nhiều ngày; bấm rồi mới đổi', () async {
    final a = g.today(Subject.toan)!, b = g.today(Subject.tv)!;
    Progress.now = () => DateTime.now().add(const Duration(days: 3));
    await g.load();
    expect(g.today(Subject.toan), a); expect(g.dayNo(Subject.toan), 4);
    g.markLearned(a);
    expect(g.today(Subject.toan), isNot(a)); expect(g.dayNo(Subject.toan), 1); expect(g.today(Subject.tv), b);
    final next = g.today(Subject.toan);
    await g.load();
    expect(g.today(Subject.toan), next); expect(g.learned, [a.id]);
    g.unlearn(a);
    expect(g.today(Subject.toan), a); expect(g.learned, isEmpty);
  });

  test('không đụng dữ liệu của app tiếng Anh, dữ liệu hỏng vẫn mở được', () async {
    SharedPreferences.setMockInitialValues({'done': ['1/learn'], 'scores': '{"1":5}', Progress.storeKey: '{hỏng'});
    await g.load(); g.addStar(); await g.reset();
    final p = await SharedPreferences.getInstance();
    expect(p.getStringList('done'), ['1/learn']); expect(p.getString('scores'), '{"1":5}');
    expect(g.stars, 0); expect(g.today(Subject.toan), isNotNull);
  });

  test('học hết thì không còn bài mới', () async {
    for (final s in Subject.values) { while (g.today(s) != null) { g.markLearned(g.today(s)!); } }
    expect(g.learned.length, lessons.length);
    expect((jsonDecode((await SharedPreferences.getInstance()).getString(Progress.storeKey)!) as Map)['learned'], hasLength(lessons.length));
  });

  testWidgets('bấm Đã học rồi ôn tập theo số câu', (t) async {
    await open(t);
    final a = g.today(Subject.toan)!;
    await tap(t, find.byKey(const ValueKey('today-toan')));
    await tap(t, find.text('Đã học'));
    await tap(t, find.widgetWithText(TextButton, 'Đã học'));
    expect(g.learned, [a.id]);
    await tap(t, find.text('Về trang chủ'));
    await tap(t, find.byKey(const ValueKey('review')));
    await t.enterText(find.byType(TextField), '6'); await t.pump();
    await tap(t, find.text('Bắt đầu'));
    expect(quiz(t).items.length, 6);
    for (var i = 0; i < 6; i++) { await solve(t, wrong: i == 2); await tap(t, find.text(i == 5 ? 'Xem kết quả' : 'Tiếp tục')); }
    expect(find.text('Bé đúng ngay 5/6 câu'), findsWidgets);
    await tap(t, find.text('Xem câu sai'));
    expect(quiz(t).missed.length, 1); expect(g.stars, 2);
    expect(t.takeException(), isNull);
  });

  testWidgets('bàn phím số luôn đủ 3 cột trên máy rộng 320', (t) async {
    t.view.physicalSize = const Size(320, 640); t.view.devicePixelRatio = 1; addTearDown(t.view.reset);
    await open(t, '/practice/m-thapso');
    Offset at(String k) => t.getCenter(find.byKey(ValueKey('key-$k')));
    expect(at('3').dy, at('1').dy); expect(at('ok').dy, at('x').dy);
    expect(t.getBottomLeft(find.byKey(const ValueKey('key-ok'))).dy, lessThan(640));
  });
}
