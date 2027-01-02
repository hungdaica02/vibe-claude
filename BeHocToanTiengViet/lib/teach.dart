import 'dart:math';
import 'data/lessons.dart';
import 'data/model.dart';
import 'data/teach_talk.dart';
import 'data/viet_word.dart';

/// Ngẫu nhiên cho kết quả giống hệt nhau trên mọi máy: file mp3 được tạo sẵn cho đúng các câu này.
class SameRandom implements Random {
  int _s;
  SameRandom(String seed) : _s = seed.codeUnits.fold(7, (a, c) => (a * 131 + c) % 2147483647);
  @override
  int nextInt(int max) { _s = (_s * 48271 + 11) % 2147483647; return (_s ~/ 64) % max; }
  @override
  double nextDouble() => nextInt(1 << 24) / (1 << 24);
  @override
  bool nextBool() => nextInt(2) == 1;
}

enum Part { hello, tip, ask, recap, bye }

/// Một trang trên màn hình khi tự dạy.
class Page {
  final Part part;
  final Lesson lesson;
  final Tip? tip;
  final Q? q;
  final String label;
  final String? title; // thay cho tên bài
  const Page(this.part, this.lesson, this.label, {this.tip, this.q, this.title});
}

/// Một nhịp: cô nói [say] rồi nghỉ [rest] giây.
class Beat {
  final Page page;
  final String say, show; // show: lời hiện trong khung của cô
  final double rest;
  final bool answer, think; // đã hiện đáp án; đang chờ bé nghĩ
  const Beat(this.page, this.say, this.rest, {String? show, this.answer = false, this.think = false}) : show = show ?? say;
}

/// Lời đọc cho mp3: kí hiệu đọc thành lời; trong bài Tiếng Việt, âm đứng riêng đọc theo lối đánh vần ("b" là bờ).
String teachSay(Lesson l, String s) {
  s = s.replaceAll(RegExp(r'\( *\S *\)'), '')
      // "b + ơt + dấu sắc → bớt": đánh vần.
      .replaceAllMapped(RegExp(r'^(\S+) \+ (\S+)((?: \+ dấu \S+)?) → (\S+)\.$'), (m) => '${m[1]}, ${m[2]}${m[3]!.replaceAll(' +', ',')}, ${m[4]}.')
      .replaceAll(' – ', ', ').replaceAll(RegExp(r'(?<=[a-z])/(?=[a-z])'), ', ');
  s = '→'.allMatches(s).length > 1 ? s.replaceAll('→', ', rồi ') : s.replaceAll('→', ' được ');
  s = speakable(s);
  if (l.subject == Subject.tv) {
    s = s.replaceAllMapped(RegExp(r'(?<![\wÀ-ỹ])[a-zA-ZđĐ]{1,3}(?![\wÀ-ỹ])'), (m) => sounds[m[0]!.toLowerCase()] ?? (m[0]!.toLowerCase() == 'q' ? 'quờ' : m[0]!));
  }
  return s.replaceAllMapped(RegExp(r'^(.+) nên \1\.$'), (m) => '${m[1]}.')
      .replaceAllMapped(RegExp(r' +([,.?!])'), (m) => m[1]!).replaceAll(RegExp(r',(\s*,)+'), ',').replaceAll(RegExp(r'^[, ]+|[, ]+$'), '').replaceAllMapped(RegExp(r'([.?!])\.+'), (m) => m[1]!).replaceAll(RegExp(r' +'), ' ');
}
String tipSay(Lesson l, Tip x) => teachSay(l, x.say ?? x.text);

String answerSay(Lesson l, Q q) {
  final a = switch (q.answer) { '>' => 'dấu lớn', '<' => 'dấu bé', '=' => 'dấu bằng', '+' => 'dấu cộng', '−' => 'dấu trừ', '.' => 'dấu chấm', '?' => 'dấu chấm hỏi', '!' => 'dấu chấm than', ',' => 'dấu phẩy', final v => v };
  return teachSay(l, 'Đáp án là: $a${q.unit.isEmpty ? '' : ' ${q.unit}'}');
}

/// Các câu làm mẫu của bài: luôn là những câu này, từ dễ đến khó, không hỏi trùng.
List<Q> sampleQs(Lesson l) {
  final all = [for (final i in practiceSet(l, 15, SameRandom(l.id))) i.q], seen = <String>{}, out = <Q>[];
  for (var k = 0; k < 5; k++) {
    for (final q in all.skip(k * all.length ~/ 5).take((all.length / 5).ceil())) {
      if (seen.add('${q.spoken}|${q.answer}')) { out.add(q); break; }
    }
  }
  return out;
}

