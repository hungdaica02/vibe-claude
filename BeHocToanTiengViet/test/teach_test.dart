import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:be_hoc_toan_tv/data/lessons.dart';
import 'package:be_hoc_toan_tv/data/model.dart';
import 'package:be_hoc_toan_tv/data/teach_talk.dart';
import 'package:be_hoc_toan_tv/screens/teach.dart';
import 'package:be_hoc_toan_tv/teach.dart' as t;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers.dart';

TeachScreenState teach(WidgetTester w) => w.state(find.byType(TeachScreen));

void main() {
  setUpApp();

  test('kịch bản đủ lời cho mọi thẻ; ghi danh sách lời cần thu', () {
    expect(teachTalk.keys.where((k) => !lessonById.containsKey(k)), isEmpty);
    final say = <String, String>{}, upper = <String, String>{}, report = StringBuffer(); // tên file -> lời
    for (final l in lessons) {
      final auto = l.tips.every((x) => x.fig is StoryFig || x.text.split(' – ').length == 2 && l.id.startsWith('v-'));
      if ((l.talk ?? teachTalk[l.id]) == null) { expect(auto, isTrue, reason: 'thiếu lời giảng ${l.id}'); } else { expect((l.talk ?? teachTalk[l.id])!.length, l.tips.length, reason: l.id); }
      expect(t.sampleQs(l).length, greaterThanOrEqualTo(3), reason: l.id);
      report.writeln('## ${l.id}');
      for (final b in t.teachLesson(l)) {
        expect(b.say.trim(), isNotEmpty, reason: l.id);
        report.writeln('${b.answer ? '=' : ' '} ${b.say}');
        final core = b.page.part != t.Part.ask || t.sampleQs(l).contains(b.page.q);
        (l.grade < 3 && core ? say : upper)[t.clipName(b.say)] = b.say;
      }
    }
    report.writeln('## KHO'); for (final l in lessons) { for (final q in t.bankQs(l)) { report.writeln('${l.id} | ${t.askSay(l, q)} | ${t.answerSay(l, q)} | ${t.whySay(l, q)}'); } }
    for (final s in [...t.exampleSay, ...t.quizSay, t.teachNext, t.teachEnd, ...t.reviewHello, t.reviewHalf, t.reviewEnd]) { say[t.clipName(s)] = s; }
    // Lớp 3 trở lên đang thu dần: bài chưa có tiếng thì app hiện chữ và chờ đủ lâu để đọc.
    final must = say.keys.toSet();
    // Bài âm, vần lớp 1 chỉ dùng giọng chuẩn nên thu trước; các bài khác có giọng tạm (tool/make_standin.py).
    final sounds = {for (final l in lessons) if (t.onlyBestVoice(l)) for (final q in t.bankQs(l)) for (final s in [t.askSay(l, q), t.answerSay(l, q), if (q.why.isNotEmpty) t.whySay(l, q)]) t.clipName(s): s}..removeWhere((k, _) => must.contains(k));
    sounds.forEach((k, v) => say[k] = v);
    upper.forEach((k, v) => say.putIfAbsent(k, () => v));
    final early = [...lessons]..sort((a, b) => a.stage - b.stage);
    // Kho câu thêm: xếp để thu trọn từng câu, mỗi bài một câu rồi mới quay vòng. Câu chưa thu xong thì app không dùng.
    for (var k = 0; k < 40; k++) { for (final l in early) { final b = t.bankQs(l); if (k < b.length) { for (final s in [t.askSay(l, b[k]), t.answerSay(l, b[k]), if (b[k].why.isNotEmpty) t.whySay(l, b[k])]) { say[t.clipName(s)] = s; } } } }
    for (final s in t.allSay()) { say[t.clipName(s)] = s; }
    // Khác lời thì khác tên file.
    expect(say.length, t.allSay().length);
    File('build/teach.txt')..createSync(recursive: true)..writeAsStringSync('$report');
    File('build/voice.json').writeAsStringSync(jsonEncode(say));
    File('build/voice_best.json').writeAsStringSync(jsonEncode(sounds.keys.toList()));
    // Đã thu tiếng thì phải đủ.
    final dir = Directory('web_app/voice');
    if (dir.existsSync()) {
      final have = {for (final f in dir.listSync()) f.uri.pathSegments.last.replaceAll('.mp3', '')};
      expect(must.difference(have), isEmpty, reason: 'chạy python tool/make_voice.py');
      final marks = (jsonDecode(File('web_app/voice/times.json').readAsStringSync()) as Map).keys.toSet();
      expect(marks.difference(have), isEmpty); expect(must.difference(marks), isEmpty);
      for (final e in (jsonDecode(File('web_app/voice/times.json').readAsStringSync()) as Map).entries) { if (say[e.key] != null) expect((e.value as List).length, say[e.key]!.trim().split(RegExp(r'\s+')).length, reason: say[e.key]); }
    }
  });

  testWidgets('bấm một lần là dạy hết hai bài, không cần bấm thêm', (w) async {
    w.view.physicalSize = const Size(1920, 1080); w.view.devicePixelRatio = 1; addTearDown(w.view.reset);
    await open(w);
    await w.sendKeyEvent(LogicalKeyboardKey.enter); // nút "Tự dạy" được chọn sẵn
    await settle(w);
    final want = {...teach(w).beats.map((b) => b.page)}, seen = <t.Page>{};
    for (var n = 0; n < 4000 && !teach(w).ended; n++) { seen.add(teach(w).beats[teach(w).i].page); await w.pump(const Duration(milliseconds: 500)); expect(w.takeException(), isNull); }
    seen.add(teach(w).beats[teach(w).i].page); // trang cuối trôi qua ngay trước khi kết thúc
    expect(teach(w).ended, isTrue); expect(seen.length, want.length);
    expect({for (final p in seen) p.lesson.subject}, {...Subject.values});
    expect(g.learned, isEmpty); // không tự đánh dấu đã học
    await settle(w);
    await w.sendKeyEvent(LogicalKeyboardKey.enter); // "Về trang chính" được chọn sẵn
    await settle(w);
    expect(find.byType(TeachScreen), findsNothing);
  });

  test('tự ôn tập: đúng số câu, không trùng, chỉ bài đã học, câu nào cũng có tiếng', () {
    final voice = t.allSay();
    for (var k = 0; k < 400; k++) {
      final r = Random(k), learned = ([...lessons]..shuffle(r)).take(1 + r.nextInt(k.isEven ? 6 : 40)).toList(), n = 1 + r.nextInt(50);
      final beats = t.teachReview(learned, n, (l) => 1 + l.stage % 3, r), pages = {for (final b in beats) if (b.page.part == t.Part.ask) b.page}.toList();
      final most = [for (final l in learned) t.bankQs(l).length].fold(0, (a, b) => a + b);
      expect(pages.length, min(n, most));
      expect({for (final p in pages) '${p.lesson.id}|${p.q!.key}'}.length, pages.length);
      expect({for (final p in pages) p.lesson}.length, min(n, learned.length)); // trải đều các bài
      expect(pages.every((p) => learned.contains(p.lesson)), isTrue);
      for (var i = 1; i < pages.length; i++) { expect(pages[i].lesson.stage, greaterThanOrEqualTo(pages[i - 1].lesson.stage)); }
      expect(beats.where((b) => !voice.contains(b.say)).map((b) => b.say), isEmpty);
      for (final p in pages) { expect(beats.where((b) => identical(b.page, p) && b.think).length, 1); expect(beats.any((b) => identical(b.page, p) && b.answer), isTrue); }
    }
    expect(t.teachReview([], 10, (_) => 1, Random(1)), isEmpty);
  });

  testWidgets('tự ôn tập từ trang chính: remote bấm một lần là chạy hết', (w) async {
    w.view.physicalSize = const Size(1920, 1080); w.view.devicePixelRatio = 1; addTearDown(w.view.reset);
    await open(w);
    expect(find.byKey(const ValueKey('selfreview')), findsNothing); // chưa học bài nào
    for (final id in ['m-dem5', 'v-a', 'v-doc1']) { g.markLearned(lessonById[id]!); }
    await settle(w);
    for (var k = 0; k < 2; k++) { await w.sendKeyEvent(LogicalKeyboardKey.arrowDown); await settle(w); }
    final stats = g.stars;
    await w.sendKeyEvent(LogicalKeyboardKey.enter); await settle(w);
    expect(teach(w).reviewing, isTrue);
    for (var n = 0; n < 2000 && !teach(w).ended; n++) { await w.pump(const Duration(milliseconds: 500)); expect(w.takeException(), isNull); }
    expect(teach(w).ended, isTrue); await settle(w);
    expect(find.text('Đã học'), findsNothing); expect(g.stars, stats);
    await tap(w, find.text('Ôn câu khác'));
    expect(teach(w).ended, isFalse);
    teach(w).toggle(); await settle(w);
  });

  testWidgets('OK để dừng và học tiếp, trái phải để đổi trang', (w) async {
    await open(w, '/teach/m-dem5');
    await w.sendKeyEvent(LogicalKeyboardKey.enter); await settle(w);
    final at = teach(w).i;
    await w.pump(const Duration(seconds: 30));
    expect(teach(w).playing, isFalse); expect(teach(w).i, at);
    await w.sendKeyEvent(LogicalKeyboardKey.enter); await w.pump(const Duration(seconds: 4)); await settle(w);
    expect(teach(w).i, greaterThan(at));
    await w.sendKeyEvent(LogicalKeyboardKey.arrowRight); await w.pump();
    final p = teach(w).beats[teach(w).i].page;
    await w.sendKeyEvent(LogicalKeyboardKey.arrowRight); await w.pump();
    expect(identical(teach(w).beats[teach(w).i].page, p), isFalse);
    await w.sendKeyEvent(LogicalKeyboardKey.arrowLeft); await w.pump();
    expect(identical(teach(w).beats[teach(w).i].page, p), isTrue);
    teach(w).toggle(); await settle(w);
  });

  testWidgets('Đã học có ngay từ đầu: remote bấm lên rồi OK, sang bài kế, hết bài thì kết thúc', (w) async {
    w.view.physicalSize = const Size(1920, 1080); w.view.devicePixelRatio = 1; addTearDown(w.view.reset);
    await open(w, '/teach');
    Future<void> key(LogicalKeyboardKey k) async { await w.sendKeyEvent(k); await settle(w); }
    final first = teach(w).beats.first.page.lesson, last = teach(w).beats.last.page.lesson;
    expect(first.id, isNot(last.id)); expect(find.text('Đã học'), findsOneWidget);
    await key(LogicalKeyboardKey.arrowUp); await key(LogicalKeyboardKey.arrowDown); await key(LogicalKeyboardKey.enter);
    expect(teach(w).playing, isFalse); expect(g.learned, isEmpty); // xuống là về lại bài, OK chỉ tạm dừng
    await key(LogicalKeyboardKey.arrowUp); await key(LogicalKeyboardKey.enter);
    expect(g.learned, [first.id]); expect(teach(w).playing, isTrue); expect(teach(w).ended, isFalse);
    expect(teach(w).beats[teach(w).i].page.lesson.id, last.id);
    await key(LogicalKeyboardKey.arrowUp); await key(LogicalKeyboardKey.enter);
    expect(g.learned, [first.id, last.id]); expect(teach(w).ended, isTrue); expect(find.text('Đã học'), findsNothing);
    await key(LogicalKeyboardKey.enter); expect(find.byType(TeachScreen), findsNothing); // "Về trang chính" được chọn sẵn
  });

  testWidgets('chọn bài: từ trang chính vào bảng, mở bài, tự dạy, rồi đổi bài khi đang dạy', (w) async {
    w.view.physicalSize = const Size(1920, 1080); w.view.devicePixelRatio = 1; addTearDown(w.view.reset);
    await open(w);
    Future<void> key(LogicalKeyboardKey k) async { await w.sendKeyEvent(k); await settle(w); }
    await key(LogicalKeyboardKey.arrowRight); await key(LogicalKeyboardKey.enter);
    expect(find.byKey(const ValueKey('grade-1')), findsOneWidget); expect(find.byType(TeachScreen), findsNothing);
    await tap(w, find.byKey(const ValueKey('grade-5')));
    final id = lessons.firstWhere((l) => l.grade == 5 && l.subject == Subject.toan).id;
    await tap(w, find.byKey(ValueKey('cell-$id'))); await key(LogicalKeyboardKey.enter); // nút Tự dạy được chọn sẵn
    expect(teach(w).beats.first.page.lesson.id, id); expect(teach(w).playing, isTrue);
    await key(LogicalKeyboardKey.arrowUp); await key(LogicalKeyboardKey.arrowRight); await key(LogicalKeyboardKey.enter);
    expect(find.byType(TeachScreen), findsNothing); expect(find.byKey(ValueKey('cell-$id')), findsOneWidget); // về đúng bảng cũ, lớp cũ
    await open(w, '/teach'); await tap(w, find.byKey(const ValueKey('teach-pick')));
    expect(find.byType(TeachScreen), findsNothing); expect(find.byKey(const ValueKey('grade-1')), findsOneWidget);
    await w.pump(const Duration(seconds: 30)); expect(w.takeException(), isNull);
  });

  testWidgets('remote: mũi tên đi được tới mọi nút ở trang chính', (w) async {
    w.view.physicalSize = const Size(1280, 720); w.view.devicePixelRatio = 1; addTearDown(w.view.reset);
    await open(w);
    await w.sendKeyEvent(LogicalKeyboardKey.arrowDown); await settle(w);
    await w.sendKeyEvent(LogicalKeyboardKey.enter); await settle(w);
    expect(find.byType(TeachScreen), findsNothing); expect(find.text('Luyện tập'), findsOneWidget);
  });
}
