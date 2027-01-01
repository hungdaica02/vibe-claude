import 'dart:math';
import 'package:flutter/material.dart';
import 'data/lessons.dart';
import 'data/model.dart';
import 'screens/home.dart';
import 'screens/lesson.dart';
import 'screens/path.dart';
import 'screens/quiz.dart';
import 'screens/review.dart';
import 'screens/stickers.dart';
import 'state.dart';
import 'ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Progress.instance.load();
  runApp(const App());
}

Widget pageFor(String name) {
  final p = Uri.parse(name).pathSegments;
  if (p.isEmpty) return const HomeScreen();
  final l = p.length > 1 ? lessonById[p[1]] : null;
  switch (p[0]) {
    case 'stickers': return const StickerScreen();
    case 'path': return PathScreen(p.length > 1 && p[1] == 'tv' ? Subject.tv : Subject.toan);
    case 'review': return const ReviewScreen();
    case 'lesson' when l != null: return LessonScreen(l);
    case 'practice' when l != null: return QuizScreen(title: l.title, color: subjectColor[l.subject]!, make: () => practiceSet(l, 10, Random()));
    case 'quiz':
      final subjects = switch (p.length > 1 ? p[1] : '') { 'toan' => {Subject.toan}, 'tv' => {Subject.tv}, _ => {...Subject.values} };
      final n = ((p.length > 2 ? int.tryParse(p[2]) : null) ?? 10).clamp(1, maxReview), g = Progress.instance;
      if (g.learnedOf(subjects).isEmpty) return const ReviewScreen();
      return QuizScreen(title: 'Ôn tập hôm nay', color: const Color(0xFF8E6BE8), make: () => reviewSet(g.learnedOf(subjects), n, g.weight, Random()));
  }
  return const HomeScreen();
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
        title: 'Bé Học Toán và Tiếng Việt',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamily: 'Baloo', fontFamilyFallback: const ['Andika'], colorScheme: ColorScheme.fromSeed(seedColor: pink)),
        onGenerateRoute: (s) => _route(s.name ?? '/'),
        onGenerateInitialRoutes: (name) => [_route('/'), if (Uri.parse(name).pathSegments.isNotEmpty) _route(name)],
      );
}
