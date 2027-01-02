import 'dart:io';
import 'dart:math';
import 'package:be_hoc_tieng_anh/daily.dart';
import 'package:be_hoc_tieng_anh/data.dart';
import 'package:be_hoc_tieng_anh/main.dart';
import 'package:be_hoc_tieng_anh/remote.dart';
import 'package:be_hoc_tieng_anh/screens/daily.dart';
import 'package:be_hoc_tieng_anh/screens/home.dart';
import 'package:be_hoc_tieng_anh/screens/teach.dart';
import 'package:be_hoc_tieng_anh/state.dart';
import 'package:be_hoc_tieng_anh/tasks.dart';
import 'package:be_hoc_tieng_anh/teach.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Không tải giọng thật trong test giao diện.
class _Quiet extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) => key.startsWith('assets/book/v/') || key.startsWith('assets/book/say/')
      ? Future.value(ByteData.sublistView(Uint8List.fromList([2, 0, 0, 0, 123, 125]))) : rootBundle.load(key);
}

Future<TeachScreenState> start(WidgetTester t, int g, {bool touched = true}) async {
  Remote.touched = touched;
  await t.pumpWidget(DefaultAssetBundle(key: UniqueKey(), bundle: _Quiet(), child: MaterialApp(
      theme: ThemeData(fontFamily: 'Baloo', fontFamilyFallback: const ['Andika']),
      onGenerateRoute: (s) => MaterialPageRoute(settings: s, builder: (_) => pageFor(s.name!)), home: TeachScreen(grades[g]!))));
  for (var i = 0; i < 30; i++) { await t.pump(const Duration(milliseconds: 20)); }
  return t.state<TeachScreenState>(find.byType(TeachScreen));
}

