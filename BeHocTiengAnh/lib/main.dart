import 'package:flutter/material.dart';
import 'book_bundle.dart';
import 'daily.dart';
import 'data.dart';
import 'games/bubble.dart';
import 'games/listen.dart';
import 'games/match.dart';
import 'games/memory.dart';
import 'games/spell.dart';
import 'games/trace.dart';
import 'remote.dart';
import 'screens/book.dart';
import 'screens/daily.dart';
import 'screens/grades.dart';
import 'screens/home.dart';
import 'screens/learn.dart';
import 'screens/lessons.dart';
import 'screens/movie.dart';
import 'screens/exams.dart';
import 'screens/papers.dart';
import 'screens/parent.dart';
import 'screens/task.dart';
import 'screens/teach.dart';
import 'screens/test.dart';
import 'screens/unit.dart';
import 'screens/retry.dart';
import 'state.dart';
import 'ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Progress.instance.load();
  await _start();
}

Future<void> _start() async {
  try {
    await Future.wait([loadTests(bookBundle), loadGrade(bookBundle, 1)]);
  } catch (e) {
    debugPrint('Chưa tải được dữ liệu: $e');
    return runApp(MaterialApp(title: 'Bé Học Tiếng Anh', debugShowCheckedModeBanner: false, theme: _theme, home: const RetryScreen(_start)));
  }
  runApp(DefaultAssetBundle(key: const ValueKey('app'), bundle: bookBundle, child: const App()));
}

final _theme = ThemeData(
  fontFamily: 'Baloo', fontFamilyFallback: const ['Andika'],
  colorScheme: ColorScheme.fromSeed(seedColor: pink),
);

Widget pageFor(String name) {
  final p = Uri.parse(name).pathSegments;
  if (p.isEmpty) return const GradesScreen();
  if (p[0] == 'g') {
    final n = p.length > 1 ? int.tryParse(p[1]) : null;
    if (n == null || n < 1 || n > 9) return const GradesScreen();
    return GradeGate(key: ValueKey(name), n, (g) => _gradePage(g, p.sublist(2)));
  }
  currentGrade = grades[1]; // các đường dẫn còn lại là của lớp 1
  if (p[0] == 'stickers') return const StickerScreen();
  if (p[0] == 'book') return const BookScreen();
  if (p[0] == 'tests') return const TestListScreen();
  if (p[0] == 'papers') {
    final k = p.length > 2 ? int.tryParse(p[2]) : null;
    final c = collections.where((c) => p.length > 1 && c.id == p[1]).firstOrNull;
    if (c == null || k == null || k < 0 || k >= c.sets.length) return const PapersScreen();
    return InkScreen(c.sets[k]);
  }
  final n = p.length > 1 ? int.tryParse(p[1]) : null;
  if (p[0] == 'review' && n != null && n >= 1 && n <= 4) {
    return ListenGame(title: 'Ôn tập $n', letter: '', doneKey: 'review/$n', rounds: 10,
        words: [for (final u in units.sublist((n - 1) * 4, n * 4)) ...u.words]);
  }
  if (p[0] == 'test' && n != null && n >= 1 && n <= tests.length) return TestScreen(tests[n - 1]);
  if (p[0] != 'u' || n == null || n < 1 || n > units.length) return const GradesScreen();
  final u = grades[1]!.units[n - 1];
  if (p.length == 2) return UnitScreen(u);
  return switch (p[2]) {
    'learn' => LearnScreen(u),
    'listen' => ListenGame(title: 'Nghe và chọn', letter: u.letter, doneKey: '$n/listen', rounds: 8, words: u.words),
    'bubble' => BubbleGame(u),
    'match' => MatchGame(u),
    'memory' => MemoryGame(u),
    'trace' => TraceGame(u),
    'spell' => SpellGame(u),
    'movie' => MovieScreen(u),
    'book' => BookScreen(unit: u),
    'work' => InkScreen(workbookSet(u)),
    'test' => TestScreen(tests[n - 1]),
    _ => _skill(u, p[2]) ?? UnitScreen(u),
  };
}

Widget? _skill(Unit u, String id) {
  final a = skillActivities.where((a) => a.id == id).firstOrNull;
  return a == null ? null : TaskScreen(title: a.label, tint: u.color, make: () => unitTasks(u, id), doneKey: u.key(id));
}

