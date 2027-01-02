import 'dart:math';
import 'data.dart';

enum Skill {
  nghe('Nghe', 'ear'), noi('Nói', 'microphone'), doc('Đọc', 'blue_book'), viet('Viết', 'pencil');
  const Skill(this.label, this.art);
  final String label, art;
}

enum Kind { choose, order, type, speak }

/// Một câu bài tập. [id] cố định theo nội dung, để biết câu nào đã hỏi rồi.
class Task {
  final Skill skill;
  final Kind kind;
  final int level; // 0 dễ nhất, 4 khó nhất
  final String id, prompt, answer;
  final String? sound, passage, hint;
  final Word? pic;
  final List<String> options;
  const Task(this.skill, this.kind, this.level, this.id, this.prompt, this.answer,
      {this.sound, this.passage, this.hint, this.pic, this.options = const []});
}

/// Phần nội dung dùng để ra đề: cả bài, hoặc một bài học hôm nay.
class Source {
  final List<Word> words;
  final List<Sentence> sents;
  final List<List<String>> qs;
  final List<Reading> reads;
  const Source({this.words = const [], this.sents = const [], this.qs = const [], this.reads = const []});
  factory Source.unit(Unit u) => Source(words: u.words, sents: u.sents, qs: u.qs, reads: u.reads);
  factory Source.all(Iterable<Source> l) => Source(
      words: {for (final s in l) ...s.words}.toList(), sents: {for (final s in l) ...s.sents}.toList(),
      qs: {for (final s in l) ...s.qs}.toList(), reads: {for (final s in l) ...s.reads}.toList());
}

final _vietnamese = RegExp('[àáảãạăằắẳẵặâầấẩẫậđèéẻẽẹêềếểễệìíỉĩịòóỏõọôồốổỗộơờớởỡợùúủũụưừứửữựỳýỷỹỵ]', caseSensitive: false);
Iterable<String> linesOf(String passage) => RegExp(r'[^.!?]+[.!?]').allMatches(passage).map((m) => m[0]!.trim());
String ttsOf(String s) => 'tts:${s.replaceAll(RegExp('_+'), ' ')}';

