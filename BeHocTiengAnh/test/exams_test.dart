import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:be_hoc_tieng_anh/book_bundle.dart';
import 'package:be_hoc_tieng_anh/data.dart';
import 'package:be_hoc_tieng_anh/main.dart';
import 'package:be_hoc_tieng_anh/screens/exams.dart';
import 'package:be_hoc_tieng_anh/state.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Đọc thẳng file, không qua isolate, để chạy được trong testWidgets.
class Disk extends AssetBundle {
  @override
  Future<ByteData> load(String key) async => key.startsWith('assets/') ? ByteData.sublistView(File(key).readAsBytesSync()) : rootBundle.load(key);
  @override
  Future<String> loadString(String key, {bool cache = true}) async => File(key).readAsStringSync();
  @override
  Future<T> loadStructuredBinaryData<T>(String key, FutureOr<T> Function(ByteData data) parser) => rootBundle.loadStructuredBinaryData(key, parser);
  @override
  Future<T> loadStructuredData<T>(String key, Future<T> Function(String value) parser) async => parser(await loadString(key));
}

Future<void> open(WidgetTester t, String route) async {
  await t.pumpWidget(DefaultAssetBundle(bundle: Disk(), child: MaterialApp(theme: ThemeData(fontFamily: 'Baloo', fontFamilyFallback: const ['Andika']),
      onGenerateRoute: (s) => MaterialPageRoute(settings: s, builder: (_) => pageFor(s.name!)), initialRoute: '/')));
  t.state<NavigatorState>(find.byType(Navigator)).pushNamed(route);
  await t.pump(); await t.pump(const Duration(seconds: 1));
}

/// Cuộn hết danh sách dọc để mọi khối đều được vẽ.
Future<void> scrollAll(WidgetTester t, String why) async {
  final f = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first;
  for (var i = 0; i < 400; i++) {
    final e = t.takeException();
    expect(e, isNull, reason: why);
    final p = t.state<ScrollableState>(f).position;
    if (p.pixels >= p.maxScrollExtent - 1) return;
    p.jumpTo(min(p.pixels + p.viewportDimension * 1.4, p.maxScrollExtent));
    await t.pump();
  }
}

