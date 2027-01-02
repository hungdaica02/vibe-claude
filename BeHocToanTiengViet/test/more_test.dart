import 'dart:math';
import 'package:be_hoc_toan_tv/data/lessons.dart';
import 'package:be_hoc_toan_tv/data/model.dart';
import 'package:be_hoc_toan_tv/screens/parent.dart';
import 'package:be_hoc_toan_tv/screens/teach.dart';
import 'package:be_hoc_toan_tv/state.dart';
import 'package:be_hoc_toan_tv/sync.dart';
import 'package:be_hoc_toan_tv/teach.dart' as t;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers.dart';

void main() {
  setUpApp();

  test('mã đồng bộ: gói rồi mở ra y nguyên; gõ sai một chữ là bị từ chối', () {
    for (var k = 0; k < 60; k++) {
      final r = Random(k), ids = ([...lessons]..shuffle(r)).take(r.nextInt(lessons.length + 1)).map((l) => l.id).toList();
      final today = {for (final s in Subject.values) s: k % 5 == 0 ? null : lessonsOf(s)[r.nextInt(lessonsOf(s).length)].id};
      final d = SyncData(r.nextInt(4000), {for (final s in Subject.values) s: 1 + r.nextInt(20)}, today, ids), code = syncEncode(d);
      final (back, why) = syncDecode(' ${code.toLowerCase().replaceAll('-', ' ')} ');
      expect(why, ''); expect(back!.stars, d.stars); expect(back.start, d.start); expect(back.today, d.today); expect({...back.learned}, {...ids});
      for (var i = 0; i < code.length; i++) {
        if (code[i] == '-') continue;
        final (bad, _) = syncDecode(code.replaceRange(i, i + 1, code[i] == '7' ? '8' : '7'));
        if (i < code.length - 1) expect(bad, isNull, reason: '$k $i');
      }
    }
    for (final s in ['', 'abc', '!!!', 'U' * 50]) { expect(syncDecode(s).$1, isNull); expect(syncDecode(s).$2, isNotEmpty); }
  });

  test('gộp tiến độ không làm mất bài đã học', () async {
    g.markLearned(lessonById['m-dem5']!);
    g.merge(const SyncData(9, {Subject.toan: 1, Subject.tv: 1}, {Subject.toan: 'm-dem5', Subject.tv: 'v-a'}, ['v-doc1']));
    expect(g.learned, containsAll(['m-dem5', 'v-doc1'])); expect(g.stars, 9);
    expect(g.today(Subject.tv)!.id, 'v-a'); expect(g.today(Subject.toan)!.id, isNot('m-dem5'));
    await g.load(); expect(g.learned, hasLength(2));
  });

  test('chỗ cô đếm trong lời', () {
    expect(t.countHits('Đếm nhé: một, hai, ba. Có ba quả.', 3).map((x) => x.$2), [1, 2, 3]);
    expect(t.countHits('Có ba quả và năm quả', 5), isEmpty);
    expect(t.countHits('một, hai, ba, bốn', 3), isEmpty); // nhiều hơn số hình
  });

  test('chỉ chọn câu đã thu đủ tiếng', () {
    addTearDown(() => t.recorded = null);
    final l = lessonById['m-dem5']!, q = t.bankQs(l)[1];
    t.recorded = {for (final s in [t.askSay(l, q), t.answerSay(l, q), t.whySay(l, q), 'Bé suy nghĩ rồi trả lời nhé.', 'Bé trả lời đúng không nào?']) t.clipName(s)};
    for (final (_, x) in t.voicedSet([l], 10, (_) => 1, Random(1))) { expect(t.voicedQ(l, x), isTrue); expect(t.recorded, contains(t.clipName(t.askSay(l, x)))); }
    expect(t.voicedSet([l], 10, (_) => 1, Random(1)), isNotEmpty);
    t.recorded = {}; // chưa thu câu nào: vẫn phải có câu hỏi, không được trống
    for (final l in lessons) { expect(t.voicedSet([l], 10, (_) => 1, Random(1)).length, greaterThanOrEqualTo(5), reason: l.id); }
  });

  testWidgets('chỉnh giờ chờ bé nghĩ: màn tự dạy chờ đúng bấy nhiêu, và nhớ lại sau khi mở app', (w) async {
    for (final (k, sec) in thinkTimes.indexed) {
      g.setTeaching(think: k, pace: 1); await g.load(); expect(g.think, k);
      await open(w, '/teach/m-dem5');
      final s = w.state<TeachScreenState>(find.byType(TeachScreen))..toggle();
      s.i = s.beats.indexWhere((b) => b.think); final at = s.i;
      s.toggle(); await w.pump();
      var ms = 0;
      while (s.i == at && ms < 20000) { await w.pump(const Duration(milliseconds: 100)); ms += 100; }
      expect(ms / 1000, inInclusiveRange(sec - .2, sec + 2.5), reason: '$sec');
      s.toggle(); await settle(w);
    }
  });

  testWidgets('trang phụ huynh: remote đi tới mọi nút, đổi cài đặt, nhập mã', (w) async {
    w.view.physicalSize = const Size(1920, 1080); w.view.devicePixelRatio = 1; addTearDown(w.view.reset);
    for (var i = 0; i < 4; i++) { g.record(lessonById['m-dem5']!, i == 0); }
    await open(w, '/parent');
    expect(w.takeException(), isNull);
    expect(find.text('Bài bé hay sai, nên ôn lại'), findsOneWidget);
    final seen = <String>{};
    String now() { String? s; FocusManager.instance.primaryFocus?.context?.visitAncestorElements((e) { final k = e.widget.key; if (k is ValueKey<String>) { s = k.value; return false; } return true; }); return s ?? '${FocusManager.instance.primaryFocus?.rect}'; }
    for (var k = 0; k < 16; k++) { await w.sendKeyEvent(LogicalKeyboardKey.arrowDown); await settle(w); seen.add(now()); for (var j = 0; j < 2; j++) { await w.sendKeyEvent(LogicalKeyboardKey.arrowRight); await w.pump(); seen.add(now()); } }
    expect(seen.length, greaterThanOrEqualTo(6), reason: '$seen');
    expect(w.state<ScrollableState>(find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first).position.extentAfter, lessThan(120));
    expect(w.takeException(), isNull);
    await w.drag(find.byType(ListView), const Offset(0, 5000)); await settle(w);
    await tap(w, find.byKey(const ValueKey('Giọng cô đọc-0'))); expect(g.pace, 0);
    await w.drag(find.byType(ListView), const Offset(0, -5000)); await settle(w);
    await w.enterText(find.byType(TextField), 'sai'); await tap(w, find.text('Gộp vào máy này'));
    expect(find.textContaining('Mã '), findsWidgets);
    await w.enterText(find.byType(TextField), syncEncode(const SyncData(3, {}, {}, ['v-doc1']))); await tap(w, find.text('Gộp vào máy này'));
    await tap(w, find.text('Gộp')); expect(g.learned, ['v-doc1']);
  });

  testWidgets('mở từ mã QR thì hỏi trước khi gộp', (w) async {
    await open(w, '/nhap/${syncEncode(const SyncData(3, {}, {}, ['v-doc1']))}');
    expect(g.learned, isEmpty); expect(find.text('Gộp tiến độ vào máy này?'), findsOneWidget);
    await w.tap(find.text('Thôi')); await settle(w); expect(g.learned, isEmpty);
  });

  for (final size in const [Size(320, 568), Size(390, 844), Size(740, 360), Size(1280, 720)]) {
    testWidgets('trang phụ huynh không tràn $size', (w) async {
      w.view.physicalSize = size; w.view.devicePixelRatio = 1; addTearDown(w.view.reset);
      for (var i = 0; i < 4; i++) { g.record(lessonById['m-dem5']!, false); }
      await open(w, '/parent');
      await w.drag(find.descendant(of: find.byType(ParentScreen), matching: find.byType(ListView)), const Offset(0, -900)); await settle(w);
      expect(w.takeException(), isNull);
    });
  }
}
