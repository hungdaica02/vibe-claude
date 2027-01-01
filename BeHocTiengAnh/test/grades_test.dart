import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:be_hoc_tieng_anh/daily.dart';
import 'package:be_hoc_tieng_anh/data.dart';
import 'package:be_hoc_tieng_anh/games/listen.dart';
import 'package:be_hoc_tieng_anh/main.dart';
import 'package:be_hoc_tieng_anh/screens/daily.dart';
import 'package:be_hoc_tieng_anh/screens/task.dart';
import 'package:be_hoc_tieng_anh/state.dart';
import 'package:be_hoc_tieng_anh/tasks.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> open(WidgetTester t, String route) async {
  await t.pumpWidget(MaterialApp(theme: ThemeData(fontFamily: 'Baloo', fontFamilyFallback: const ['Andika']),
      onGenerateRoute: (s) => MaterialPageRoute(settings: s, builder: (_) => pageFor(s.name!)), initialRoute: '/'));
  if (route != '/') t.state<NavigatorState>(find.byType(Navigator)).pushNamed(route);
  await t.pump(); await t.pump(const Duration(seconds: 1));
}

/// Trả lời đúng câu đang hiện, như người dùng chạm vào màn hình.
Future<void> answer(WidgetTester t, TaskScreenState s, {bool wrong = false}) async {
  final q = s.t;
  Future<void> tap(Finder f) async { await t.ensureVisible(f); await t.pump(); await t.tap(f); await t.pump(const Duration(milliseconds: 150)); }
  switch (q.kind) {
    case Kind.choose:
      await tap(find.byKey(ValueKey('ans-${wrong ? q.options.firstWhere((o) => o != q.answer) : q.answer}')));
    case Kind.order:
      final left = [for (var i = 0; i < q.options.length; i++) i];
      for (final w in q.answer.split(' ')) { final k = left.firstWhere((i) => q.options[i] == w); left.remove(k); await tap(find.byKey(ValueKey('tok-$k'))); }
      await tap(find.text('Kiểm tra'));
    case Kind.type:
      await t.enterText(find.byType(TextField), '${q.answer.toUpperCase()} '); await t.pump();
      await tap(find.text('Kiểm tra'));
    case Kind.speak:
      await tap(find.text('Mình đọc xong rồi'));
  }
}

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

  test('lớp 2-9: đủ bài, đủ file, không bỏ sót trang hay băng nào', () {
    const want = [0, 16, 16, 20, 20, 20, 12, 12, 12, 12];
    final missing = <String>{};
    for (var n = 1; n <= 9; n++) {
      final g = grades[n]!;
      expect(g.units.length, want[n]);
      for (final u in g.units) {
        expect(u.words, isNotEmpty); expect(u.sents, isNotEmpty); expect(u.qs.length, greaterThanOrEqualTo(4)); expect(u.reads, isNotEmpty);
        if (!File('assets/art/${u.art}.png').existsSync()) missing.add(u.art);
        for (final w in u.words) { if (w.image != null && !File(w.image!).existsSync()) missing.add(w.image!); expect(w.say, isNotEmpty); }
        expect([for (var i = 0; i < u.parts; i++) ...u.partOf(i).words], u.words, reason: 'chia nhóm không được mất từ');
      }
      final used = <String>{};
      for (final c in g.docs) { for (final s in c.sets) {
        expect(s.pages, isNotEmpty, reason: s.title);
        for (final p in s.pages) { used.add('${p.split('/').last}.webp'); if (!File(pageAsset(p)).existsSync()) missing.add(p); }
        for (final k in s.tracks) { used.add(k.asset.split('/').last); if (!File('assets/${k.asset}').existsSync()) missing.add(k.asset); }
      } }
      for (final (_, l) in g.audio) { for (final k in l) { used.add(k.asset.split('/').last); if (!File('assets/${k.asset}').existsSync()) missing.add(k.asset); } }
      if (n > 2) {
        for (final c in jsonDecode(File('assets/book/g$n/exams.json').readAsStringSync()) as List) { for (final e in c['exams'] as List) {
          for (var j = 0; j < (e['p'] as int? ?? 0); j++) { used.add('${e['id']}_$j.webp'); }
          for (final k in e['tracks'] as List? ?? const []) { used.add('${k[1]}.mp3'); }
        } }
      }
      if (n > 1) {
        for (final d in ['p', 'a']) {
          final dir = Directory('assets/book/g$n/$d');
          if (!dir.existsSync()) continue;
          expect(dir.listSync().map((f) => f.path.split(RegExp(r'[\\/]')).last).where((f) => !used.contains(f)), isEmpty);
        }
      }
    }
    expect(missing, isEmpty);
  });

  test('ngân hàng bài tập: có đáp án đúng, không trùng đáp án, đủ 4 kĩ năng ở mọi bài', () {
    var total = 0;
    for (final g in grades.values) {
      for (final u in g.units) {
        final bank = buildBank(Source.unit(u), g.words, Random(u.no));
        total += bank.length;
        expect({for (final t in bank) t.skill}, Skill.values.toSet(), reason: 'lớp ${g.no} bài ${u.no}');
        expect({for (final t in bank) t.id}.length, bank.length, reason: 'trùng id, lớp ${g.no} bài ${u.no}');
        for (final t in bank) {
          if (t.kind == Kind.choose) {
            expect(t.options.where((o) => o == t.answer).length, 1, reason: '${g.no}/${u.no} ${t.prompt}');
            expect({for (final o in t.options) o.toLowerCase()}.length, t.options.length, reason: '${g.no}/${u.no} ${t.prompt} ${t.options}');
            expect(t.options.length, greaterThan(1), reason: t.prompt);
          }
          if (t.kind == Kind.order) expect(t.options.toList()..sort(), t.answer.split(' ')..sort());
          if (t.skill == Skill.nghe || t.kind == Kind.speak) expect(t.sound, isNotNull);
        }
        for (final a in skillActivities) { expect(unitTasks(u, a.id, Random(1)), isNotEmpty, reason: '${g.no}/${u.no}/${a.id}'); }
      }
    }
    // ignore: avoid_print
    print('Tổng ngân hàng: $total câu');
    for (final g in grades.values) {
      for (final w in g.words) { final o = options(w, g.units.first.words, 3, Random(2)); currentGrade = g; expect({for (final x in o) x.vi}.length, o.length); }
    }
  });

  test('bài học hôm nay: giữ nguyên tới khi bấm Đã học, rồi dài và khó dần', () async {
    for (final g in grades.values) {
      final a = Daily.open(g, Random(5));
      expect(Daily.open(g, Random(99)).current.json, a.current.json);
      final sizes = <int>[], units = <double>[];
      final taught = <String>{};
      final at = {for (final u in g.units.reversed) for (final w in u.words) w.en: u.no};
      final distinct = at.length;
      for (var i = 0; i < 24; i++) {
        final l = a.current, s = l.source(g);
        expect(s.words.length, l.words.length); expect(s.sents.length, l.sents.length); expect(s.qs.length, l.qs.length);
        if (taught.length + l.words.length <= distinct) expect(l.words.where(taught.contains), isEmpty, reason: 'lớp ${g.no} bài ${l.no} lặp từ khi kho còn từ mới');
        taught.addAll(l.words);
        sizes.add(l.words.length); units.add(l.words.map((w) => at[w]!).reduce((x, y) => x + y) / l.words.length);
        a.markLearned(Random(i));
        expect(a.current.no, l.no + 1);
      }
      for (var i = 1; i < sizes.length; i++) { expect(sizes[i] - sizes[i - 1], inInclusiveRange(0, 1)); }
      expect(sizes.last, greaterThan(sizes.first));
      if (g.no != 6 && g.no != 1) expect(units[10], greaterThan(units[0]), reason: 'lớp ${g.no}: $units');
      expect(levelFor(g.no, 24), 4);
      await Progress.instance.load();
      expect(Daily.open(g).learned.length, 24);
    }
  });

  test('ôn tập: đúng số câu, chỉ từ bài đã học, lần sau ra câu khác', () {
    final g = grades[3]!, d = Daily.open(g, Random(1));
    for (var i = 0; i < 3; i++) { d.markLearned(Random(i)); }
    final words = {for (final l in d.learned) ...l.words}, sents = {for (final l in d.learned) ...l.sents};
    for (final n in [1, 7, 10, 50, 200]) { expect(reviewTasks(d, n, Random(n)).length, n); }
    final first = reviewTasks(d, 20, Random(1));
    for (final t in first) {
      final k = t.id.split('|');
      if (k[0].length == 2 && const ['nv', 'nt', 'dv', 'dt', 'no', 'vc', 'vg'].contains(k[0])) expect(words, contains(k[1]));
      if (const ['vx', 'nc', 'dc', 'ng', 'nn'].contains(k[0])) expect(sents, contains(k[1]));
    }
    expect({for (final t in first) t.skill}, Skill.values.toSet());
    d.markSeen(first);
    expect({for (final t in reviewTasks(d, 20, Random(1))) t.id}.intersection({for (final t in first) t.id}), isEmpty);
  });

  test('chấm bài nói', () {
    expect(similarity('I like ice cream|eye like', 'I like ice cream.'), 1);
    expect(similarity('i like ice', 'I like ice cream.'), closeTo(.75, .01));
    expect(similarity('hello', "What's your name?"), 0);
    expect(similarity('table tennis', 'Table-tennis'), 1);
  });

  testWidgets('học xong: bấm Đã học thì ra bài mới, bài cũ vào ôn tập', (t) async {
    t.view.physicalSize = const Size(900, 3000); t.view.devicePixelRatio = 1; addTearDown(t.view.reset);
    await open(t, '/g/4/review'); expect(find.text('Chưa có bài nào để ôn'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await open(t, '/g/4/today'); expect(find.text('Bài số 1'), findsOneWidget);
    await t.tap(find.text('Đã học')); await t.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 2)).catchError((_) => 0);
    await t.tap(find.text('Học tiếp bài này')); await t.pump(const Duration(seconds: 1)); expect(find.text('Bài số 1'), findsOneWidget);
    await t.tap(find.text('Đã học')); await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('Đã học xong')); await t.pump(const Duration(seconds: 1)); expect(find.text('Bài số 2'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await open(t, '/g/4/review');
    await t.enterText(find.byType(TextField), '0'); await t.pump(); expect(find.textContaining('Nhập số từ 1'), findsOneWidget);
    await t.enterText(find.byType(TextField), '12'); await t.pump();
    await t.tap(find.text('Bắt đầu')); await t.pump(); await t.pump(const Duration(seconds: 1));
    final s = t.state<TaskScreenState>(find.byType(TaskScreen));
    expect(s.tasks.length, 12);
    for (var i = 0; i < 12; i++) {
      await answer(t, s, wrong: i == s.tasks.indexWhere((x) => x.kind == Kind.choose));
      expect(s.right, isNotNull, reason: '${s.t.kind} ${s.t.prompt}');
      await t.tap(find.text(i == 11 ? 'Xem điểm' : 'Câu tiếp')); await t.pump(const Duration(milliseconds: 300));
      expect(t.takeException(), isNull);
    }
    expect(find.text('Đúng 11/12 câu'), findsOneWidget);
    final old = {for (final x in s.tasks) x.id};
    await t.tap(find.text('Tiếp tục')); await t.pump(const Duration(milliseconds: 300));
    expect(s.tasks.length, 12); expect({for (final x in s.tasks) x.id}.intersection(old), isEmpty);
  });

  for (final size in const [Size(320, 568), Size(360, 640), Size(412, 915), Size(820, 1180), Size(1366, 768), Size(740, 360), Size(568, 320)]) {
    testWidgets('lớp 2-9 không tràn màn hình $size', (t) async {
      t.view.physicalSize = size; t.view.devicePixelRatio = 1; addTearDown(t.view.reset);
      Future<void> check(String r) async {
        await open(t, r);
        expect(t.takeException(), isNull, reason: '$r $size');
        await t.pumpWidget(const SizedBox());
      }
      for (final g in grades.values.skip(1)) {
        for (final r in ['', '/today', '/review', '/audio', '/papers', '/papers/${g.docs.first.id}/0', '/papers/${g.docs.last.id}/0']) { await check('/g/${g.no}$r'); }
        final u = g.units[(g.no * 5) % g.units.length], base = u.route;
        await check(base);
        for (final a in unitActivities(u)) { await check('$base/${a.id}'); }
        // nhóm có từ dài nhất là nhóm dễ tràn nhất
        final part = [for (var i = 0; i < u.parts; i++) i].reduce((a, b) =>
            u.partOf(a).words.map((w) => w.en.length + w.vi.length).reduce(max) >= u.partOf(b).words.map((w) => w.en.length + w.vi.length).reduce(max) ? a : b);
        for (final a in wordActivities(u.partOf(part))) { await check('$base/${a.id}/$part'); }
      }
    });
  }
}