/// [part] = 'phần/tổng': vẽ hết mọi đề ở màn hẹp, xem tool/exams_all.sh. Mặc định chỉ lấy mẫu.
void main([List<String>? args, String part = '']) {
  TestWidgetsFlutterBinding.ensureInitialized();
  final all = <int, List<Exam>>{};
  setUpAll(() async {
    for (var g = 1; g <= 9; g++) { grades[g] = Grade.parse(g, File('assets/book/g$g/data.json').readAsStringSync()); }
    for (var g = 3; g <= 9; g++) { all[g] = [for (final c in await loadExams(Disk(), g)) ...c.exams]; }
    for (final (name, file) in [('Baloo', 'Baloo2'), ('Andika', 'Andika')]) {
      await (FontLoader(name)..addFont(rootBundle.load('assets/fonts/$file.ttf'))).load();
    }
  });
  setUp(() async {
    Sound.enabled = false;
    SharedPreferences.setMockInitialValues({});
    await Progress.instance.load();
  });

  test('kho đề: đủ file, đáp án hợp lệ, không thừa file', () {
    final bad = <String>[];
    for (final MapEntry(key: g, value: l) in all.entries) {
      final texts = <String>{}, images = <String>{};
      expect(l, isNotEmpty);
      expect({for (final e in l) e.id}.length, l.length);
      for (final e in l) {
        if (e.title.trim().isEmpty) bad.add('$g ${e.id}: không tên');
        if (e.unit > grades[g]!.units.length) bad.add('$g ${e.id}: bài ${e.unit}');
        for (final k in e.tracks) { if (!File('assets/${k.asset}').existsSync()) bad.add(k.asset); }
        for (final p in e.paper.pages) { if (!File(pageAsset(p)).existsSync()) bad.add(p); }
        if (e.pages > 0) continue;
        texts.add('${e.id}.json');
        final d = jsonDecode(File(e.asset).readAsStringSync()) as Map;
        final b = d['b'] as List;
        if (b.isEmpty) bad.add('$g ${e.id}: rỗng');
        var q = 0, a = 0;
        void img(String s) { for (final m in RegExp('\x06([^\x06]+)\x06').allMatches(s)) { images.add('${m[1]}.webp'); } }
        for (final x in [...b, ...d['k'] as List? ?? const []]) {
          if (x is String) { img(x); continue; }
          switch ((x as List)[0]) {
            case 'i': images.add('${x[1]}.webp');
            case 't': for (final r in x[1] as List) { for (final c in r as List) { img(c as String); } }
            case 'q':
              img(x[1] as String); for (final o in x[2] as List) { img(o as String); }
              if ((x[2] as List).length < 2 || x[3] as int < -1 || x[3] as int >= (x[2] as List).length) bad.add('$g ${e.id}: $x');
            default: bad.add('$g ${e.id}: khối lạ ${x[0]}');
          }
        }
        for (final x in b) { if (x is List && x[0] == 'q') { q++; if (x[3] as int >= 0) a++; } }
        if (q != e.questions || a != e.answers) bad.add('$g ${e.id}: đếm $q/$a khác ${e.questions}/${e.answers}');
      }
      Set<String> dir(String d) => {for (final f in Directory('assets/book/g$g/$d').listSync()) f.path.split(RegExp(r'[\\/]')).last};
      bad.addAll(dir('t').difference(texts).map((x) => 'thừa $g/t/$x')); bad.addAll(dir('i').difference(images).map((x) => 'thừa $g/i/$x'));
      bad.addAll(images.difference(dir('i')).map((x) => 'thiếu $g/i/$x'));
    }
    expect(bad.take(30), isEmpty, reason: '${bad.length} lỗi');
  });

  test('file nặng của kho đề đọc từ repo, còn lại đọc trên trang', () {
    final web = Uri.parse('https://hungdaica02.github.io/vibe-claude/BeHocTiengAnh/web_app/');
    expect('${bookUri(web, 'g6/a/x1f.mp3')}', 'https://raw.githubusercontent.com/hungdaica02/vibe-claude/main/BeHocTiengAnh/book_enc/g6/a/x1f.mp3.enc');
    for (final f in ['g3/a/t1.mp3', 'g3/p/s1.webp', 'g7/p/x1_0.webp', 'g6/i/x1f.webp', 'audio/t1.mp3']) { expect(bookUri(web, f).host, 'raw.githubusercontent.com'); }
    for (final f in ['g3/data.json', 'pages/p1.jpg']) { expect(bookUri(web, f).host, web.host); }
    expect('${bookUri(web, 'g3/data.json')}', 'https://hungdaica02.github.io/vibe-claude/BeHocTiengAnh/book_enc/g3/data.json.enc');
    expect('${bookUri(Uri.parse('http://localhost:8/a/web_app/'), 'g6/a/x1f.mp3')}', 'http://localhost:8/a/book_enc/g6/a/x1f.mp3.enc');
  });

  testWidgets('làm đề: chọn, chấm, giữ bài khi mở lại, làm lại', (t) async {
    t.view.physicalSize = const Size(900, 1200); t.view.devicePixelRatio = 1; addTearDown(t.view.reset);
    final e = all[6]!.firstWhere((e) => e.answers >= 5);
    await open(t, e.route);
    var s = t.state<ExamScreenState>(find.byType(ExamScreen));
    final qs = [for (final (i, b) in s.body.indexed) if (b is List && b[0] == 'q' && b[3] as int >= 0) (i, b)];
    for (final (k, (i, q)) in qs.indexed) { s.pick(i, k == 0 ? (q[3] as int) == 0 ? 1 : 0 : q[3] as int); }
    await t.pump();
    await t.pumpWidget(const SizedBox()); await open(t, e.route);
    s = t.state<ExamScreenState>(find.byType(ExamScreen));
    expect(s.mine.length, greaterThanOrEqualTo(qs.length));
    s.finish(); await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Đúng ${qs.length - 1}/${qs.length} câu'), findsOneWidget);
    await t.tap(find.text('Xem bài làm')); await t.pump(const Duration(milliseconds: 400));
    s.again(); await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('Làm lại').last); await t.pump(const Duration(milliseconds: 400));
    expect(s.mine, isEmpty); expect(s.marked, isFalse);
    expect(Progress.instance.read('mark/${e.doneKey}'), '${qs.length - 1}/${qs.length}');
    expect(t.takeException(), isNull);
  });

  for (final size in part.isNotEmpty ? const [Size(320, 568)] : const [Size(320, 568), Size(360, 640), Size(412, 915), Size(820, 1180), Size(1366, 768), Size(740, 360), Size(568, 320)]) {
    testWidgets('kho đề không tràn màn hình $size', (t) async {
      t.view.physicalSize = size; t.view.devicePixelRatio = 1; addTearDown(t.view.reset);
      for (final MapEntry(key: g, value: l) in all.entries) {
        for (final r in ['/g/$g/exams', if (l.where((e) => e.unit > 0).firstOrNull case final e?) '/g/$g/u/${e.unit}/exams']) {
          await open(t, r); expect(t.takeException(), isNull, reason: '$r $size'); await t.pumpWidget(const SizedBox());
        }
        final step = part.isEmpty ? max(1, l.length ~/ 2) : int.parse(part.split('/')[1]);
        for (var i = part.isEmpty ? g % step : int.parse(part.split('/')[0]); i < l.length; i += step) {
          if (part.isNotEmpty) File('build/all_exams/${part.replaceAll('/', '_')}.log').writeAsStringSync('${DateTime.now()} ${l[i].route}\n', mode: FileMode.append);
          await open(t, l[i].route);
          if (l[i].pages == 0) { t.state<ExamScreenState>(find.byType(ExamScreen)).toggleKey(); await t.pump(); await scrollAll(t, '${l[i].route} ${l[i].title} $size'); }
          expect(t.takeException(), isNull, reason: '${l[i].route} $size');
          await t.pumpWidget(const SizedBox());
        }
      }
    }, timeout: const Timeout(Duration(minutes: 50)));
  }
}
