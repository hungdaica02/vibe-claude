import 'dart:math';
import 'data/bank_seeds.dart';
import 'data/lessons.dart';
import 'data/model.dart';
import 'data/teach_talk.dart';
import 'data/viet_word.dart';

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
List<Q> sampleQs(Lesson l) => _bank(l).$2;
List<Item> _samples(Lesson l) {
  final all = practiceSet(l, 15, SameRandom(l.id), base: true), seen = <String>{}, out = <Item>[];
  for (var k = 0; k < 5; k++) {
    for (final i in all.skip(k * all.length ~/ 5).take((all.length / 5).ceil())) {
      if (seen.add('${i.q.spoken}|${i.q.answer}')) { out.add(i); break; }
    }
  }
  return out;
}

final _banks = <String, (List<Q>, List<Q>)>{};
/// Bài âm, vần: giọng tạm đọc chưa chuẩn âm nên không dùng.
bool onlyBestVoice(Lesson l) => l.subject == Subject.tv && l.stage <= 6;
const practiceSize = 30; // số câu một lượt luyện tập
const exampleSize = 5, exerciseSize = 20; // số ví dụ và bài tập trong một buổi tự dạy
/// Kho câu có tiếng thu sẵn của bài: khoảng 25 câu gồm cả các câu làm mẫu, từ dễ đến khó.
List<Q> bankQs(Lesson l) => _bank(l).$1;

/// (kho câu, các câu làm mẫu). Chọn kho phải thử hàng nghìn câu nên rất chậm trên tivi:
/// [bankSeeds] ghi sẵn từng câu được chọn, ở đây chỉ dựng lại. Test "công thức kho câu" tạo và kiểm tra file đó.
(List<Q>, List<Q>) _bank(Lesson l) => _banks.putIfAbsent(l.id, () {
      final s = bankSeeds[l.id] ?? makeSeeds(l), gens = l.all, all = <Q>[], first = <Q>[];
      for (var k = 0; k < s.length; k += 2) {
        final q = gens[s[k].abs() - 1](SameRandom.at(s[k + 1]));
        all.add(q);
        if (s[k] < 0) first.add(q);
      }
      return (all, first);
    });

/// Mỗi câu hai số: dạng câu tính từ 1 (âm nếu là câu làm mẫu), trạng thái ngẫu nhiên.
List<int> makeSeeds(Lesson l) => [for (final (i, sample) in _choose(l)) ...[sample ? -i.gen - 1 : i.gen + 1, i.seed]];
List<(Item, bool)> _choose(Lesson l) {
      String id(Item i) => '${i.q.spoken}|${i.q.answer}';
      final base = _samples(l), seen = {for (final q in base) id(q)}, parts = base.length;
      List<List<Item>> cut(List<Item> all, int n) => [for (var k = 0; k < parts; k++) all.skip(k * all.length ~/ parts).take(all.length ~/ parts).where((q) => seen.add(id(q))).take(n).toList()];
      final old = cut(practiceSet(l, 60, SameRandom('${l.id}+'), base: true), 2);
      final more = cut(practiceSet(l, 200, SameRandom('${l.id}++')), 99), need = exampleSize + exerciseSize - parts - old.fold(0, (a, x) => a + x.length);
      // Chia đều phần còn thiếu cho các mức khó; mức nào hết câu thì lấy bù ở mức khác.
      final take = List.filled(parts, 0);
      for (var left = need, moved = true; left > 0 && moved;) { moved = false; for (var k = 0; k < parts && left > 0; k++) { if (take[k] < more[k].length) { take[k]++; left--; moved = true; } } }
      return [for (var k = 0; k < parts; k++) ...[(base[k], true), for (final q in old[k].followedBy(more[k].take(take[k]))) (q, false)]];
}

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
  final out = [...bankQs(l), if (recorded != null) for (final i in practiceSet(l, 80, r)) i.q].where((q) => voicedQ(l, q) && seen.add('${q.key}|${q.answer}')).toList();
  return out.isEmpty ? [...bankQs(l)] : out; // bài chưa thu tiếng: vẫn hỏi, chỉ có chữ
}

