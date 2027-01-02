import 'dart:convert';
import 'dart:io';
import 'package:be_hoc_toan_tv/data/lessons.dart';
import 'package:be_hoc_toan_tv/data/model.dart';
import 'package:be_hoc_toan_tv/data/teach_talk.dart';
import 'package:be_hoc_toan_tv/screens/teach.dart';
import 'package:be_hoc_toan_tv/teach.dart' as t;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers.dart';

TeachScreenState teach(WidgetTester w) => w.state(find.byType(TeachScreen));

void main() {
  setUpApp();

  test('kịch bản đủ lời cho mọi thẻ; ghi danh sách lời cần thu', () {
    expect(teachTalk.keys.where((k) => !lessonById.containsKey(k)), isEmpty);
    final say = <String, String>{}, report = StringBuffer(); // tên file -> lời
    for (final l in lessons) {
      final auto = l.tips.every((x) => x.fig is StoryFig || x.text.split(' – ').length == 2 && l.id.startsWith('v-'));
      if (teachTalk[l.id] == null) { expect(auto, isTrue, reason: 'thiếu lời giảng ${l.id}'); } else { expect(teachTalk[l.id]!.length, l.tips.length, reason: l.id); }
      expect(t.sampleQs(l).length, greaterThanOrEqualTo(3), reason: l.id);
      report.writeln('## ${l.id}');
      for (final b in t.teachLesson(l)) {
        expect(b.say.trim(), isNotEmpty, reason: l.id);
        report.writeln('${b.answer ? '=' : ' '} ${b.say}');
        say[t.clipName(b.say)] = b.say;
      }
    }
    for (final s in [t.teachNext, t.teachEnd]) { say[t.clipName(s)] = s; }
    // Khác lời thì khác tên file.
    final all = {for (final l in lessons) for (final b in t.teachLesson(l)) b.say, t.teachNext, t.teachEnd};
    expect(say.length, all.length);
    File('build/teach.txt')..createSync(recursive: true)..writeAsStringSync('$report');
    File('build/voice.json').writeAsStringSync(jsonEncode(say));
    // Đã thu tiếng thì phải đủ.
    final dir = Directory('web_app/voice');
    if (dir.existsSync()) {
      final have = {for (final f in dir.listSync()) f.uri.pathSegments.last.replaceAll('.mp3', '')};
      expect(say.keys.toSet().difference(have), isEmpty, reason: 'chạy python tool/make_voice.py');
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

  testWidgets('remote: mũi tên đi được tới mọi nút ở trang chính', (w) async {
    w.view.physicalSize = const Size(1280, 720); w.view.devicePixelRatio = 1; addTearDown(w.view.reset);
    await open(w);
    await w.sendKeyEvent(LogicalKeyboardKey.arrowDown); await settle(w);
    await w.sendKeyEvent(LogicalKeyboardKey.enter); await settle(w);
    expect(find.byType(TeachScreen), findsNothing); expect(find.text('Luyện tập'), findsOneWidget);
  });
}
