import 'package:flutter/material.dart';
import 'book_bundle.dart';
import 'data.dart';
import 'games/bubble.dart';
import 'games/listen.dart';
import 'games/match.dart';
import 'games/memory.dart';
import 'games/spell.dart';
import 'games/trace.dart';
import 'screens/book.dart';
import 'screens/home.dart';
import 'screens/learn.dart';
import 'screens/movie.dart';
import 'screens/papers.dart';
import 'screens/test.dart';
import 'screens/unit.dart';
import 'screens/unlock.dart';
import 'state.dart';
import 'ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Progress.instance.load();
  if (!locked || await _savedKeyWorks()) return _start();
  runApp(MaterialApp(title: 'Bé Học Tiếng Anh', debugShowCheckedModeBanner: false, theme: _theme, home: UnlockScreen(_start)));
}

Future<bool> _savedKeyWorks() async {
  try {
    if (await openSaved()) return true;
    // Link riêng dạng #/ma/<mã>: tự mở, không phải gõ.
    final p = Uri.parse(Uri.base.fragment).pathSegments;
    return p.length == 2 && p[0] == 'ma' && await openWithCode(p[1]);
  } catch (e) {
    debugPrint('Chưa mở được bằng khoá đã nhớ: $e');
    return false;
  }
}

Future<void> _start() async {
  await loadTests(bookBundle);
  runApp(DefaultAssetBundle(key: const ValueKey('app'), bundle: bookBundle, child: const App()));
}

final _theme = ThemeData(
  fontFamily: 'Baloo', fontFamilyFallback: const ['Andika'],
  colorScheme: ColorScheme.fromSeed(seedColor: pink),
);

Widget pageFor(String name) {
  final p = Uri.parse(name).pathSegments;
  if (p.isEmpty) return const HomeScreen();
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
  if (p[0] != 'u' || n == null || n < 1 || n > units.length) return const HomeScreen();
  final u = units[n - 1];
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
    _ => UnitScreen(u),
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
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Bé Học Tiếng Anh',
        debugShowCheckedModeBanner: false,
        theme: _theme,
        onGenerateRoute: (s) => _route(s.name ?? '/'),
        onGenerateInitialRoutes: (name) {
          final p = Uri.parse(name).pathSegments;
          return [
            _route('/'),
            if (p.length > 2 && p[0] == 'u') _route('/u/${p[1]}'),
            if (p.length > 1 && p[0] == 'papers') _route('/papers'),
            if (p.length > 1 && p[0] == 'test') _route('/tests'),
            if (p.isNotEmpty && p[0] != 'ma') _route(name),
          ];
        },
      );
}