/// Lời đọc một câu trong phần luyện tập, trùng với lời đã thu nếu câu nằm trong kho.
String askSay(Lesson l, Q q) => teachSay(l, q.say ?? q.text);
String whySay(Lesson l, Q q) => teachSay(l, q.why);
/// Lời giải nếu đã thu, không thì chỉ đọc đáp án.
String endSay(Lesson l, Q q) => heard(whySay(l, q)) ? whySay(l, q) : answerSay(l, q);
const quizSay = ['Đúng rồi!', 'Chưa đúng, bé thử lại nhé', 'Tuyệt vời!', 'Bé làm xong rồi!', 'Bé giỏi quá!'];

/// Bài đọc đi kèm câu hỏi chỉ đọc lần đầu gặp.
void _tell(List<Beat> out, Page p, Q q, Set<String> told) {
  if (q.fig case StoryFig f when told.add(f.title)) out.add(Beat(p, teachSay(p.lesson, '${f.title}. ${f.text}'), 1.5, show: 'Bé nghe cô đọc bài'));
}
bool _sameWhy(Lesson l, Q q) => q.why.isEmpty || q.why.startsWith('Đáp án') || teachSay(l, q.why).replaceAll('.', '') == teachSay(l, q.answer).replaceAll('.', '');

/// Một câu hỏi: đọc câu, chờ bé nghĩ, rồi đọc đáp án. Bài đọc chỉ đọc lần đầu gặp ([told]).
void _ask(List<Beat> out, Page p, Q q, Set<String> told) {
  final l = p.lesson;
  _tell(out, p, q, told);
  out.add(Beat(p, teachSay(l, q.say ?? q.text), .5, show: 'Bé nghe câu hỏi nhé'));
  out.add(Beat(p, 'Bé suy nghĩ rồi trả lời nhé.', 6, think: true));
  out.add(Beat(p, answerSay(l, q), 1, answer: true, show: 'Đáp án đây rồi'));
  // Lời giải chỉ lặp lại đáp án thì không đọc nữa.
  if (_sameWhy(l, q)) { out.add(Beat(p, 'Bé trả lời đúng không nào?', 2, answer: true)); } else { out.add(Beat(p, teachSay(l, q.why), 2.5, answer: true, show: q.why)); }
}

/// Cô giảng từng thẻ.
void _tips(List<Beat> out, Lesson l, List<String>? talk, Set<String> told) {
  final n = l.tips.length;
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
}
/// Phần giảng đã thu đủ tiếng chưa. Không dựng cả bài vì bảng bài học hỏi cho hàng chục bài một lúc.
bool tipsHeard(Lesson l) {
  final out = <Beat>[];
  _tips(out, l, l.talk ?? teachTalk[l.id], {});
  return out.every((b) => heard(b.say));
}