/// Các trang có đường dẫn bắt đầu bằng /g/ và số lớp.
Widget _gradePage(Grade g, List<String> p) {
  if (p.isEmpty) return HomeScreen(g);
  final n = p.length > 1 ? int.tryParse(p[1]) : null;
  switch (p[0]) {
    case 'today':
      final ok = n != null && Daily.open(g).isLearned(n);
      return DailyScreen(g, past: ok ? n : null);
    case 'teach':
      final ok = n != null && Daily.open(g).isLearned(n);
      if (p.length > 1 && p[1] == 'day') return TeachScreen(g, minutes: (p.length > 2 ? int.tryParse(p[2]) ?? 20 : 20).clamp(5, 60));
      if (p.length > 1 && p[1] == 'review') return TeachScreen(g, review: (p.length > 2 ? int.tryParse(p[2]) ?? 10 : 10).clamp(1, 200));
      return TeachScreen(g, past: ok ? n : null);
    case 'day': return SessionScreen(g);
    case 'lessons': return LessonsScreen(g);
    case 'parent': return ParentScreen(g);
    case 'songs' when g.units.any((u) => u.hasSongs): return MovieScreen(g.units[0], all: g.units);
    case 'review': return ReviewScreen(g);
    case 'exams' when g.no > 2: return p.length > 1 ? ExamScreen(g.no, p[1]) : ExamsScreen(g.no);
    case 'audio': return AudioScreen('Băng nghe lớp ${g.no}', g.audio);
    case 'papers' when g.no > 1:
      final k = p.length > 2 ? int.tryParse(p[2]) : null;
      final c = g.docs.where((c) => p.length > 1 && c.id == p[1]).firstOrNull;
      return c == null || k == null || k < 0 || k >= c.sets.length ? PapersScreen(grade: g.no) : InkScreen(c.sets[k]);
  }
  if (p[0] != 'u' || n == null || n < 1 || n > g.units.length) return HomeScreen(g);
  if (g.no == 1) return pageFor('/${p.join('/')}');
  final u = g.units[n - 1];
  if (p.length == 2) return GradeUnitScreen(u);
  final part = u.partOf((p.length > 3 ? int.tryParse(p[3]) ?? 0 : 0).clamp(0, u.parts - 1));
  return switch (p[2]) {
    'learn' => LearnScreen(part),
    'listen' => ListenGame(title: 'Nghe và chọn', letter: u.letter, doneKey: part.key('listen'), rounds: 8, words: part.words),
    'bubble' => BubbleGame(part),
    'match' => MatchGame(part),
    'memory' => MemoryGame(part),
    'spell' when part.words.any((w) => w.spellable) => SpellGame(part),
    'trace' when u.letter.length == 1 => TraceGame(u),
    'movie' when u.hasSongs => MovieScreen(u),
    'papers' => PapersScreen(grade: g.no, unit: n),
    'exams' when g.no > 2 => ExamsScreen(g.no, unit: n),
    'audio' => AudioScreen('Băng nghe bài $n', [(u.title, u.tracks)]),
    _ => _skill(u, p[2]) ?? GradeUnitScreen(u),
  };
}

Route<dynamic> _route(String name) => PageRouteBuilder(
      settings: RouteSettings(name: name),
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (_, _, _) => pageFor(name),
      transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
    );

class App extends StatelessWidget {
  const App({super.key});
  static final nav = GlobalKey<NavigatorState>();
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Bé Học Tiếng Anh',
        debugShowCheckedModeBanner: false,
        theme: _theme,
        navigatorKey: nav,
        builder: (_, child) => Remote(nav: nav, child: child!),
        onGenerateRoute: (s) => _route(s.name ?? '/'),
        onGenerateInitialRoutes: (name) {
          final p = Uri.parse(name).pathSegments;
          return [
            _route('/'),
            if (p.isNotEmpty && const ['u', 'papers', 'test', 'tests', 'review', 'book'].contains(p[0])) _route('/g/1'),
            if (p.length > 2 && p[0] == 'u') _route('/u/${p[1]}'),
            if (p.length > 1 && p[0] == 'papers') _route('/papers'),
            if (p.length > 1 && p[0] == 'test') _route('/tests'),
            if (p.length > 2 && p[0] == 'g') _route('/g/${p[1]}'),
            if (p.length > 4 && p[0] == 'g' && p[2] == 'u') _route('/g/${p[1]}/u/${p[3]}'),
            if (p.length > 3 && p[0] == 'g' && p[2] != 'u') _route('/g/${p[1]}/${p[2]}'),
            if (p.isNotEmpty && p[0] != 'ma') // link cũ #/ma/... vẫn về trang chủ
              _route(name),
          ];
        },
      );
}
