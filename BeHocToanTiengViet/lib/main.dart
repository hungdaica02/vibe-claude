import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'data/lessons.dart';
import 'data/model.dart';
import 'screens/home.dart';
import 'screens/lesson.dart';
import 'screens/parent.dart';
import 'screens/path.dart';
import 'screens/quiz.dart';
import 'screens/review.dart';
import 'screens/stickers.dart';
import 'screens/teach.dart';
import 'state.dart';
import 'teach.dart';
import 'ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Progress.instance.load();
  Sound.marksReady = Sound.loadMarks();
  runApp(const App());
}

/// Máy không có giọng tiếng Việt (thường là tivi): ra đề từ kho câu đã thu tiếng để câu nào cũng nghe được.
List<Item>? _voiced(List<Lesson> ls, int n) => Sound.hasVoice || Sound.marks.isEmpty ? null : [for (final (l, q) in voicedSet(ls, n, Progress.instance.weight, Random())) Item(l, q)];

Widget pageFor(String name) {
  final p = Uri.parse(name).pathSegments;
  if (p.isEmpty) return const HomeScreen();
  final l = p.length > 1 ? lessonById[p[1]] : null;
  switch (p[0]) {
    case 'stickers': return const StickerScreen();
    case 'path': return PathScreen(p.length > 1 && p[1] == 'tv' ? Subject.tv : Subject.toan);
    case 'teachlist': return PathScreen(p.length > 1 && p[1] == 'tv' ? Subject.tv : Subject.toan, teach: true);
    case 'review': return const ReviewScreen();
    case 'parent': return const ParentScreen();
    case 'nhap': return ParentScreen(code: p.length > 1 ? p[1] : null);
    case 'teach': return TeachScreen(l != null ? [l] : [for (final s in Subject.values) ?Progress.instance.today(s)]);
    case 'lesson' when l != null: return LessonScreen(l);
    case 'practice' when l != null: return QuizScreen(title: l.title, color: subjectColor[l.subject]!, make: () => _voiced([l], 10) ?? practiceSet(l, 10, Random()));
    case 'selfreview' || 'quiz':
      final subjects = switch (p.length > 1 ? p[1] : '') { 'toan' => {Subject.toan}, 'tv' => {Subject.tv}, _ => {...Subject.values} };
      final n = ((p.length > 2 ? int.tryParse(p[2]) : null) ?? 10).clamp(1, maxReview), g = Progress.instance;
      if (g.learnedOf(subjects).isEmpty) return const ReviewScreen();
      if (p[0] == 'selfreview') return TeachScreen(g.learnedOf(subjects), review: n);
      return QuizScreen(title: 'Ôn tập hôm nay', color: const Color(0xFF8E6BE8), make: () => _voiced(g.learnedOf(subjects), n) ?? reviewSet(g.learnedOf(subjects), n, g.weight, Random()));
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
        // Trên web, phím mũi tên mặc định chỉ cuộn trang: đổi thành di chuyển giữa các nút để dùng được remote tivi.
        shortcuts: {
          ...WidgetsApp.defaultShortcuts,
          const SingleActivator(LogicalKeyboardKey.arrowUp): const DirectionalFocusIntent(TraversalDirection.up),
          const SingleActivator(LogicalKeyboardKey.arrowDown): const DirectionalFocusIntent(TraversalDirection.down),
          const SingleActivator(LogicalKeyboardKey.arrowLeft): const DirectionalFocusIntent(TraversalDirection.left),
          const SingleActivator(LogicalKeyboardKey.arrowRight): const DirectionalFocusIntent(TraversalDirection.right),
          const SingleActivator(LogicalKeyboardKey.enter): const ActivateIntent(),
          const SingleActivator(LogicalKeyboardKey.numpadEnter): const ActivateIntent(),
          const SingleActivator(LogicalKeyboardKey.select): const ActivateIntent(),
        },
        theme: ThemeData(fontFamily: 'Baloo', fontFamilyFallback: const ['Andika'], colorScheme: ColorScheme.fromSeed(seedColor: pink)),
        builder: (context, child) {
          // Tivi để màn 1920 điểm thì chữ quá nhỏ khi ngồi xa: vẽ như màn cao 720 rồi phóng lên.
          final m = MediaQuery.of(context), k = m.size.width > m.size.height ? m.size.height / 720 : 1.0;
          if (k <= 1.15) return child!;
          final size = m.size / k;
          return FittedBox(child: SizedBox.fromSize(size: size, child: MediaQuery(
              data: m.copyWith(size: size, padding: m.padding / k, viewPadding: m.viewPadding / k, viewInsets: m.viewInsets / k), child: child!)));
        },
        onGenerateRoute: (s) => _route(s.name ?? '/'),
        onGenerateInitialRoutes: (name) => [_route('/'), if (Uri.parse(name).pathSegments.isNotEmpty) _route(name)],
      );
}