final _banks = <String, List<Q>>{};
/// Kho câu có tiếng thu sẵn của bài: khoảng 15 câu gồm cả các câu làm mẫu, từ dễ đến khó.
List<Q> bankQs(Lesson l) => _banks.putIfAbsent(l.id, () {
      String id(Q q) => '${q.spoken}|${q.answer}';
      final base = sampleQs(l), seen = {for (final q in base) id(q)}, all = [for (final i in practiceSet(l, 60, SameRandom('${l.id}+'))) i.q];
      return [for (final (k, q) in base.indexed) ...[q, ...all.skip(k * all.length ~/ base.length).take(all.length ~/ base.length).where((q) => seen.add(id(q))).take(2)]];
    });

/// Tên các file tiếng đã thu (từ times.json); null là chưa biết, coi như đủ.
Set<String>? recorded;
bool heard(String say) => recorded?.contains(clipName(say)) ?? true;
/// Mọi lời khi hỏi đáp câu này đều đã thu.
bool voicedQ(Lesson l, Q q) {
  if (recorded == null) return true;
  final out = <Beat>[];
  _ask(out, Page(Part.ask, l, '', q: q), q, {});
  return out.every((b) => heard(b.say));
}
/// Câu hỏi có đủ tiếng của một bài: kho câu, cộng câu mới ra ngẫu nhiên mà lời đọc trùng với lời đã thu.
List<Q> voicedQs(Lesson l, Random r) {
  final seen = <String>{};
  final out = [...bankQs(l), if (recorded != null) for (final i in practiceSet(l, 60, r)) i.q].where((q) => voicedQ(l, q) && seen.add('${q.key}|${q.answer}')).toList();
  return out.isEmpty ? [...bankQs(l)] : out; // bài chưa thu tiếng: vẫn hỏi, chỉ có chữ
}

/// Lời đọc một câu trong phần luyện tập, trùng với lời đã thu nếu câu nằm trong kho.
String askSay(Lesson l, Q q) => teachSay(l, q.say ?? q.text);
String whySay(Lesson l, Q q) => teachSay(l, q.why);
/// Lời giải nếu đã thu, không thì chỉ đọc đáp án.
String endSay(Lesson l, Q q) => heard(whySay(l, q)) ? whySay(l, q) : answerSay(l, q);
const quizSay = ['Đúng rồi!', 'Chưa đúng, bé thử lại nhé', 'Tuyệt vời!', 'Bé làm xong rồi!', 'Bé giỏi quá!'];

/// Một câu hỏi: đọc câu, chờ bé nghĩ, rồi đọc đáp án. Bài đọc chỉ đọc lần đầu gặp ([told]).
void _ask(List<Beat> out, Page p, Q q, Set<String> told) {
  final l = p.lesson, fig = q.fig;
  if (fig is StoryFig && told.add(fig.title)) out.add(Beat(p, teachSay(l, '${fig.title}. ${fig.text}'), 1.5, show: 'Bé nghe cô đọc bài'));
  out.add(Beat(p, teachSay(l, q.say ?? q.text), .5, show: 'Bé nghe câu hỏi nhé'));
  out.add(Beat(p, 'Bé suy nghĩ rồi trả lời nhé.', 6, think: true));
  out.add(Beat(p, answerSay(l, q), 1, answer: true, show: 'Đáp án đây rồi'));
  // Lời giải chỉ lặp lại đáp án thì không đọc nữa.
  final why = teachSay(l, q.why), same = q.why.isEmpty || q.why.startsWith('Đáp án') || why.replaceAll('.', '') == teachSay(l, q.answer).replaceAll('.', '');
  if (same) { out.add(Beat(p, 'Bé trả lời đúng không nào?', 2, answer: true)); } else { out.add(Beat(p, why, 2.5, answer: true, show: q.why)); }
}