/// Chữ thường, bỏ dấu câu, để chấm bài gõ và bài nói.
String plain(String s) => s.toLowerCase().replaceAll('’', "'").replaceAll(RegExp(r"[^a-z0-9' ]"), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

List<String> orderTokens(String s) => s.split(RegExp(r'\s+')).where((t) => t.isNotEmpty && RegExp('[A-Za-z0-9]').hasMatch(t)).toList();

/// Độ giống nhau 0..1 giữa câu máy nghe được và câu mẫu, tính theo từ đúng thứ tự.
double similarity(String heard, String target) {
  final t = plain(target).split(' ');
  var best = 0.0;
  for (final alt in heard.split('|')) {
    final h = plain(alt).split(' ');
    if (plain(alt).replaceAll(' ', '') == plain(target).replaceAll(' ', '')) return 1;
    final d = List.generate(h.length + 1, (_) => List.filled(t.length + 1, 0));
    for (var i = 1; i <= h.length; i++) {
      for (var j = 1; j <= t.length; j++) {
        d[i][j] = h[i - 1] == t[j - 1] ? d[i - 1][j - 1] + 1 : max(d[i - 1][j], d[i][j - 1]);
      }
    }
    best = max(best, d[h.length][t.length] / max(t.length, h.length));
  }
  return best;
}

/// Ngân hàng bài tập: mọi câu hỏi có thể ra từ [s]. [pool] là từ của cả lớp, để lấy đáp án gây nhiễu.
List<Task> buildBank(Source s, List<Word> pool, Random r) {
  final out = <Task>[];
  List<String> wrong(Word w, String Function(Word) f) {
    final o = <String>[];
    final right = f(w).toLowerCase();
    for (var i = 0; i < 60 && o.length < 3; i++) {
      final x = pool[r.nextInt(pool.length)];
      final v = f(x);
      if (v.toLowerCase() != right && x.vi != w.vi && x.say.toLowerCase() != w.say.toLowerCase() && !o.any((y) => y.toLowerCase() == v.toLowerCase())) o.add(v);
    }
    return o;
  }
  List<String> mix(String a, List<String> b) => [a, ...b]..shuffle(r);

  for (final w in s.words) {
    final id = w.en;
    final long = w.say.length > 9 || w.say.contains(' ');
    out.add(Task(Skill.nghe, Kind.choose, 0, 'nv|$id', 'Nghe rồi chọn nghĩa đúng', w.vi, sound: w.sound, options: mix(w.vi, wrong(w, (x) => x.vi)), hint: w.say));
    out.add(Task(Skill.nghe, Kind.choose, 1, 'nt|$id', 'Nghe rồi chọn từ đúng', w.say, sound: w.sound, options: mix(w.say, wrong(w, (x) => x.say)), hint: w.vi));
    out.add(Task(Skill.doc, Kind.choose, long ? 1 : 0, 'dv|$id', '"${w.say}" nghĩa là gì?', w.vi, options: mix(w.vi, wrong(w, (x) => x.vi))));
    out.add(Task(Skill.doc, Kind.choose, long ? 1 : 0, 'dt|$id', w.image == null ? 'Từ nào là "${w.vi}"?' : 'Đây là gì?', w.say, pic: w.image == null ? null : w, options: mix(w.say, wrong(w, (x) => x.say)), hint: w.vi));
    out.add(Task(Skill.noi, Kind.speak, long ? 2 : 0, 'no|$id', w.say, w.say, sound: w.sound, hint: w.vi));
    if (w.spellable) {
      final spots = [for (var i = 0; i < w.en.length; i++) if (RegExp('[a-z]').hasMatch(w.en[i])) i];
      if (spots.length > 2) {
        final i = spots[r.nextInt(spots.length)], c = w.en[i];
        final near = ('aeiou'.contains(c) ? 'aeiou' : 'bcdfghklmnprstvwy').split('')..remove(c)..shuffle(r);
        out.add(Task(Skill.viet, Kind.choose, 1, 'vc|$id', '${w.en.replaceRange(i, i + 1, '_')}  (${w.vi})', c, options: mix(c, near.take(3).toList()), sound: w.sound, hint: w.en));
      }
      out.add(Task(Skill.viet, Kind.type, long ? 3 : 2, 'vg|$id', 'Viết từ tiếng Anh: ${w.vi}', w.en, sound: w.sound, hint: '${w.en[0]}${w.en.substring(1).replaceAll(RegExp('[A-Za-z]'), ' _')}'));
    }
  }
  final all = s.sents;
  for (final (en, vi) in all) {
    final t = orderTokens(en);
    if (t.length > 2 && t.length < 13) out.add(Task(Skill.viet, Kind.order, t.length > 6 ? 3 : 2, 'vx|$en', 'Xếp thành câu: $vi', t.join(' '), options: [...t]..shuffle(r), sound: ttsOf(en)));
    final other = [for (final x in all) if (x.$1 != en && x.$2 != vi) x]..shuffle(r);
    if (other.length > 1) {
      out.add(Task(Skill.nghe, Kind.choose, 2, 'nc|$en', 'Nghe rồi chọn câu đúng', en, sound: ttsOf(en), options: mix(en, [for (final x in other.take(3)) x.$1]), hint: vi));
      out.add(Task(Skill.doc, Kind.choose, 1, 'dc|$en', en, vi, options: mix(vi, {for (final x in other.take(3)) x.$2}.toList()), sound: ttsOf(en)));
    }
    if (t.length > 2 && t.length < 10) out.add(Task(Skill.nghe, Kind.type, 4, 'ng|$en', 'Nghe rồi viết lại câu', en, sound: ttsOf(en), hint: vi));
    out.add(Task(Skill.noi, Kind.speak, t.length > 5 ? 2 : 1, 'nn|$en', en, en, sound: ttsOf(en), hint: vi));
  }
  for (final q in s.qs) {
    final full = q[0].contains('_') && !_vietnamese.hasMatch(q[0]) ? q[0].replaceFirst(RegExp('_+'), q[1]) : null;
    out.add(Task(Skill.doc, Kind.choose, 2, 'qs|${q[0]}', q[0], q[1], options: [...q.skip(1)]..shuffle(r), hint: full, sound: full == null ? null : ttsOf(full)));
  }
  for (final p in s.reads) {
    for (final q in p.qs) {
      out.add(Task(Skill.doc, Kind.choose, 2, 'rd|${p.text}|${q[0]}', q[0], q[1], passage: p.text, options: [...q.skip(1)]..shuffle(r)));
      out.add(Task(Skill.nghe, Kind.choose, 3, 'rn|${p.text}|${q[0]}', 'Nghe đoạn văn: ${q[0]}', q[1], sound: 'tts:${p.text}', options: [...q.skip(1)]..shuffle(r), hint: p.text));
    }
    for (final line in linesOf(p.text)) {
      final n = orderTokens(line).length;
      if (n > 3 && n < 13 && s.sents.every((x) => x.$1 != line)) out.add(Task(Skill.noi, Kind.speak, n > 7 ? 3 : 2, 'nd|$line', line, line, sound: ttsOf(line)));
    }
  }
  return out;
}

/// Chọn [count] câu từ ngân hàng: chia đều các kĩ năng, ưu tiên câu chưa hỏi ([seen] xếp từ cũ đến mới),
/// không quá khó so với [level], rồi xếp từ dễ đến khó. Ngân hàng ít hơn [count] thì quay vòng lại.
List<Task> pickTasks(List<Task> bank, int count, int level, Random r, {List<String> seen = const [], List<Skill> skills = Skill.values}) {
  final age = {for (final (i, k) in seen.indexed) k: i + 1};
  final queues = <Skill, List<Task>>{};
  for (final k in skills) {
    var l = bank.where((t) => t.skill == k && t.level <= level).toList();
    if (l.isEmpty) l = bank.where((t) => t.skill == k).toList();
    if (l.isEmpty) continue;
    l.shuffle(r);
    final at = {for (final (i, t) in l.indexed) t: i};
    l.sort((a, b) { final c = (age[a.id] ?? 0).compareTo(age[b.id] ?? 0); return c != 0 ? c : at[a]!.compareTo(at[b]!); });
    queues[k] = l;
  }
  if (queues.isEmpty || count <= 0) return [];
  final out = <Task>[], next = {for (final k in queues.keys) k: 0};
  // Nói chiếm ít hơn vì mỗi câu lâu hơn.
  final turns = [for (final k in const [Skill.nghe, Skill.doc, Skill.viet, Skill.nghe, Skill.doc, Skill.viet, Skill.noi]) if (queues.containsKey(k)) k];
  for (var i = 0; out.length < count; i++) {
    var k = turns[i % turns.length];
    if (next[k]! >= queues[k]!.length) k = queues.keys.firstWhere((x) => next[x]! < queues[x]!.length, orElse: () => k);
    if (next[k]! >= queues[k]!.length) { for (final x in next.keys.toList()) { next[x] = 0; } }
    out.add(queues[k]![next[k]!]);
    next[k] = next[k]! + 1;
  }
  final at = {for (final (i, t) in out.indexed) t: i};
  return out..sort((a, b) => a.level != b.level ? a.level - b.level : at[a]! - at[b]!);
}

/// Mức khó nhất cho phép theo lớp và số bài đã học: tăng chậm, tối đa 4.
int levelFor(int grade, int lesson) => min(4, (grade <= 2 ? 1 : grade <= 5 ? 2 : 3) + lesson ~/ 6);
