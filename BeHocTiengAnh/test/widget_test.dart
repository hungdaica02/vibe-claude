import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:be_hoc_tieng_anh/book_bundle.dart';
import 'package:be_hoc_tieng_anh/book_crypto.dart';
import 'package:be_hoc_tieng_anh/data.dart';
import 'package:be_hoc_tieng_anh/games/bubble.dart';
import 'package:be_hoc_tieng_anh/games/listen.dart';
import 'package:be_hoc_tieng_anh/games/memory.dart';
import 'package:be_hoc_tieng_anh/games/spell.dart';
import 'package:be_hoc_tieng_anh/main.dart';
import 'package:be_hoc_tieng_anh/screens/papers.dart';
import 'package:be_hoc_tieng_anh/screens/test.dart';
import 'package:be_hoc_tieng_anh/state.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> open(WidgetTester t, String route) async {
  await t.pumpWidget(MaterialApp(theme: ThemeData(fontFamily: 'Baloo'),
      onGenerateRoute: (s) => MaterialPageRoute(settings: s, builder: (_) => pageFor(s.name!)), initialRoute: '/'));
  t.state<NavigatorState>(find.byType(Navigator)).pushNamed(route);
  await t.pump(); await t.pump(const Duration(seconds: 1));
}

Future<void> wait(WidgetTester t, [int ms = 1600]) async {
  await t.pump(Duration(milliseconds: ms)); await t.pump(const Duration(milliseconds: 400));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    grades[1] = Grade.parse(1, File('assets/book/g1/data.json').readAsStringSync());
    tests = parseTests(File('assets/book/tests.json').readAsStringSync());
    // Font thật, vì font giả của bộ test rộng hơn nhiều nên báo tràn sai.
    for (final (name, file) in [('Baloo', 'Baloo2'), ('Andika', 'Andika')]) {
      await (FontLoader(name)..addFont(rootBundle.load('assets/fonts/$file.ttf'))).load();
    }
  });
  setUp(() async {
    Sound.enabled = false;
    SharedPreferences.setMockInitialValues({});
    await Progress.instance.load();
  });

  test('đủ file hình, âm thanh, trang sách', () {
    final missing = <String>[];
    void need(String p) { if (!File(p).existsSync()) missing.add(p); }
    for (final u in units) {
      need('assets/${u.letterSound}'); need('assets/art/${u.art}.png');
      for (final w in u.words) {
        need(w.image!); need('assets/${w.sound}');
        expect(w.en.contains(u.letter.toLowerCase()), isTrue, reason: w.en);
      }
    }
    for (final a in [...activities.map((a) => a.art), ...stickers]) { need('assets/art/$a.png'); }
    final heard = <int>{};
    for (var p = firstPage; p <= lastPage; p++) {
      need('assets/book/pages/p$p.jpg');
      for (final t in tracksOn(p)) { need('assets/${t.asset}'); need('assets/art/${t.art}.png'); expect(heard.add(t.no), isTrue); }
    }
    expect(heard, {for (var i = 2; i <= 97; i++) i}); // mọi track trừ lời giới thiệu
    expect(missing, isEmpty);
    expect(units.length * activities.length + 4, greaterThanOrEqualTo(stickers.length * starsPerSticker));
  });

  test('chia lượt: hỏi đủ từ, không lặp liền nhau', () {
    for (var s = 0; s < 50; s++) {
      for (final u in units) {
        final q = rounds(u.words, 8, Random(s));
        expect(q.toSet(), u.words.toSet());
        for (var i = 1; i < q.length; i++) { expect(q[i], isNot(q[i - 1])); }
        expect(options(q.first, u.words, 3, Random(s)).toSet().length, 4);
      }
    }
  });

  for (final size in const [Size(320, 568), Size(360, 640), Size(412, 915), Size(820, 1180), Size(1366, 768), Size(740, 360), Size(568, 320)]) {
    testWidgets('không tràn màn hình $size', (t) async {
      t.view.physicalSize = size; t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final routes = ['/', '/g/1', '/g/1/today', '/g/1/review', '/tests', '/test/17', '/papers', '/papers/week/0', '/papers/week/35', '/papers/botro/4', '/stickers', '/book', '/review/1', for (final n in [1, 14, 16]) ...['/u/$n', for (final a in activities) '/u/$n/${a.id}']];
      for (final r in routes) {
        await open(t, r);
        expect(t.takeException(), isNull, reason: '$r $size');
        await t.pumpWidget(const SizedBox());
      }
    });
  }

  testWidgets('nghe và chọn: chọn sai không qua, đúng hết thì có sao', (t) async {
    await open(t, '/u/2/listen');
    final s = t.state<ListenGameState>(find.byType(ListenGame));
    await t.tap(find.byKey(ValueKey('opt-${s.opts.firstWhere((w) => w != s.target).en}')));
    await wait(t); expect(s.i, 0);
    for (var k = 0; k < 8; k++) { await t.tap(find.byKey(ValueKey('opt-${s.target.en}'))); await wait(t); }
    expect(Progress.instance.has('2/listen'), isTrue);
    await t.tap(find.text('Tiếp tục')); await wait(t); await wait(t);
    expect(find.byType(ListenGame), findsNothing);
  });

  testWidgets('bong bóng', (t) async {
    await open(t, '/u/12/bubble');
    final s = t.state<BubbleGameState>(find.byType(BubbleGame));
    for (var k = 0; k < 8; k++) { s.tap(s.target); await wait(t); }
    expect(Progress.instance.has('12/bubble'), isTrue);
  });

  testWidgets('kéo thả', (t) async {
    await open(t, '/u/4/match');
    Future<void> drag(String a, String b) async {
      final from = t.getCenter(find.byKey(ValueKey('tag-$a')));
      await t.dragFrom(from, t.getCenter(find.byKey(ValueKey('pic-$b'))) - from); await wait(t, 300);
    }
    await drag('dog', 'duck');
    expect(find.byKey(const ValueKey('tag-dog')), findsOneWidget);
    for (final w in units[3].words) { await drag(w.en, w.en); }
    await wait(t);
    expect(Progress.instance.has('4/match'), isTrue);
  });

  testWidgets('lật thẻ', (t) async {
    await open(t, '/u/1/memory');
    final s = t.state<MemoryGameState>(find.byType(MemoryGame));
    for (final w in units[0].words) {
      for (var i = 0; i < s.cards.length; i++) {
        if (s.cards[i].$1 == w) { await t.tap(find.byKey(ValueKey('card-$i'))); await t.pump(const Duration(milliseconds: 100)); }
      }
      await wait(t);
    }
    expect(Progress.instance.has('1/memory'), isTrue);
  });

  testWidgets('ghép chữ, có từ hai tiếng', (t) async {
    await open(t, '/u/14/spell');
    final s = t.state<SpellGameState>(find.byType(SpellGame));
    for (final w in units[13].words) {
      for (final c in w.en.replaceAll(' ', '').split('')) {
        final k = List.generate(s.tiles.length, (i) => i).firstWhere((i) => s.tiles[i] == c && !s.used.contains(i));
        await t.tap(find.byKey(ValueKey('tile-$k'))); await t.pump(const Duration(milliseconds: 250));
      }
      await wait(t);
    }
    expect(Progress.instance.has('14/spell'), isTrue);
  });

  test('5 sao được 1 sticker, làm lại không cộng thêm', () {
    final p = Progress.instance;
    for (var i = 0; i < 4; i++) { expect(p.complete('1/$i'), isNull); }
    expect(p.complete('1/0'), isNull);
    expect(p.complete('1/4'), stickers.first);
  });

  test('đề và phiếu: đủ file, đáp án hợp lệ', () {
    expect(tests.length, 18);
    for (final t in tests) {
      expect(t.total, t.isFinal ? 12 : 8, reason: t.title);
      expect(File('assets/${t.audio}').existsSync(), isTrue);
      for (final q in [...t.listen, ...t.read]) {
        final n = q.letters.length + q.pics.length;
        expect(q.answer, inInclusiveRange(0, n - 1), reason: '${t.title} ${q.text}');
        for (final p in q.pics) { expect(File('assets/book/test/$p.jpg').existsSync(), isTrue); }
      }
    }
    for (final c in collections) {
      for (final s in c.sets) {
        expect(s.pages, isNotEmpty);
        for (final k in s.tracks) { expect(File('assets/${k.asset}').existsSync(), isTrue); }
        for (final p in s.pages) { expect(File('assets/book/paper/$p.jpg').existsSync(), isTrue, reason: p); }
      }
    }
    expect([for (final s in collections[1].sets) ...s.pages].toSet().length, 124); // không sót, không trùng trang
  });

  testWidgets('làm đề: sai một câu thì 7/8, giữ điểm cao nhất', (t) async {
    t.view.physicalSize = const Size(800, 4000); t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await open(t, '/test/1');
    final s = t.state<TestScreenState>(find.byType(TestScreen));
    Future<void> answer(int part, List<Question> qs, {bool missFirst = false}) async {
      for (final (i, q) in qs.indexed) {
        final n = q.letters.length + q.pics.length;
        await t.tap(find.byKey(ValueKey('q$part-$i-${missFirst && i == 0 ? (q.answer + 1) % n : q.answer}'))); await t.pump();
      }
    }
    expect(find.text('Còn 4 câu'), findsOneWidget);
    await answer(0, s.t.listen, missFirst: true);
    await t.tap(find.text('Sang phần đọc')); await wait(t, 200);
    await answer(1, s.t.read);
    await t.tap(find.text('Nộp bài')); await wait(t, 200);
    expect(find.text('Bé đúng 7/8 câu'), findsOneWidget);
    Progress.instance.setScore(1, 3);
    expect(Progress.instance.score(1), 7);
    await Progress.instance.load();
    expect(Progress.instance.score(1), 7);
    await t.tap(find.text('Nhận sao')); await wait(t);
    expect(Progress.instance.has('1/test'), isTrue);
  });

  testWidgets('vẽ lên phiếu: lưu lại, tẩy được', (t) async {
    await open(t, '/papers/week/0'); await wait(t, 100);
    final s = t.state<InkScreenState>(find.byType(InkScreen));
    s.strokes.add(Stroke(2, [(100, 100), (200, 200)]));
    await InkStore.save(s.page, s.strokes);
    final back = await InkStore.load('week2');
    expect(back.single.encode(), '2,100,100,200,200');
    await InkStore.save('week2', []);
    expect(await InkStore.load('week2'), isEmpty);
    for (var i = 0; i < 90; i++) { await InkStore.save('p$i', back); }
    expect(await InkStore.load('p0'), isEmpty);
    expect(await InkStore.load('p89'), hasLength(1));
  });

  test('khoá nội dung sách: mở đúng mã, sai mã hoặc tráo file thì từ chối', () async {
    final c = BookCrypto(List.filled(32, 7));
    final enc = await c.lock('say/cat.mp3', utf8.encode('meo'));
    expect(await c.lock('say/cat.mp3', utf8.encode('meo')), enc);
    expect(utf8.decode(await c.unlock('say/cat.mp3', enc)), 'meo');
    await expectLater(c.unlock('say/dog.mp3', enc), throwsA(anything));
    await expectLater(BookCrypto(List.filled(32, 8)).unlock('say/cat.mp3', enc), throwsA(anything));
    final b = BookBundle(c, (name) async => enc);
    expect(utf8.decode((await b.load('assets/book/say/cat.mp3')).buffer.asUint8List()), 'meo');
    expect(BookCrypto.clean(' ABcd-12 34'), 'abcd1234');
  });
}