/// Kịch bản dạy trọn một bài.
List<Beat> teachLesson(Lesson l) {
  final out = <Beat>[], talk = l.talk ?? teachTalk[l.id], n = l.tips.length;
  final hello = Page(Part.hello, l, 'Bài học hôm nay');
  out.add(Beat(hello, teachSay(l, 'Chào bé yêu! Hôm nay cô và bé cùng học bài: ${l.title}.'), 1.5, show: 'Chào bé yêu! Hôm nay cô và bé cùng học bài: ${l.title}.'));
  out.add(Beat(hello, 'Bé ngồi ngay ngắn, nhìn lên màn hình và lắng nghe cô nhé.', 2));
  final told = <String>{};
  for (final (i, t) in l.tips.indexed) {
    final p = Page(Part.tip, l, 'Phần ${i + 1} trên $n', tip: t), story = t.fig is StoryFig;
    if (story) told.add((t.fig as StoryFig).title);
    if (story) out.add(Beat(p, 'Bé lắng nghe cô đọc bài nhé.', 1));
    out.add(Beat(p, tipSay(l, t), 2, show: story ? 'Cô đọc mẫu' : ''));
    if (story) {
      out.add(Beat(p, 'Bây giờ cô đọc lại lần nữa. Bé nhìn theo chữ và đọc cùng cô nhé.', 1.5));
    } else if (talk != null) {
      out.add(Beat(p, teachSay(l, talk[i]), 2, show: talk[i]));
      out.add(Beat(p, 'Bé nghe lại và nhắc theo cô nhé.', 1));
    } else {
      // Bài âm, vần: "a – cá".
      final [x, word] = t.text.split(' – ');
      final kind = sounds.containsKey(x) ? 'âm' : x.length == 1 ? 'chữ' : 'vần';
      out.add(Beat(p, 'Trong tiếng $word có $kind ${sounds[x] ?? x}.', 1.5, show: 'Trong tiếng “$word” có $kind “$x”.'));
      out.add(Beat(p, 'Bé đọc to cùng cô nào.', 1));
    }
    out.add(Beat(p, tipSay(l, t), 3.5, show: story ? 'Bé đọc cùng cô' : 'Bé nhắc theo cô nhé'));
  }
  final qs = sampleQs(l);
  for (final (i, q) in qs.indexed) {
    final p = Page(Part.ask, l, 'Câu ${i + 1} trên ${qs.length}', q: q);
    if (i == 0) out.add(Beat(p, 'Bây giờ cô và bé cùng làm thử vài câu nhé.', 1));
    _ask(out, p, q, told);
  }
  // Ôn lại: bài đọc thì chỉ nhắc tên, đọc lại cả bài sẽ quá dài.
  for (final (i, t) in l.tips.indexed) {
    if (t.fig is StoryFig) break;
    final p = Page(Part.recap, l, 'Ôn lại ${i + 1} trên $n', tip: t);
    if (i == 0) out.add(Beat(p, 'Mình cùng ôn lại những điều vừa học nhé.', 1));
    out.add(Beat(p, tipSay(l, t), 2, show: 'Mình cùng ôn lại nhé'));
  }
  out.add(Beat(Page(Part.bye, l, 'Hết bài'), 'Bé đã học hết bài rồi. Bé giỏi lắm! Cô khen bé nào!', 3));
  return out;
}

const _count = ['không', 'một', 'hai', 'ba', 'bốn', 'năm', 'sáu', 'bảy', 'tám', 'chín', 'mười'];
/// Chỗ cô đếm trong lời: (vị trí từ, số vừa đếm). Chỉ nhận dãy tăng dần từng 1, từ hai số trở lên, không quá [total].
List<(int, int)> countHits(String say, int total) {
  final words = say.toLowerCase().split(RegExp(r'\s+')), v = [for (final w in words) () { final x = w.replaceAll(RegExp(r'[^0-9a-zà-ỹđ]'), ''), k = _count.indexOf(x); return k > 0 ? k : int.tryParse(x) ?? -1; }()];
  var best = <(int, int)>[];
  for (var a = 0; a < v.length; a++) {
    if (v[a] < 1) continue;
    final run = [(a, v[a])];
    while (a + 1 < v.length && v[a + 1] == v[a] + 1) { a++; run.add((a, v[a])); }
    if (run.length > 1 && run.length > best.length && run.last.$2 <= total) best = run;
  }
  return best;
}

const teachNext = 'Mình nghỉ một chút, rồi học tiếp bài sau nhé.';
const teachEnd = 'Buổi học hôm nay kết thúc rồi. Hẹn gặp lại bé ở buổi học sau!';

