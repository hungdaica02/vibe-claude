import 'dart:math';
import 'math.dart';
import 'math_book.dart';
import 'math_more.dart';
import 'model.dart';
import 'upper_math.dart';
import 'viet.dart';

final lessons = [...mathLessons, ...moreMath, ...bookMath, ...upperMath, ...vietLessons.map(enrich), ...upperViet.map(enrich)];
final lessonById = {for (final l in lessons) l.id: l};
List<Lesson> lessonsOf(Subject s) => lessons.where((l) => l.subject == s).toList();
int lastStage(Subject s) => lessonsOf(s).map((l) => l.stage).reduce(max);

/// Bài mới: ngẫu nhiên trong chặng thấp nhất còn bài chưa học, tính từ chặng [start].
/// Hết bài thì trả về null.
Lesson? pickNext(Subject s, Set<String> learned, int start, Random r) {
  final left = lessonsOf(s).where((l) => l.stage >= start && !learned.contains(l.id)).toList();
  if (left.isEmpty) return null;
  final stage = left.map((l) => l.stage).reduce(min);
  return one(r, left.where((l) => l.stage == stage).toList());
}

class Item {
  final Lesson lesson;
  final Q q;
  final int gen, seed; // dạng câu (thứ tự trong lesson.all) và trạng thái ngẫu nhiên lúc ra câu: đủ để dựng lại đúng câu này
  const Item(this.lesson, this.q, [this.gen = 0, this.seed = 0]);
}

Item? _fresh(Lesson l, List<Gen> gens, int Function() gen, Set<String> seen, Random r) {
  for (var i = 0; i < 30; i++) {
    final g = gen(), seed = r is SameRandom ? r.state : 0, q = gens[g](r);
    if (seen.add(q.key)) return Item(l, q, g, seed);
  }
  return null;
}

/// Luyện tập một bài: đi lần lượt từ dạng dễ đến dạng khó, không trùng câu. [base]: chỉ lấy các dạng gốc.
List<Item> practiceSet(Lesson l, int n, Random r, {bool base = false}) {
  final seen = <String>{}, gens = base ? l.gens : l.all;
  return [
    for (var i = 0; i < n; i++)
      _fresh(l, gens, () => i * gens.length ~/ n, seen, r) ?? _fresh(l, gens, () => r.nextInt(gens.length), seen, r),
  ].nonNulls.toList();
}

/// Đề ôn tập [n] câu từ các bài đã học. [weight] cao thì bài đó ra nhiều câu hơn.
/// Mỗi bài có mặt ít nhất một câu nếu đủ chỗ; cuối cùng xếp theo chặng, dễ trước khó sau.
List<Item> reviewSet(List<Lesson> learned, int n, double Function(Lesson) weight, Random r) {
  if (learned.isEmpty) return [];
  final seen = <String>{}, out = <Item>[], first = [...learned]..shuffle(r);
  final total = learned.fold(0.0, (a, l) => a + weight(l));
  Lesson draw() {
    var x = r.nextDouble() * total;
    for (final l in learned) { if ((x -= weight(l)) <= 0) return l; }
    return learned.last;
  }
  for (var tries = 0; out.length < n && tries < n * 20; tries++) {
    final l = tries < first.length ? first[tries] : draw();
    final gens = l.all, it = _fresh(l, gens, () => r.nextInt(gens.length), seen, r);
    if (it != null) out.add(it);
  }
  // Ít bài đã học mà xin nhiều câu: hết câu mới thì cho lặp lại.
  while (out.length < n) { final l = draw(); out.add(Item(l, one(r, l.all)(r))); }
  out.shuffle(r);
  final order = {for (final (i, x) in out.indexed) x: i};
  return out..sort((a, b) => a.lesson.stage != b.lesson.stage ? a.lesson.stage - b.lesson.stage : order[a]! - order[b]!);
}