/// Kịch bản dạy trọn một bài.
List<Beat> teachLesson(Lesson l) {
  final out = <Beat>[], talk = l.talk ?? teachTalk[l.id];
  final hello = Page(Part.hello, l, 'Bài học hôm nay');
  out.add(Beat(hello, teachSay(l, 'Chào bé yêu! Hôm nay cô và bé cùng học bài: ${l.title}.'), 1.5, show: 'Chào bé yêu! Hôm nay cô và bé cùng học bài: ${l.title}.'));
  out.add(Beat(hello, 'Bé ngồi ngay ngắn, nhìn lên màn hình và lắng nghe cô nhé.', 2));
  final told = <String>{};
  _tips(out, l, talk, told);
  final (show, work) = lessonQs(l);
  // Ví dụ: cô đọc đề rồi giải luôn.
  for (final (i, q) in show.indexed) {
    final p = Page(Part.ask, l, 'Ví dụ ${i + 1} trên ${show.length}', q: q);
    if (i == 0) out.add(Beat(p, exampleSay[0], 1));
    _tell(out, p, q, told);
    out.add(Beat(p, teachSay(l, q.say ?? q.text), .5, show: 'Cô làm mẫu, bé xem nhé'));
    out.add(Beat(p, exampleSay[1], 2));
    if (!_sameWhy(l, q)) out.add(Beat(p, teachSay(l, q.why), 1.5, answer: true, show: q.why));
    out.add(Beat(p, answerSay(l, q), 2.5, answer: true, show: 'Đáp án đây rồi'));
  }
  _recap(out, l, 'Nhớ lại', exampleSay[2]);
  // Bài tập: hỏi, chờ bé nghĩ, rồi chữa.
  for (final (i, q) in work.indexed) {
    final p = Page(Part.ask, l, 'Bài tập ${i + 1} trên ${work.length}', q: q);
    if (i == 0) out.add(Beat(p, exampleSay[3], 1));
    if (work.length >= 8 && i == work.length ~/ 2) out.add(Beat(p, reviewHalf, 2));
    _ask(out, p, q, told);
  }
  // Làm lại các ví dụ lúc đầu, lần này bé tự trả lời.
  for (final (i, q) in show.indexed) {
    final p = Page(Part.ask, l, 'Làm lại ${i + 1} trên ${show.length}', q: q);
    if (i == 0) out.add(Beat(p, exampleSay[4], 1));
    _ask(out, p, q, told);
  }
  _recap(out, l, 'Ôn lại', 'Mình cùng ôn lại những điều vừa học nhé.');
  out.add(Beat(Page(Part.bye, l, 'Hết bài'), 'Bé đã học hết bài rồi. Bé giỏi lắm! Cô khen bé nào!', 3));
  return out;
}

/// Ôn các thẻ của bài; bài đọc thì bỏ qua, đọc lại cả bài sẽ quá dài.
void _recap(List<Beat> out, Lesson l, String label, String open) {
  final tips = [for (final t in l.tips) if (t.fig is! StoryFig) t];
  for (final (i, t) in tips.indexed) {
    final p = Page(Part.recap, l, '$label ${i + 1} trên ${tips.length}', tip: t);
    if (i == 0) out.add(Beat(p, open, 1));
    out.add(Beat(p, tipSay(l, t), 2, show: open));
  }
}

const exampleSay = [
  'Bây giờ cô làm mẫu vài ví dụ. Bé xem cô làm nhé.', 'Bé xem cô giải nhé.', 'Trước khi làm bài tập, mình cùng nhớ lại bài nhé.',
  'Đến lượt bé làm bài tập rồi. Bé trả lời thật to nhé.', 'Mình cùng làm lại các ví dụ lúc đầu nhé. Lần này bé tự trả lời.',
];

/// Ví dụ và bài tập của bài: ưu tiên câu đã đủ tiếng, từ dễ đến khó.
(List<Q>, List<Q>) lessonQs(Lesson l) {
  final ok = [for (final q in bankQs(l)) if (voicedQ(l, q)) q], all = ok.length < 3 ? bankQs(l) : ok, first = {for (final q in sampleQs(l)) q};
  final show = [for (final q in all) if (first.contains(q)) q].take(exampleSize).toList();
  if (show.isEmpty) show.addAll(all.take(3));
  return (show, [for (final q in all) if (!show.contains(q)) q].take(exerciseSize).toList());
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
Set<String> allSay() => {...exampleSay, reviewHalf, for (final l in lessons) ...[for (final b in teachLesson(l)) b.say, for (final b in _bankBeats(l)) b.say, for (final q in bankQs(l)) if (q.why.isNotEmpty) whySay(l, q)], ...quizSay, teachNext, teachEnd, ...reviewHello, reviewEnd};

/// Tên file mp3 tính từ lời đọc: đổi lời thì đổi tên nên không bao giờ nghe nhầm bản cũ.
String clipName(String text) {
  int h(int m) => text.codeUnits.fold(m, (a, c) => (a * m + c) % 2147483647);
  return h(131).toRadixString(36).padLeft(6, '0') + h(257).toRadixString(36).padLeft(6, '0');
}
String clipUrl(String text) => 'voice/${clipName(text)}.mp3';