/// Dạy lần lượt các bài, không cần bấm gì.
List<Beat> teachAll(List<Lesson> ls) => [
      for (final (i, l) in ls.indexed) ...[
        ...teachLesson(l),
        Beat(Page(Part.bye, l, 'Hết bài'), i < ls.length - 1 ? teachNext : teachEnd, i < ls.length - 1 ? 5 : 0),
      ],
    ];

const reviewHello = ['Chào bé yêu! Mình cùng ôn lại các bài đã học nhé.', 'Cô đọc câu hỏi, bé trả lời thật to nhé.'];
const reviewHalf = 'Bé đã làm được một nửa rồi. Cố lên nào!';
const reviewEnd = 'Bé đã ôn tập xong rồi. Bé giỏi lắm! Hẹn gặp lại bé nhé!';

/// Chọn tối đa [n] câu trong kho có tiếng của các bài đã học, không lặp.
/// Bài nào cũng có mặt nếu đủ chỗ, bài hay sai ([weight] cao) ra nhiều hơn, dễ trước khó sau.
List<(Lesson, Q)> voicedSet(List<Lesson> learned, int n, double Function(Lesson) weight, Random r) {
  final left = {for (final l in [...learned]..shuffle(r)) l: voicedQs(l, r)..shuffle(r)}, picked = <(Lesson, Q)>[];
  for (final e in left.entries) { if (picked.length < n && e.value.isNotEmpty) picked.add((e.key, e.value.removeLast())); }
  while (picked.length < n) {
    left.removeWhere((_, q) => q.isEmpty);
    if (left.isEmpty) break;
    var x = r.nextDouble() * left.keys.fold(0.0, (a, l) => a + weight(l));
    final l = left.keys.firstWhere((l) => (x -= weight(l)) <= 0, orElse: () => left.keys.last);
    picked.add((l, left[l]!.removeLast()));
  }
  // Câu cùng bài đứng cạnh nhau để không phải đọc lại bài đọc.
  final order = {for (final (i, l) in learned.indexed) l: i};
  picked.sort((a, b) => a.$1.stage != b.$1.stage ? a.$1.stage - b.$1.stage : a.$1 != b.$1 ? order[a.$1]! - order[b.$1]! : (a.$2.fig is StoryFig && b.$2.fig is StoryFig) ? (a.$2.fig as StoryFig).title.compareTo((b.$2.fig as StoryFig).title) : bankQs(a.$1).indexOf(a.$2) - bankQs(b.$1).indexOf(b.$2));
  return picked;
}

/// Tự ôn tập: hỏi rồi tự đọc đáp án.
List<Beat> teachReview(List<Lesson> learned, int n, double Function(Lesson) weight, Random r) {
  final picked = voicedSet(learned, n, weight, r);
  if (picked.isEmpty) return [];
  final out = <Beat>[], told = <String>{}, hello = Page(Part.hello, picked.first.$1, 'Ôn tập hôm nay', title: 'Ôn tập hôm nay');
  for (final s in reviewHello) { out.add(Beat(hello, s, 1.5)); }
  for (final (i, (l, q)) in picked.indexed) {
    final p = Page(Part.ask, l, 'Câu ${i + 1} trên ${picked.length}', q: q);
    if (picked.length >= 8 && i == picked.length ~/ 2) out.add(Beat(p, reviewHalf, 1));
    _ask(out, p, q, told);
  }
  out.add(Beat(Page(Part.bye, picked.last.$1, 'Hết bài'), reviewEnd, 1));
  return out;
}

List<Beat> _bankBeats(Lesson l) { final out = <Beat>[], told = <String>{}; for (final q in bankQs(l)) { _ask(out, Page(Part.ask, l, '', q: q), q, told); } return out; }

/// Mọi lời cần thu thành mp3.
Set<String> allSay() => {for (final l in lessons) ...[for (final b in teachLesson(l)) b.say, for (final b in _bankBeats(l)) b.say, for (final q in bankQs(l)) if (q.why.isNotEmpty) whySay(l, q)], ...quizSay, teachNext, teachEnd, ...reviewHello, reviewHalf, reviewEnd};

/// Tên file mp3 tính từ lời đọc: đổi lời thì đổi tên nên không bao giờ nghe nhầm bản cũ.
String clipName(String text) {
  int h(int m) => text.codeUnits.fold(m, (a, c) => (a * m + c) % 2147483647);
  return h(131).toRadixString(36).padLeft(6, '0') + h(257).toRadixString(36).padLeft(6, '0');
}
String clipUrl(String text) => 'voice/${clipName(text)}.mp3';