Future<void> close(WidgetTester t) async { await t.pumpWidget(const SizedBox()); await t.pump(const Duration(seconds: 1)); }

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    for (var g = 1; g <= 9; g++) { grades[g] = Grade.parse(g, File('assets/book/g$g/data.json').readAsStringSync()); }
    for (final (name, file) in [('Baloo', 'Baloo2'), ('Andika', 'Andika')]) {
      await (FontLoader(name)..addFont(rootBundle.load('assets/fonts/$file.ttf'))).load();
    }
  });
  setUp(() async {
    Sound.enabled = false;
    SharedPreferences.setMockInitialValues({});
    await Progress.instance.load();
  });

  test('mọi lời giảng của mọi bài đều có bản thu trong gói của bài đó', () {
    final files = <String, Map<String, Uint8List>>{};
    Map<String, Uint8List> pack(String p) => files[p] ??= readPack(ByteData.sublistView(File('assets/book/v/$p.bin').readAsBytesSync()));
    for (var n = 1; n <= 9; n++) {
      final g = grades[n]!, m = VoiceMap(g), w = TeachWriter(g), r = Random(n);
      final done = <Lesson>[];
      for (var i = 0; i < 150; i++) {
        final l = Daily.compose(g, done, r);
        done.add(l);
        final have = {for (final p in m.of(l)) ...pack(p).keys};
        for (final s in w.script(l)) { for (final x in s.says) {
          if (x.text.isNotEmpty) expect(have, contains(x.id), reason: 'lớp $n bài ${l.no}: ${x.lang} ${x.text}');
        } }
      }
      expect(w.script(Lesson(999, '2027-01-01', [], [], [], [])).first.says.first.id, isIn(pack(m.packs.keys.first)));
    }
    for (final f in Directory('assets/book/v').listSync().whereType<File>()) {
      for (final c in pack(f.uri.pathSegments.last.replaceAll('.bin', '')).values) { expect(clipMs(c), inInclusiveRange(300, 20000)); }
    }
  });

  test('cách đọc câu hỏi và nghĩa', () {
    expect(spokenVi('đứng; chỗ đứng'), 'đứng, chỗ đứng');
    expect(spokenVi('(tên riêng của người)'), 'tên riêng của người');
    expect(spokenVi('vâng/có (thân mật)'), 'vâng hoặc có');
    expect(fullAnswer('du_k: điền chữ còn thiếu.', 'c'), 'duck');
    expect(fullAnswer('___ you at home?', 'were'), 'Were you at home?');
    expect(fullAnswer("She's having ___. (mì)", 'noodles'), "She's having noodles.");
    expect(sentencesOf('Hi, I am Mr. Brown. I like tea! Do you?'), ['Hi, I am Mr. Brown.', 'I like tea!', 'Do you?']);
    expect(clipId('en', 'cat'), isNot(clipId('vi', 'cat')));
  });

  testWidgets('bấm một lần là dạy từ đầu đến hết, không cần bấm thêm', (t) async {
    for (final g in [1, 6]) {
      final s = await start(t, g);
      final seen = <int>{};
      var sec = 0;
      while (!s.ended && sec < 3600) { seen.add(s.step); await t.pump(const Duration(seconds: 1)); sec++; }
      expect(s.ended, isTrue); expect(seen.length, s.steps.length);
      debugPrint('lớp $g: ${s.steps.length} màn, khoảng ${(sec / 60).toStringAsFixed(1)} phút');
      expect(sec, greaterThan(120));
      expect(Daily.open(grades[g]!).learned, isEmpty, reason: 'không tự đánh dấu đã học');
      await t.pump(const Duration(seconds: 1));
      await t.tap(find.byKey(const ValueKey('learned')));
      for (var i = 0; i < 40; i++) { await t.pump(const Duration(milliseconds: 50)); }
      expect(Daily.open(grades[g]!).learned.length, 1);
      expect(t.state<TeachScreenState>(find.byType(TeachScreen)).lesson.no, 2);
      await close(t);
    }
  });

  testWidgets('tạm dừng, qua phần sau, lùi, và nút bắt đầu khi chưa chạm màn hình', (t) async {
    var s = await start(t, 3, touched: false);
    expect(s.waiting, isTrue);
    await t.sendKeyEvent(LogicalKeyboardKey.enter); await t.pump();
    expect(s.waiting, isFalse);
    await close(t);
    s = await start(t, 3);
    await t.sendKeyEvent(LogicalKeyboardKey.enter); await t.pump(); // OK trên remote = tạm dừng
    expect(s.paused, isTrue);
    final at = (s.step, s.line);
    await t.pump(const Duration(seconds: 60));
    expect((s.step, s.line), at);
    s.toggle(); await t.pump(); expect(s.paused, isFalse);
    s.go(1); await t.pump(); expect((s.step, s.line), (1, 0));
    s.go(-1); await t.pump(); expect(s.step, 0);
    await t.pump(const Duration(seconds: 30)); expect(s.step, greaterThan(0));
    await close(t);
  });

  for (final size in const [Size(320, 568), Size(390, 844), Size(667, 375), Size(568, 320), Size(820, 1180), Size(1280, 720), Size(1920, 1080)]) {
    testWidgets('Tự dạy không tràn màn hình $size', (t) async {
      t.view.physicalSize = size; t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      for (var g = 1; g <= 9; g++) {
        for (var k = 0; k < 20; k++) { Daily.open(grades[g]!, Random(k)).markLearned(); }
        final s = await start(t, g);
        for (var i = 0; i < s.steps.length; i++) {
          s.step = i; s.line = s.steps[i].says.length - 2 < 0 ? 0 : s.steps[i].says.length - 2;
          s.toggle(); await t.pump(const Duration(milliseconds: 400));
          if (s.paused) s.toggle();
          await t.pump(const Duration(milliseconds: 30));
          expect(t.takeException(), isNull, reason: 'lớp $g màn $i');
        }
        await close(t);
      }
    });
  }

  testWidgets('chỉ dùng mũi tên và OK: từ trang chủ vào Tự dạy, Back để quay lại', (t) async {
    t.view.physicalSize = const Size(1280, 720); t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Remote.touched = false;
    await t.pumpWidget(DefaultAssetBundle(bundle: _Quiet(), child: const App()));
    Future<void> key(LogicalKeyboardKey k) async { await t.sendKeyEvent(k); for (var i = 0; i < 12; i++) { await t.pump(const Duration(milliseconds: 50)); } }
    await key(LogicalKeyboardKey.arrowDown); await key(LogicalKeyboardKey.enter);
    expect(find.byType(HomeScreen), findsOneWidget);
    String? focused() => FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<Semantics>()?.properties.label;
    for (var i = 0; i < 6 && !(focused() ?? '').startsWith('Tự dạy'); i++) { await key(LogicalKeyboardKey.arrowDown); }
    expect(focused(), startsWith('Tự dạy'));
    await key(LogicalKeyboardKey.enter);
    final s = t.state<TeachScreenState>(find.byType(TeachScreen));
    expect(s.waiting, isFalse); expect(s.paused, isFalse);
    await key(LogicalKeyboardKey.arrowRight); await key(LogicalKeyboardKey.select);
    expect(s.step, greaterThan(0));
    await key(LogicalKeyboardKey.escape);
    expect(find.byType(TeachScreen), findsNothing); expect(find.byType(HomeScreen), findsOneWidget);
    // Xuống hết trang chủ: nút ngoài màn hình cũng tới được.
    for (var i = 0; i < 25; i++) { await key(LogicalKeyboardKey.arrowDown); }
    expect(focused(), 'Ôn tập 4', reason: 'đang ở ${focused()}');
    await close(t);
  });

  test('tự ôn tập: đủ số câu, chỉ từ bài đã học, đủ bản thu, lần sau ra câu khác', () {
    final have = <String, Set<String>>{};
    Set<String> pack(String p) => have[p] ??= readPack(ByteData.sublistView(File('assets/book/v/$p.bin').readAsBytesSync())).keys.toSet();
    for (var n = 1; n <= 9; n++) {
      final g = grades[n]!, m = VoiceMap(g), w = TeachWriter(g), r = Random(n);
      final done = <Lesson>[];
      for (var i = 0; i < 40; i++) {
        done.add(Daily.compose(g, done, r));
        final a = w.review(done, i == 39 ? 200 : 10, {}, r);
        if (i > 1) expect(a.ids.length, i == 39 ? greaterThan(60) : 10);
        expect(a.ids.toSet().length, a.ids.length);
        final clips = {for (final p in m.ofSteps(a.steps)) ...pack(p)};
        for (final s in a.steps) {
          if (s.show == Show.quiz) { expect(s.lines.toSet().length, s.lines.length); expect(s.answer, inInclusiveRange(0, s.lines.length - 1)); }
          for (final x in s.says) { if (x.text.isNotEmpty) expect(clips, contains(x.id), reason: 'lớp $n: ${x.lang} ${x.text}'); }
        }
        final known = {for (final l in done) ...[...l.words, ...l.sents, ...l.qs]};
        for (final x in a.ids) { expect(known, contains(x.substring(2))); }
        if (i == 20) expect(w.review(done, 10, a.ids.toSet(), r).ids.toSet().intersection(a.ids.toSet()), isEmpty);
      }
    }
  });

  testWidgets('tự ôn tập: chưa có bài thì chỉ sang Tự dạy, có bài thì tự chạy hết rồi ra đề khác', (t) async {
    Future<TeachScreenState> go() async {
      await close(t);
      Remote.touched = true;
      await t.pumpWidget(DefaultAssetBundle(bundle: _Quiet(), child: MaterialApp(
          onGenerateRoute: (s) => MaterialPageRoute(settings: s, builder: (_) => pageFor(s.name!)), home: TeachScreen(grades[4]!, review: 6))));
      for (var i = 0; i < 30; i++) { await t.pump(const Duration(milliseconds: 20)); }
      return t.state<TeachScreenState>(find.byType(TeachScreen));
    }
    await go();
    expect(find.byKey(const ValueKey('toTeach')), findsOneWidget);
    for (var k = 0; k < 4; k++) { Daily.open(grades[4]!, Random(k)).markLearned(); }
    final s = await go();
    var sec = 0;
    while (!s.ended && sec < 1200) { await t.pump(const Duration(seconds: 1)); sec++; }
    expect(s.ended, isTrue);
    final old = s.quiz!.ids.toSet();
    await t.pump(const Duration(seconds: 1));
    await t.sendKeyEvent(LogicalKeyboardKey.enter); // OK ở nút đang chọn: ôn tiếp
    for (var i = 0; i < 30; i++) { await t.pump(const Duration(milliseconds: 50)); }
    expect(s.ended, isFalse); expect(s.quiz!.ids.toSet().intersection(old), isEmpty);
    await close(t);
  });

  for (final size in const [Size(320, 568), Size(568, 320), Size(1280, 720), Size(1920, 1080)]) {
    testWidgets('Tự ôn tập không tràn màn hình $size', (t) async {
      t.view.physicalSize = size; t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      for (var g = 1; g <= 9; g++) {
        for (var k = 0; k < 12; k++) { Daily.open(grades[g]!, Random(k)).markLearned(); }
        Remote.touched = true;
        await t.pumpWidget(DefaultAssetBundle(key: UniqueKey(), bundle: _Quiet(), child: MaterialApp(
            theme: ThemeData(fontFamily: 'Baloo', fontFamilyFallback: const ['Andika']), home: TeachScreen(grades[g]!, review: 25))));
        for (var i = 0; i < 30; i++) { await t.pump(const Duration(milliseconds: 20)); }
        final s = t.state<TeachScreenState>(find.byType(TeachScreen));
        for (var i = 0; i < s.steps.length; i++) {
          for (final c in Cue.values) {
            final k = s.steps[i].says.indexWhere((x) => x.cue == c);
            if (k < 0) continue;
            s.step = i; s.line = k;
            s.toggle(); await t.pump(const Duration(milliseconds: 400));
            if (s.paused) s.toggle();
            await t.pump(const Duration(milliseconds: 30));
            expect(t.takeException(), isNull, reason: 'lớp $g màn $i');
          }
        }
        await close(t);
      }
    });
  }

  test('buổi học liền mạch: đủ bản thu, đủ các phần, gần đúng số phút', () {
    final have = <String, Map<String, Uint8List>>{};
    Map<String, Uint8List> pack(String p) => have[p] ??= readPack(ByteData.sublistView(File('assets/book/v/$p.bin').readAsBytesSync()));
    final out = <String>[];
    for (var n = 1; n <= 9; n++) {
      final g = grades[n]!, m = VoiceMap(g), w = TeachWriter(g), r = Random(n);
      final done = <Lesson>[];
      for (var i = 0; i < 31; i++) {
        final l = Daily.compose(g, done, r);
        if (const [0, 1, 5, 30].contains(i)) {
          for (final min in const [20, 30, 40]) {
            final a = w.session(l, done, min, {}, {for (final x in done) x.no}, r);
            final clips = <String, Uint8List>{for (final p in m.ofSteps(a.steps)) ...pack(p)};
            var ms = 0;
            for (final s in a.steps) { for (final x in s.says) {
              ms += x.wait;
              if (x.text.isEmpty) continue;
              expect(clips, contains(x.id), reason: 'lớp $n: ${x.lang} ${x.text}');
              ms += clipMs(clips[x.id]!) ~/ x.rate;
            } }
            expect([for (final s in a.steps) s.title], containsAll(['Từ mới', 'Đố lại bài mới', 'Học xong rồi!', if (i > 0) 'Ôn bài cũ']));
            if (i == 30 && n < 6) expect(ms / 60000, inInclusiveRange(min * .7, min * 1.3));
            if (min == 20) out.add('l$n-b${i + 1}:${(ms / 60000).toStringAsFixed(0)}');
          }
        }
        done.add(l);
      }
    }
    debugPrint('chọn 20 phút thì được: ${out.join(' ')}');
  });

  test('lịch nhớ: bài đến hạn được hỏi trước, ôn xong thì lùi hạn', () {
    final g = grades[5]!, d = Daily.open(g, Random(1)), t0 = DateTime.now(), day0 = DateTime.utc(t0.year, t0.month, t0.day);
    for (var i = 0; i < 6; i++) { d.markLearned(); }
    expect(Srs.due(5, d.learned), isEmpty);
    expect(Srs.due(5, d.learned, day0.add(const Duration(days: 1))).length, 6);
    Srs.done(5, [1, 2, 3, 4], day0.add(const Duration(days: 1)));
    final later = day0.add(const Duration(days: 2));
    expect(Srs.due(5, d.learned, later), {5, 6});
    expect(Srs.due(5, d.learned, day0.add(const Duration(days: 4))).length, 6);
    final a = TeachWriter(g).review(d.learned, 6, {}, Random(2), due: {5, 6});
    expect(a.lessons.difference({5, 6}), isEmpty);
    for (var i = 0; i < 9; i++) { Srs.done(5, [1], later); }
    expect(Srs.due(5, d.learned, later.add(const Duration(days: 59))), isNot(contains(1)));
    expect(Srs.due(5, d.learned, later.add(const Duration(days: 60))), contains(1));
  });

  test('hình gợi ý: đủ file, không dùng trong câu đố', () {
    var n = 0;
    for (final g in grades.values) { for (final w in g.words) {
      if (w.drawing != null) { n++; expect(File(w.drawing!).existsSync(), isTrue, reason: w.drawing); }
      if (w.hint != null) expect(w.image, isNull);
    } }
    expect(n, greaterThan(1900));
  });

  Future<void> page(WidgetTester t, String route) async {
    Remote.touched = true;
    await t.pumpWidget(DefaultAssetBundle(key: UniqueKey(), bundle: _Quiet(), child: MaterialApp(
        theme: ThemeData(fontFamily: 'Baloo', fontFamilyFallback: const ['Andika']),
        onGenerateRoute: (s) => MaterialPageRoute(settings: s, builder: (_) => pageFor(s.name!)), initialRoute: '/')));
    t.state<NavigatorState>(find.byType(Navigator)).pushNamed(route);
    for (var i = 0; i < 40; i++) { await t.pump(const Duration(milliseconds: 30)); }
  }

  testWidgets('học hôm nay: chọn phút, tự chạy hết buổi, bấm Đã học thì về trang lớp', (t) async {
    Daily.open(grades[3]!, Random(1)).markLearned();
    await page(t, '/g/3'); Navigator.of(t.element(find.byType(HomeScreen))).pushNamed('/g/3/day');
    for (var i = 0; i < 20; i++) { await t.pump(const Duration(milliseconds: 50)); }
    await t.tap(find.byKey(const ValueKey('min-20')));
    for (var i = 0; i < 40; i++) { await t.pump(const Duration(milliseconds: 50)); }
    final s = t.state<TeachScreenState>(find.byType(TeachScreen));
    var sec = 0;
    while (!s.ended && sec < 2400) { await t.pump(const Duration(seconds: 1)); sec++; }
    expect(s.ended, isTrue);
    expect(DayLog.read(3).values.single['teach'], 1);
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.byKey(const ValueKey('learned')));
    for (var i = 0; i < 20; i++) { await t.pump(const Duration(milliseconds: 50)); }
    expect(find.byType(TeachScreen), findsNothing); expect(find.byType(HomeScreen), findsOneWidget);
    expect(Daily.open(grades[3]!).learned.length, 2);
    await close(t);
  });

  testWidgets('bài hát tự phát: bài không tải được thì tự qua bài sau', (t) async {
    await page(t, '/g/2/songs');
    expect(find.textContaining('Bài vè bài 1'), findsOneWidget);
    await t.pump(const Duration(seconds: 26)); await t.pump();
    expect(find.textContaining('Bài hát bài 1'), findsOneWidget);
    await t.pump(const Duration(seconds: 26)); await t.pump();
    expect(find.textContaining('Bài vè bài 2'), findsOneWidget);
    await close(t);
  });

  for (final size in const [Size(320, 568), Size(568, 320), Size(820, 1180), Size(1280, 720), Size(1920, 1080)]) {
    testWidgets('trang mới không tràn màn hình $size', (t) async {
      t.view.physicalSize = size; t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      for (final g in const [1, 2, 6, 9]) {
        for (var k = 0; k < 14; k++) { Daily.open(grades[g]!, Random(k)).markLearned(); }
        for (final r in ['/g/$g', '/g/$g/day', '/g/$g/parent', '/g/$g/lessons', if (g < 3) '/g/$g/songs']) {
          await page(t, r);
          expect(t.takeException(), isNull, reason: r);
          final l = find.byType(Scrollable);
          if (r.endsWith('parent')) { for (var i = 0; i < 6; i++) { await t.drag(l.last, const Offset(0, -400)); await t.pump(const Duration(milliseconds: 100)); } expect(t.takeException(), isNull, reason: r); }
          await close(t);
        }
      }
    });
  }

  testWidgets('màn tivi phóng to, màn nhỏ giữ nguyên', (t) async {
    addTearDown(t.view.reset); t.view.devicePixelRatio = 1;
    for (final (size, k) in const [(Size(1920, 1080), 1.5), (Size(3840, 2160), 3.0), (Size(1280, 720), 1.0), (Size(390, 844), 1.0)]) {
      t.view.physicalSize = size;
      await t.pumpWidget(DefaultAssetBundle(bundle: _Quiet(), child: App(key: UniqueKey())));
      await t.pump(const Duration(seconds: 1));
      expect(MediaQuery.sizeOf(t.element(find.byType(Scaffold).first)), size / k);
      expect(t.getSize(find.byType(App)), size);
      await close(t);
    }
  });

  testWidgets('trang bài học có nút Tự dạy', (t) async {
    await start(t, 2);
    Navigator.of(t.element(find.byType(TeachScreen))).pushNamed('/g/2/today');
    for (var i = 0; i < 20; i++) { await t.pump(const Duration(milliseconds: 50)); }
    expect(find.descendant(of: find.byType(DailyScreen), matching: find.text('Tự dạy bài này')), findsOneWidget);
    await close(t);
  });

  test('bấm nghe ở đâu cũng có bản thu, không phụ thuộc giọng của tivi', () {
    for (final g in grades.values) {
      final m = Voices.map(g), miss = <String>{};
      void need(String sound) {
        if (!sound.startsWith('tts:')) return;
        final t = sound.substring(4);
        if (!m.byText.containsKey(t)) { for (final x in sentencesOf(t)) { if (!m.byText.containsKey(x)) miss.add(x); } }
      }
      for (final u in g.units) {
        need('tts:${u.title}'); need(u.letterSound);
        for (final w in u.words) { need(w.sound); }
        for (final s in u.sents) { need('tts:${s.$1}'); }
        for (final x in u.reads) { need('tts:${x.text}'); }
        for (final w in u.words) { for (final s in g.examples(w)) { need('tts:${s.$1}'); for (final t in buildBank(Source(words: [w], sents: [s]), g.words, Random(1))) { if (t.sound != null) need(t.sound!); } } }
        for (final t in buildBank(Source.unit(u), g.words, Random(1))) { if (t.sound != null) need(t.sound!); }
      }
      expect(miss, isEmpty, reason: 'lớp ${g.no}');
    }
  });

  test('danh sách bài: cố định, đủ từ, chọn bài bất kì rồi học tiếp được', () {
    for (final g in grades.values) {
      final d = Daily.open(g, Random(3)), w = Stopwatch()..start();
      final all = [for (var n = 1; n <= d.total; n++) d.lesson(n)];
      // ignore: avoid_print
      print('lớp ${g.no}: ${all.length} bài, ${w.elapsedMilliseconds} ms');
      expect([for (final l in all) l.no], [for (var n = 1; n <= all.length; n++) n]);
      expect({for (final l in all) ...l.words}, {for (final x in g.words) x.en}, reason: 'lớp ${g.no} sót từ');
      d.choose(7); expect(d.current.words, all[6].words);
      d.markLearned(); expect(d.current.no, 8); expect(d.isLearned(7), true); expect(d.isLearned(1), false);
      final again = Daily.open(g);
      expect([for (var n = 1; n <= d.total; n++) again.lesson(n).words.join()], [for (final l in all) l.words.join()]);
      for (var k = 0; k < all.length - 2; k++) { again.markLearned(); }
      expect({for (final l in again.learned) l.no}.length, all.length - 1);
      again.markLearned(); expect(again.current.no, all.length + 1);
    }
  });

  test('máy đã học từ bản cũ: giữ nguyên bài đã học và bài đang học', () {
    final g = grades[4]!, r = Random(8), old = <Lesson>[];
    // Bài kiểu cũ: 4 từ, 1 mẫu câu.
    for (var k = 0; k < 5; k++) {
      final l = Daily.compose(g, old, r);
      old.add(Lesson(l.no, l.since, l.words.take(4).toList(), l.sents.take(1).toList(), l.qs, l.reads));
    }
    Progress.instance.write('day/4', {'cur': old[4].json, 'done': [for (final l in old.take(4)) l.json]});
    final d = Daily.open(g);
    expect(d.current.words.take(4), old[4].words); expect(d.current.words.length, 5); expect(d.current.sents.length, 10);
    expect([d.current.no, d.current.qs, d.current.reads, d.current.since], [5, old[4].qs, old[4].reads, old[4].since]);
    expect([for (var n = 1; n < 5; n++) d.lesson(n).json], [for (final l in old.take(4)) l.json]);
    final now = d.current.words;
    expect({for (var n = 1; n <= d.total; n++) ...d.lesson(n).words}, {for (final w in g.words) w.en});
    // Học lại bài cũ vẫn giảng được, mỗi từ có câu ví dụ.
    for (final s in TeachWriter(g).script(d.lesson(1)).where((s) => s.show == Show.word)) { expect(s.says.any((x) => x.mark == 100) || d.lesson(1).sents.isNotEmpty, isTrue); }
    expect(Daily.open(g).current.json, d.current.json);
    d.choose(9); d.choose(5);
    expect(d.current.words, now);
  });

  test('máy cũ học nhảy bài: giữ bài đã học, không lặp từ, bài quá 5 từ thì chia bớt', () {
    final g = grades[7]!, r = Random(8), a = <Lesson>[];
    final w = [for (final x in g.words) x.en].toSet().toList();
    for (final (i, no) in const [1, 2, 9, 3].indexed) { a.add(Lesson(no, '2026-12-01', w.sublist(i * 12, i * 12 + 12), [g.units[0].sents[i].$1], [], [])); }
    Progress.instance.write('day/7', {'cur': a[3].json, 'done': [for (final l in a.take(3)) l.json], 'seed': 5, 'from': 0, 'first': a[0].json});
    final d = Daily.open(g, r);
    expect(d.current.no, 3); expect(d.current.words, a[3].words.take(5)); expect(d.lesson(9).json, a[2].json);
    final all = [for (var n = 1; n <= d.total; n++) d.lesson(n)];
    expect({for (final l in all) ...l.words}, w.toSet());
    final fresh = [for (final l in all.take(all.length - 1)) ...l.words];
    expect(fresh.toSet().length, fresh.length);
    for (final n in const [4, 8, 10]) { expect(d.lesson(n).words.length, 5); }
  });

  test('mỗi bài 5 từ mới, 10 mẫu câu khác nhau, mỗi từ hai câu', () {
    for (final g in grades.values) {
      for (var k = 10; k < 16; k++) { // đủ mọi từ với mọi cách rút
        Progress.instance.write('day/${g.no}', <String, dynamic>{});
        final x = Daily.open(g, Random(k));
        expect({for (var n = 1; n <= x.total; n++) ...x.lesson(n).words}.length, {for (final w in g.words) w.en}.length, reason: 'lớp ${g.no} lượt $k');
      }
      Progress.instance.write('day/${g.no}', <String, dynamic>{});
      final d = Daily.open(g, Random(4));
      for (var n = 1; n <= d.total; n++) {
        final l = d.lesson(n), s = l.source(g);
        expect(s.words.length, 5, reason: 'lớp ${g.no} bài $n'); expect(s.sents.toSet().length, 10, reason: 'lớp ${g.no} bài $n ${l.words}');
        for (final w in s.words) { expect(s.sents.where((x) => g.examples(w).contains(x)).length, greaterThanOrEqualTo(2), reason: w.en); }
      }
      final t = TeachWriter(g);
      debugPrint('lớp ${g.no}: ${d.total} bài, bài 1, 10, 30 dài ${[for (final n in const [1, 10, 30]) if (n <= d.total) (stepsMs(t.script(d.lesson(n))) / 60000).toStringAsFixed(1)].join(', ')} phút');
    }
  });

  testWidgets('thanh kéo: chạm, kéo và remote đều nhảy tới đúng đoạn', (t) async {
    for (final size in const [Size(360, 640), Size(1920, 1080)]) {
      t.view.physicalSize = size; t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = await start(t, 5);
      final bar = find.byType(SeekBar), box = t.getRect(bar), n = s.steps.length;
      Offset at(int i) => Offset(box.left + box.width * (i + .5) / n, box.center.dy);
      await t.tapAt(at(n ~/ 2)); await t.pump();
      expect((s.step, s.line), (n ~/ 2, 0)); expect(s.paused, isFalse);
      final g = await t.startGesture(at(n ~/ 2));
      for (var i = n ~/ 2; i <= n - 3; i++) { await g.moveTo(at(i)); await t.pump(const Duration(milliseconds: 16)); }
      expect(s.step, n ~/ 2, reason: 'đang kéo thì chưa nhảy'); expect(t.takeException(), isNull);
      await g.up(); await t.pump();
      expect(s.step, n - 3);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowUp); await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft); await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft); await t.pump();
      expect(s.step, n - 3);
      await t.sendKeyEvent(LogicalKeyboardKey.select); await t.pump();
      expect(s.step, n - 5);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowRight); await t.pump(const Duration(seconds: 1)); await t.pump();
      expect(s.step, n - 4);
      await t.sendKeyEvent(LogicalKeyboardKey.select); await t.pump(); expect(s.paused, isTrue);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowDown); await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.select); await t.pump(); expect(s.paused, isFalse);
      expect(t.takeException(), isNull);
      await close(t);
    }
  });

  testWidgets('bảng bài học: remote chọn được, bấm ô thì mở đúng bài', (t) async {
    final d = Daily.open(grades[5]!, Random(1))..markLearned();
    await page(t, '/g/5/lessons');
    expect(find.textContaining('Đã học 1/${d.total}'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowRight); await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    for (var i = 0; i < 20; i++) { await t.pump(const Duration(milliseconds: 50)); }
    expect(find.text('Bài số 3'), findsOneWidget);
    expect(Daily.open(grades[5]!).current.no, 3);
    await close(t);
  });
}
