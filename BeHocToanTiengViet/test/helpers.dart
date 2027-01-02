import 'package:be_hoc_toan_tv/data/lessons.dart';
import 'package:be_hoc_toan_tv/data/model.dart';
import 'package:be_hoc_toan_tv/main.dart';
import 'package:be_hoc_toan_tv/screens/quiz.dart';
import 'package:be_hoc_toan_tv/screens/teach.dart';
import 'package:be_hoc_toan_tv/state.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final g = Progress.instance;
Future<void> settle(WidgetTester t) async { for (var i = 0; i < 4; i++) { await t.pump(const Duration(milliseconds: 400)); } }
Future<void> open(WidgetTester t, [String? route]) async {
  await t.pumpWidget(App(key: UniqueKey()));
  await settle(t);
  if (route != null) { t.state<NavigatorState>(find.byType(Navigator).first).pushNamed(route); await settle(t); }
}
Future<void> tap(WidgetTester t, Finder f) async { await t.ensureVisible(f); await t.pump(); await t.tap(f); await settle(t); }
QuizScreenState quiz(WidgetTester t) => t.state(find.byType(QuizScreen));

Future<void> solve(WidgetTester t, {bool wrong = false}) async {
  final q = quiz(t).q;
  if (wrong) { quiz(t).answer('sai'); await settle(t); quiz(t).answer('sai nữa'); await settle(t); return; }
  switch (q.kind) {
    case Kind.pick: await tap(t, find.byKey(ValueKey('opt-${q.answer}')));
    case Kind.number: for (final c in q.answer.split('')) { await tap(t, find.byKey(ValueKey('key-$c'))); } await tap(t, find.byKey(const ValueKey('key-ok')));
    case Kind.order:
      final used = <int>{};
      for (final w in q.order) { final k = [for (var i = 0; i < q.options.length; i++) i].firstWhere((i) => !used.contains(i) && q.options[i] == w); used.add(k); await tap(t, find.byKey(ValueKey('tile-$k'))); }
  }
}

void setUpApp() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    for (final (name, file) in [('Baloo', 'Baloo2'), ('Andika', 'Andika')]) { await (FontLoader(name)..addFont(rootBundle.load('assets/fonts/$file.ttf'))).load(); }
  });
  setUp(() async {
    Sound.enabled = false; Progress.now = DateTime.now;
    SharedPreferences.setMockInitialValues({}); await g.load();
  });
}

/// Mở mọi bài, xem hết thẻ và làm hết phần luyện tập ở một cỡ màn hình. Chia [part]/[of] để chạy song song.
void walkAll(String name, Size size, int part, int of) {
  setUpApp();
  testWidgets('mọi màn hình không tràn: $name $part/$of', (t) async {
      t.view.physicalSize = size; t.view.devicePixelRatio = 1; addTearDown(t.view.reset);
      g.markLearned(lessonById['m-dem5']!); g.markLearned(lessonById['v-a']!);
      for (final r in [null, '/path/toan', '/path/tv', '/stickers', '/review']) { await open(t, r); expect(t.takeException(), isNull, reason: '$r'); }
      for (final (k, l) in lessons.indexed) {
        if (k % of != part) continue;
        await open(t, '/lesson/${l.id}');
        for (var i = 1; i < l.tips.length + 3; i++) { await tap(t, find.byIcon(Icons.arrow_forward_rounded)); expect(t.takeException(), isNull, reason: '${l.id} thẻ $i'); }
        expect(t.takeException(), isNull, reason: l.id);
        await open(t, '/practice/${l.id}');
        final n = quiz(t).items.length;
        for (var i = 0; i < n; i++) {
          await solve(t, wrong: i % 4 == 3);
          expect(t.takeException(), isNull, reason: '${l.id}: ${quiz(t).q.text}');
          expect(quiz(t).over, isTrue, reason: '${l.id}: ${quiz(t).q.text}');
          if (i < n - 1) await tap(t, find.text('Tiếp tục'));
        }
      }
  });
}

/// Xem mọi nhịp của chế độ tự dạy ở một cỡ màn hình.
void teachFits(String name, Size size) {
  setUpApp();
  testWidgets('mọi trang dạy không tràn: $name', (w) async {
    w.view.physicalSize = size; w.view.devicePixelRatio = 1; addTearDown(w.view.reset);
    for (final l in lessons) {
      await open(w, '/teach/${l.id}');
      final s = w.state<TeachScreenState>(find.byType(TeachScreen))..toggle();
      for (var k = 0; k < s.beats.length; k++) {
        s.i = k; w.element(find.byType(TeachScreen)).markNeedsBuild();
        await w.pump();
        expect(w.takeException(), isNull, reason: '${l.id} $k');
      }
    }
  });
}
