import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'daily.dart';
import 'data.dart';
import 'tasks.dart';

/// Trạng thái màn hình khi một lời giảng đang phát.
enum Cue { talk, turn, think, reveal }

/// Một lời giảng: đọc [text] rồi nghỉ [wait] mili giây. Chữ rỗng thì chỉ nghỉ.
class Say {
  final String lang, text;
  final int wait, mark;
  final double rate;
  final Cue cue;
  final String? asset; // bản thu có sẵn (từ lớp 1)
  const Say(this.lang, this.text, {this.wait = 600, this.mark = -1, this.rate = 1, this.cue = Cue.talk, this.asset});
  const Say.vi(String t, {int wait = 600, int mark = -1, Cue cue = Cue.talk}) : this('vi', t, wait: wait, mark: mark, cue: cue);
  const Say.rest(int wait, {int mark = -1, Cue cue = Cue.turn}) : this('', '', wait: wait, mark: mark, cue: cue);
  String get id => clipId(lang, text);
  /// Ước lượng thời gian đọc và nghỉ, tính bằng mili giây.
  int get ms => (text.isEmpty ? 0 : (450 + text.length * 72) ~/ rate) + wait;
}

int stepsMs(List<TeachStep> l) => l.fold(0, (a, s) => a + s.says.fold(0, (b, x) => b + x.ms));

/// Mã của một lời đọc: FNV-1a 32 bit, tính được đúng cả trên web (số nguyên 53 bit).
String clipId(String lang, String text) {
  var h = 0x811c9dc5;
  for (final b in utf8.encode('$lang|$text')) {
    h = (h ^ b) & 0xffffffff;
    h = (h * 403 + (h & 0xff) * 0x1000000) % 0x100000000;
  }
  return h.toRadixString(16).padLeft(8, '0');
}

enum Show { title, word, recap, sentence, reading, quiz }

/// Một màn của bài giảng.
class TeachStep {
  final Show show;
  final String part, title, sub, art;
  final List<Say> says;
  final Word? word;
  final List<Word> words;
  final List<String> lines; // câu của bài đọc, hoặc các đáp án
  final int answer;
  const TeachStep(this.show, this.part, this.says, {this.title = '', this.sub = '', this.art = '', this.word, this.words = const [], this.lines = const [], this.answer = -1});
}

final _viMarks = RegExp('[ăâđêôơưàáảãạằắẳẵặầấẩẫậèéẻẽẹềếểễệìíỉĩịòóỏõọồốổỗộờớởỡợùúủũụừứửữựỳýỷỹỵ]', caseSensitive: false);
bool isVi(String t) => _viMarks.hasMatch(t);

/// Nghĩa tiếng Việt đọc thành tiếng: bỏ chú thích trong ngoặc, dấu "/" đọc là "hoặc".
String spokenVi(String t) {
  var s = t.replaceAll(RegExp(r'\([^)]*\)|\[[^\]]*\]'), ' ');
  if (!RegExp(r'[\p{L}\d]', unicode: true).hasMatch(s)) s = t.replaceAll(RegExp(r'[()\[\]]'), ' ');
  s = s.split('=').firstWhere((x) => RegExp(r'\p{L}', unicode: true).hasMatch(x), orElse: () => s);
  s = s.replaceAll(RegExp(r'\s*/\s*'), ' hoặc ').replaceAll(RegExp(r'\s*[;:]\s*'), ', ').replaceAll(RegExp(r'…|\.{2,}'), ' ')
      .replaceAll(RegExp(r'["“”()\[\]]'), ' ').replaceAll(RegExp(r'\s+'), ' ').replaceAll(RegExp(r'\s+(?=[,.!?])'), '').trim();
  s = s.replaceAll(RegExp(r'^[,.\s-]+|[,.\s-]+$'), '');
  while (s.length > 110 && s.contains(',')) { s = s.substring(0, s.lastIndexOf(',')); }
  return s;
}

String _stop(String t) => RegExp(r'[.!?]$').hasMatch(t) ? t : '$t.';

List<String> sentencesOf(String text) {
  final out = <String>[];
  for (final p in text.trim().split(RegExp(r'\s*\n\s*|(?<=[.!?]["”’]?)\s+(?=["“‘A-Z0-9])'))) {
    if (p.trim().isEmpty) continue;
    if (out.isNotEmpty && RegExp(r'\b(Mr|Mrs|Ms|Dr|St|No)\.$').hasMatch(out.last)) { out.last = '${out.last} ${p.trim()}'; } else { out.add(p.trim()); }
  }
  return out;
}

bool _speakable(String t) => RegExp(r'[\p{L}\d]', unicode: true).hasMatch(t);

/// Đọc một đoạn có thể lẫn hai thứ tiếng: phần trong ngoặc kép đọc theo tiếng của nó.
List<Say> _mixed(String t, {int wait = 500}) {
  if (!isVi(t)) return [Say('en', t.trim(), wait: wait)];
  final out = <Say>[];
  var buf = '';
  void flush() { if (_speakable(buf)) out.add(Say.vi(spokenVi(buf), wait: 150)); buf = ''; }
  for (final (i, p) in t.split(RegExp('["“”]')).indexed) {
    if (i.isOdd && !isVi(p) && _speakable(p)) { flush(); out.add(Say('en', p.trim(), wait: 150)); } else { buf += ' $p '; }
  }
  flush();
  if (out.isEmpty) return out;
  final l = out.removeLast();
  return [...out, Say(l.lang, l.text, wait: wait)];
}

final _gap = RegExp('_{2,}');
final _hole = RegExp(r'^([A-Za-z]*)_([A-Za-z]*)\s*:');

List<Say> _ask(String q) {
  if (_hole.hasMatch(q)) return const [Say.vi('Từ này còn thiếu một chữ. Đó là chữ gì nhỉ?')];
  if (!_gap.hasMatch(q)) return _mixed(q);
  // Gợi ý tiếng Việt trong ngoặc đơn đọc riêng sau câu.
  final hint = RegExp(r'\(([^)]*)\)\s*$').firstMatch(q);
  final body = hint != null && isVi(hint[1]!) ? q.substring(0, hint.start) : q;
  final out = <Say>[];
  if (isVi(body)) {
    out.addAll(_mixed(body.replaceAll(_gap, 'từ nào').replaceAll(RegExp(r'từ nào\s*\.\s*$'), 'từ nào?')));
  } else {
    for (final p in body.split(_gap)) { if (_speakable(p)) out.add(Say('en', p.replaceFirst(RegExp(r'^[\s,.!?;:"]+'), '').trim(), wait: 800)); }
  }
  if (!identical(body, q)) out.add(Say.vi('Gợi ý: ${_stop(spokenVi(hint![1]!))}'));
  return out;
}

/// Câu hoàn chỉnh đọc lại sau khi hiện đáp án.
String? fullAnswer(String q, String a) {
  final h = _hole.firstMatch(q);
  if (h != null) return '${h[1]}$a${h[2]}';
  if (_gap.allMatches(q).length != 1 || a.contains('/')) return null;
  final t = q.replaceAll(RegExp(r'\s*\([^)]*\)\s*$'), '').replaceFirst(_gap, a).trim();
  return isVi(t) ? null : t[0].toUpperCase() + t.substring(1);
}

Say _word(Word w, {int wait = 900, double rate = 1, int mark = -1, Cue cue = Cue.talk}) =>
    Say('en', w.say, wait: wait, rate: rate, mark: mark, cue: cue, asset: w.own ? w.sound : null);

class TeachWriter {
  final Grade g;
  TeachWriter(this.g);
  late final ban = g.no > 5 ? 'em' : 'con';
  late final who = g.no > 5 ? 'Em' : 'Con';
  static const numbered = 400;

  /// [ex]: câu ví dụ, chỉ cho bài soạn kiểu cũ không có mẫu câu theo từ.
  TeachStep word(Word w, int i, int total, [Sentence? ex]) {
    final spell = g.no <= 5 && RegExp(r'^[A-Za-z]{2,7}$').hasMatch(w.say);
    return TeachStep(Show.word, 'Từ mới', word: w, title: 'Từ ${i + 1}/$total', lines: ex == null ? const [] : [ex.$1, ex.$2], [
      Say.vi('Từ số ${i + 1}.', wait: 300),
      _word(w, wait: 1100),
      if (_speakable(w.vi)) Say.vi('Nghĩa là: ${_stop(spokenVi(w.vi))}', wait: 800),
      _word(w, rate: .85),
      if (spell) ...[
        Say.vi('$who xem từng chữ cái nhé.', wait: 400),
        for (var k = 0; k < w.say.length; k++) Say('en', w.say[k].toUpperCase(), wait: 250, mark: k),
        _word(w),
      ],
      Say.vi('$who đọc theo cô nào.', wait: 300),
      for (final r in const [.85, 1.0]) ...[_word(w, rate: r, wait: 200), Say.rest(2400 + w.say.length * 60)],
      if (ex != null) ...[
        const Say.vi('Ví dụ.', wait: 300, mark: 100),
        Say('en', ex.$1, wait: 700, mark: 100), Say.vi('Nghĩa là: ${_stop(spokenVi(ex.$2))}', wait: 700, mark: 100), Say('en', ex.$1, rate: .85, wait: 1200, mark: 100),
      ],
      if (i % 3 == 2) Say.vi(i.isEven ? '$who giỏi lắm!' : 'Hay lắm! Mình học tiếp nhé.'),
    ]);
  }

  static const _sentWith = 'Mẫu câu với từ', _sentMore = 'Thêm một câu nữa nhé.';
  late final _sentAgain = 'Mình nghe lại các mẫu câu nhé. $who đọc theo cô.';

  /// [w] là từ của mẫu câu này; [more]: câu thứ hai của cùng từ đó.
  TeachStep sentence(Sentence s, int i, int total, {Word? w, bool more = false}) => TeachStep(Show.sentence, 'Mẫu câu', word: w, title: 'Mẫu câu ${i + 1}/$total', lines: [s.$1, s.$2], [
        if (more) const Say.vi(_sentMore, wait: 300)
        else if (w != null) ...[const Say.vi(_sentWith, wait: 150), _word(w)]
        else const Say.vi('Nghe mẫu câu này nhé.', wait: 300),
        Say('en', s.$1, wait: 900), Say.vi('Nghĩa là: ${_stop(spokenVi(s.$2))}', wait: 900),
        Say.vi('Nghe lại chậm hơn, rồi $ban đọc theo nhé.', wait: 300),
        for (final r in const [.8, .9]) ...[Say('en', s.$1, rate: r, wait: 200), Say.rest(2200 + s.$1.length * 75)],
      ]);

  List<TeachStep> reading(Reading r) {
    final l = sentencesOf(r.text);
    return [
      TeachStep(Show.reading, 'Bài đọc', lines: l, title: 'Nghe cả bài', [
        Say.vi('Trước tiên, $ban nghe cô đọc cả bài nhé.'),
        for (final (i, s) in l.indexed) Say('en', s, mark: i, wait: 600),
      ]),
      TeachStep(Show.reading, 'Bài đọc', lines: l, title: 'Đọc theo từng câu', [
        Say.vi('Bây giờ $ban đọc theo từng câu nhé.'),
        for (final (i, s) in l.indexed) ...[Say('en', s, mark: i, rate: .85, wait: 200), Say.rest(1800 + s.length * 75, mark: i)],
      ]),
      for (final (i, q) in r.qs.indexed) quiz(q, i, 'Bài đọc'),
    ];
  }

  TeachStep quiz(List<String> q, int i, String part) {
    final opts = [...q.skip(1)]..sort((a, b) => clipId('o', '${q[0]}$a').compareTo(clipId('o', '${q[0]}$b')));
    final full = fullAnswer(q[0], q[1]);
    final k = opts.indexOf(q[1]);
    Say opt(String o, {int wait = 500, int mark = -1, Cue cue = Cue.talk}) => Say(isVi(o) ? 'vi' : 'en', isVi(o) ? spokenVi(o) : o, wait: wait, mark: mark, cue: cue);
    return TeachStep(Show.quiz, part, title: q[0], sub: full ?? '', lines: opts, answer: k, [
      _no(i),
      ..._ask(q[0]),
      for (final (j, o) in opts.indexed) opt(o, mark: j),
      Say.vi('$who chọn đáp án nào?', wait: 0, cue: Cue.think),
      const Say.rest(6000, cue: Cue.think),
      const Say.vi('Đáp án đúng là:', wait: 200, cue: Cue.reveal),
      opt(q[1], wait: 800, cue: Cue.reveal),
      if (full != null && full != q[1]) Say('en', full, wait: 1500, cue: Cue.reveal),
    ]);
  }

  static const counted = 50;
  Say _no(int i) => Say.vi(i < counted ? 'Câu số ${i + 1}.' : 'Câu tiếp theo.', wait: 300);
  static const _askWord = 'Từ nào có nghĩa như sau?', _askMeaning = 'Nghe từ này, rồi chọn nghĩa đúng nhé.', _askSay = 'Nói câu này bằng tiếng Anh nhé.';
  late final _reviewHello = 'Chào $who! Mình cùng ôn lại các bài đã học nhé.';
  late final _reviewHow = 'Cô đọc câu hỏi, $ban nghĩ rồi nói to đáp án nhé.';
  late final _reviewEnd = 'Ôn xong rồi! $who nhớ bài giỏi lắm.';

  /// Cho nghĩa, tìm từ tiếng Anh. [others] là các từ gây nhiễu, cũng lấy từ bài đã học.
  TeachStep wordQuiz(Word w, List<Word> others, int i, Random r) {
    final opts = [w, ...others]..shuffle(r);
    return TeachStep(Show.quiz, 'Ôn từ', title: w.vi, word: w, lines: [for (final o in opts) o.en], answer: opts.indexOf(w), [
      _no(i), const Say.vi(_askWord, wait: 300), Say.vi('Nghĩa là: ${_stop(spokenVi(w.vi))}', wait: 800),
      for (final (j, o) in opts.indexed) _word(o, mark: j, wait: 600),
      const Say.rest(6000, cue: Cue.think),
      const Say.vi('Đáp án đúng là:', wait: 200, cue: Cue.reveal), _word(w, cue: Cue.reveal), _word(w, rate: .85, wait: 1500, cue: Cue.reveal),
    ]);
  }

  /// Nghe từ tiếng Anh, chọn nghĩa.
  TeachStep meaningQuiz(Word w, List<Word> others, int i, Random r) {
    final opts = [w, ...others]..shuffle(r);
    return TeachStep(Show.quiz, 'Ôn nghe', title: w.en, lines: [for (final o in opts) o.vi], answer: opts.indexOf(w), [
      _no(i), const Say.vi(_askMeaning, wait: 300), _word(w), _word(w, rate: .85, wait: 400),
      const Say.rest(7000, cue: Cue.think),
      const Say.vi('Đáp án đúng là:', wait: 200, cue: Cue.reveal), _word(w, cue: Cue.reveal), Say.vi('Nghĩa là: ${_stop(spokenVi(w.vi))}', wait: 1500, cue: Cue.reveal),
    ]);
  }

  /// Cho câu tiếng Việt, tự nói câu tiếng Anh; câu đúng hiện ra sau.
  TeachStep recall(Sentence s, int i) => TeachStep(Show.sentence, 'Ôn nói', title: 'Nói bằng tiếng Anh', lines: [s.$1, s.$2], answer: 0, [
        _no(i), const Say.vi(_askSay, wait: 300), Say.vi('Nghĩa là: ${_stop(spokenVi(s.$2))}', wait: 500),
        Say.rest(5000 + s.$1.length * 80, cue: Cue.think),
        const Say.vi('Đáp án đúng là:', wait: 200, cue: Cue.reveal), Say('en', s.$1, wait: 900, cue: Cue.reveal),
        Say('en', s.$1, rate: .85, wait: 200, cue: Cue.reveal), Say.rest(2200 + s.$1.length * 75),
      ]);

  /// Bài ôn tự chạy: rút [count] câu từ các bài đã học, câu chưa gặp ra trước.
  /// Bài trong [due] (đến hạn theo lịch nhớ) được hỏi trước.
  Review review(List<Lesson> learned, int count, Set<String> seen, Random r, {Set<int> due = const {}}) {
    final s = Source.all([for (final l in learned) l.source(g)]);
    final words = s.words.where((w) => _speakable(w.vi)).toList();
    final near = {for (final w in words) w: [for (final o in words) if (o.say.toLowerCase() != w.say.toLowerCase() && spokenVi(o.vi) != spokenVi(w.vi)) o]};
    final pool = <(String, String, TeachStep Function(int))>[
      for (final w in words) if (near[w]!.length >= 2) ...[
        ('w|${w.en}', w.en, (i) => wordQuiz(w, _few(near[w]!, r), i, r)),
        ('m|${w.en}', w.en, (i) => meaningQuiz(w, _few(near[w]!, r), i, r)),
      ],
      for (final x in s.sents) ('s|${x.$1}', x.$1, (i) => recall(x, i)),
      for (final q in s.qs) ('q|${q[0]}', q[0], (i) => quiz(q, i, 'Ôn tập')),
    ]..shuffle(r);
    final from = <String, int>{}; // câu này thuộc bài nào, ưu tiên bài đến hạn
    for (final l in [...learned.where((l) => !due.contains(l.no)), ...learned.where((l) => due.contains(l.no))]) {
      for (final k in [...l.words, ...l.sents, ...l.qs]) { from[k] = l.no; }
    }
    bool urgent((String, String, TeachStep Function(int)) x) => due.contains(from[x.$2]);
    // Bài đến hạn trước, rồi câu chưa gặp lên trước, rồi tránh hỏi một từ hai lần khi còn từ khác.
    final asked = <String>{}, first = <(String, String, TeachStep Function(int))>[], later = <(String, String, TeachStep Function(int))>[];
    for (final x in [for (final u in [true, false]) for (final s in [false, true]) ...pool.where((x) => urgent(x) == u && seen.contains(x.$1) == s)]) { (asked.add(x.$2) ? first : later).add(x); }
    final picks = [...first, ...later].take(count).toList()..shuffle(r);
    return Review([
      _title('Ôn tập', 'crown', '${picks.length} câu từ ${learned.length} bài đã học', [Say.vi(_reviewHello), Say.vi(_reviewHow, wait: 900)]),
      for (final (i, x) in picks.indexed) x.$3(i),
      _title('Ôn xong rồi!', 'glowing_star', '${picks.length} câu', [Say.vi(_reviewEnd)]),
    ], [for (final x in picks) x.$1], {for (final x in picks) ?from[x.$2]});
  }

  static const _quizNow = 'Bây giờ mình đố lại bài vừa học nhé.', _onceMore = 'Mình học lại bài hôm nay một lần nữa nhé.';

  /// Một buổi học liền mạch khoảng [minutes] phút: ôn bài cũ, học bài hôm nay, đố lại bài vừa học.
  /// Bài hôm nay luôn dạy đủ, kể cả khi dài hơn thời gian đã chọn.
  Review session(Lesson today, List<Lesson> learned, int minutes, Set<String> seen, Set<int> due, Random r) {
    final budget = minutes * 60000, lesson = script(today), end = lesson.removeLast();
    var left = budget - stepsMs(lesson) - stepsMs([end]);
    final steps = <TeachStep>[];
    Review? warm;
    if (learned.isNotEmpty) {
      warm = review(learned, (left * .6 / 21000).round().clamp(3, 60), seen, r, due: due);
      steps..add(_title('Ôn bài cũ', 'crown', '${warm.ids.length} câu', [Say.vi(_reviewHello), Say.vi(_reviewHow, wait: 900)]))..addAll(warm.steps.sublist(1, warm.steps.length - 1));
      left -= stepsMs(steps);
    }
    steps.addAll(lesson);
    List<TeachStep> quizzes(int ms) => (review([today], max(3, (ms / 21000).round()), const {}, r).steps..removeAt(0)..removeLast());
    final more = quizzes(min(left, 420000));
    steps..add(_title('Đố lại bài mới', 'magic_wand', '${more.length} câu', const [Say.vi(_quizNow)]))..addAll(more);
    left -= stepsMs(more);
    if (left > stepsMs(lesson) * .8) {
      steps..add(_title('Học lại lần nữa', 'books', 'Bài số ${today.no}', const [Say.vi(_onceMore)]))..addAll(lesson.skip(1));
    }
    return Review([...steps, end], warm?.ids ?? const [], warm?.lessons ?? const {});
  }
  /// Hai từ gây nhiễu, không trùng chữ hay nghĩa với nhau.
  static List<Word> _few(List<Word> l, Random r) {
    final out = <Word>[];
    for (final w in [...l]..shuffle(r)) {
      if (out.every((o) => o.say.toLowerCase() != w.say.toLowerCase() && spokenVi(o.vi) != spokenVi(w.vi))) out.add(w);
      if (out.length == 2) break;
    }
    return out;
  }

  String _hello(int no) => no <= numbered ? 'Chào $ban! Hôm nay mình học bài số $no nhé.' : 'Chào $ban! Hôm nay mình học bài mới nhé.';
  String _count(String what, int n) => 'Hôm nay có $n $what.';
  static const _parts = ['một', 'hai', 'ba', 'bốn'];
  String _part(int i, String name) => 'Phần ${_parts[i]}: $name.';
  TeachStep _title(String part, String art, String sub, List<Say> says) => TeachStep(Show.title, part, says, title: part, sub: sub, art: art);

  List<TeachStep> script(Lesson l) {
    final s = l.source(g);
    final of = <String, Word>{for (final w in s.words.reversed) for (final x in g.examples(w)) x.$1: w}; // mẫu câu này của từ nào
    final covered = {for (final x in s.sents) ?of[x.$1]};
    var p = 0;
    return [
      _title('Bài số ${l.no}', 'sun_with_face', '${s.words.length} từ mới, ${s.sents.length} mẫu câu${s.reads.isEmpty ? '' : ', 1 bài đọc'}', [
        Say.vi(_hello(l.no)), Say.vi('$who chỉ cần nhìn màn hình, nghe cô đọc, rồi đọc theo nhé.', wait: 900)]),
      if (s.words.isNotEmpty) ...[
        _title('Từ mới', 'books', '${s.words.length} từ', [Say.vi(_part(p++, 'từ mới')), Say.vi(_count('từ mới', s.words.length))]),
        for (final (i, w) in s.words.indexed) word(w, i, s.words.length, covered.contains(w) ? null : g.examples(w).firstOrNull),
        TeachStep(Show.recap, 'Từ mới', words: s.words, title: 'Ôn lại từ mới', [
          Say.vi('Mình ôn lại các từ vừa học nhé. $who đọc theo cô.'),
          for (final (i, w) in s.words.indexed) ...[_word(w, mark: i, wait: 100), Say.rest(2000, mark: i)],
        ]),
      ],
      if (s.sents.isNotEmpty) ...[
        _title('Mẫu câu', 'speech_balloon', '${s.sents.length} câu', [Say.vi(_part(p++, 'mẫu câu')), Say.vi(_count('mẫu câu', s.sents.length))]),
        for (final (i, x) in s.sents.indexed) sentence(x, i, s.sents.length, w: of[x.$1], more: i > 0 && of[x.$1] != null && of[x.$1] == of[s.sents[i - 1].$1]),
        if (s.sents.length > 3) TeachStep(Show.reading, 'Mẫu câu', sub: 'list', title: 'Ôn lại mẫu câu', lines: [for (final x in s.sents) x.$1], [
          Say.vi(_sentAgain),
          for (final (i, x) in s.sents.indexed) ...[Say('en', x.$1, mark: i, wait: 200), Say.rest(1800 + x.$1.length * 75, mark: i)],
        ]),
      ],
      if (s.reads.isNotEmpty) ...[
        _title('Bài đọc', 'blue_book', 'Nghe, rồi đọc theo', [Say.vi(_part(p++, 'bài đọc'))]),
        for (final r in s.reads) ...reading(r),
      ],
      if (s.qs.isNotEmpty) ...[
        _title('Luyện tập', 'pencil', '${s.qs.length} câu đố', [Say.vi(_part(p++, 'luyện tập')), Say.vi('Cô đọc câu hỏi, $ban nghĩ rồi nói to đáp án nhé.')]),
        for (final (i, q) in s.qs.indexed) quiz(q, i, 'Luyện tập'),
      ],
      _title('Học xong rồi!', 'glowing_star', 'Bài số ${l.no}', [
        Say.vi('Hết bài rồi! Hôm nay $ban học giỏi lắm.'),
        const Say.vi('Nếu đã thuộc bài, bấm Đã học để sang bài mới. Chưa thuộc thì mai mình học lại nhé.')]),
    ];
  }

  /// Lời chào của 25 bài liên tiếp.
  List<Say> hellos(int group) => [for (var n = group * 25 + 1; n <= group * 25 + 25; n++) Say.vi(_hello(n))];

  /// Lời dùng chung cho mọi bài, nằm trong gói "chung".
  List<Say> common() => [
        Say.vi(_hello(numbered + 1)),
        for (var n = 1; n <= 12; n++) ...[Say.vi(_count('từ mới', n)), Say.vi(_count('mẫu câu', n)), Say.vi('Từ số $n.')],
        for (var i = 0; i <= counted; i++) _no(i),
        for (final t in [_askWord, _askMeaning, _askSay, _reviewHello, _reviewHow, _reviewEnd, _quizNow, _onceMore, _sentWith, _sentMore, _sentAgain]) Say.vi(t),
        for (var i = 0; i < 4; i++) for (final x in const ['từ mới', 'mẫu câu', 'bài đọc', 'luyện tập']) Say.vi(_part(i, x)),
        for (var c = 65; c < 91; c++) Say('en', String.fromCharCode(c)),
        // Lời cố định lấy từ chính các màn đã soạn, trừ phần riêng của từng bài.
        for (final x in script(Lesson(1, '2027-01-01', [for (final w in g.words.take(12)) w.en], [g.units[0].sents[0].$1], [g.units[0].qs[0][0]], [g.units[0].reads[0].text])))
          ...x.says.where((s) => s.lang == 'vi' && !_own(s.text)),
        const Say.vi('Từ này còn thiếu một chữ. Đó là chữ gì nhỉ?'),
        for (final t in ['$who xem từng chữ cái nhé.', 'Ví dụ.', '$who giỏi lắm!', 'Hay lắm! Mình học tiếp nhé.']) Say.vi(t),
      ];
  static bool _own(String t) => t.startsWith('Nghĩa là:') || t.startsWith('Gợi ý:') || t.startsWith('Chào ');
}

/// Một bài ôn tự chạy và mã các câu đã rút.
class Review {
  final List<TeachStep> steps;
  final List<String> ids;
  final Set<int> lessons; // các bài có câu được hỏi
  const Review(this.steps, this.ids, this.lessons);
}

/// Các gói giọng: mỗi gói gồm lời của khoảng 10 từ và mẫu câu của chúng, hoặc của câu, bài đọc, câu hỏi trong một bài.
/// Từ có ở nhiều bài thì thuộc bài đầu tiên, giống cách [Lesson.source] chọn.
class VoiceMap {
  final Grade g;
  static const chunk = 10; // gói nhỏ, vì mỗi bài chỉ cần 5 từ nằm ở nhiều gói
  late final _shared = 'c${g.no > 5 ? 2 : 1}';
  final packs = <String, List<Say>>{};
  final _word = <String, String>{}, _rest = <String, String>{}, byText = <String, String>{};
  VoiceMap(this.g) {
    final w = TeachWriter(g);
    packs[_shared] = w.common();
    for (var i = 0; i < TeachWriter.numbered ~/ 25; i++) { packs['${_shared}n$i'] = w.hellos(i); }
    for (final u in g.units) {
      for (final (i, x) in u.words.indexed) {
        if (_word.containsKey(x.en)) continue;
        _add(_word[x.en] = 'g${g.no}u${u.no}w${i ~/ chunk}', w.word(x, 0, 1));
      }
      final rest = 'g${g.no}u${u.no}c';
      for (final x in u.sents) { if (!_rest.containsKey(x.$1)) _add(_rest[x.$1] = rest, w.sentence(x, 0, 1)); }
      for (final x in u.qs) { if (!_rest.containsKey(x[0])) _add(_rest[x[0]] = rest, w.quiz(x, 0, '')); }
      for (final x in u.reads) { if (!_rest.containsKey(x.text)) { for (final s in w.reading(x)) { _add(_rest[x.text] = rest, s); } } }
      // Tên bài, tên chữ cái và đoạn nghe trong bài tập: để bấm loa ở đâu cũng có bản thu.
      for (final t in [u.title, u.letter, for (final q in u.qs) if (q[0].contains('=') && q[0].contains('_')) q[0].replaceFirst(RegExp('_+'), q[1]), for (final x in u.sents) ttsOf(x.$1).substring(4), for (final x in u.reads) ...linesOf(x.text)]) {
        (packs[rest] ??= []).addAll([for (final x in sentencesOf(t)) Say('en', x)]);
      }
    }
    for (final x in g.words) {
      for (final (i, s) in g.examples(x).indexed) {
        if (i == 0) _add(_word[x.en]!, w.word(x, 0, 1, s));
        if (!_rest.containsKey(s.$1)) _add(_rest[s.$1] = _word[x.en]!, w.sentence(s, 0, 1, w: x));
      }
    }
    final shared = {for (final s in packs.values.first) s.id};
    for (final s in packs.values.first) { if (s.lang == 'en') byText[s.text] = packs.keys.first; }
    for (final e in packs.entries.skip(1)) {
      final had = <String>{};
      e.value.removeWhere((s) => shared.contains(s.id) || !had.add(s.id));
      for (final s in e.value) { if (s.lang == 'en') byText.putIfAbsent(s.text, () => e.key); }
    }
  }
  void _add(String pack, TeachStep s) => (packs[pack] ??= []).addAll(s.says.where((x) => x.text.isNotEmpty));

  /// Các gói cần cho một bài ôn: gói chung và gói chứa từng lời.
  Set<String> ofSteps(List<TeachStep> steps) {
    final where = _where ??= {for (final e in packs.entries) for (final s in e.value) s.id: e.key};
    return {_shared, for (final t in steps) for (final s in t.says) if (s.text.isNotEmpty) ?where[s.id]};
  }
  Map<String, String>? _where;

  Set<String> of(Lesson l) => {
        _shared,
        if (l.no <= TeachWriter.numbered) '${_shared}n${(l.no - 1) ~/ 25}',
        for (final x in l.words) ?_word[x],
        for (final x in [...l.sents, ...l.qs, ...l.reads]) ?_rest[x],
      };
}

/// Một gói giọng: 4 byte độ dài mục lục, mục lục JSON {mã: [vị trí, độ dài]}, rồi các đoạn mp3 nối nhau.
Map<String, Uint8List> readPack(ByteData d) {
  final n = d.getUint32(0, Endian.little);
  final all = d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes);
  final index = jsonDecode(utf8.decode(all.sublist(4, 4 + n))) as Map<String, dynamic>;
  return {for (final e in index.entries) e.key: Uint8List.sublistView(all, 4 + n + (e.value[0] as int), 4 + n + (e.value[0] as int) + (e.value[1] as int))};
}

class Voices {
  static final _maps = <int, VoiceMap>{};
  static final _packs = <String, Map<String, Uint8List>>{};
  static VoiceMap map(Grade g) => _maps[g.no] ??= VoiceMap(g);

  static Future<void> _load(AssetBundle b, String p) async {
    if (_packs.containsKey(p)) return;
    for (var t = 0; ; t++) {
      try {
        _packs[p] = readPack(await b.load('assets/book/v/$p.bin').timeout(const Duration(seconds: 40)));
        return;
      } catch (_) {
        if (t == 2) rethrow;
        await Future<void>.delayed(Duration(seconds: 1 + t));
      }
    }
  }

  static Future<void> load(AssetBundle b, Set<String> packs) => Future.wait([for (final p in packs) _load(b, p)]);
  static Uint8List? clip(String id) {
    for (final p in _packs.values) { if (p[id] case final Uint8List x) return x; }
    return null;
  }

  /// Tìm bản thu cho một đoạn tiếng Anh bất kỳ (máy không có giọng đọc); thiếu câu nào thì trả null.
  static Future<List<Uint8List>?> english(AssetBundle b, Grade g, String text) async {
    final m = map(g);
    final parts = m.byText.containsKey(text) ? [text] : sentencesOf(text);
    if (parts.isEmpty || parts.any((p) => !m.byText.containsKey(p))) return null;
    try {
      await Future.wait([for (final p in parts) _load(b, m.byText[p]!)]);
    } catch (_) { return null; }
    final out = [for (final p in parts) ?clip(clipId('en', p))];
    return out.length == parts.length ? out : null;
  }
}

int clipMs(Uint8List mp3) => max(300, mp3.length ~/ 4); // mp3 32 kbps = 4 byte mỗi mili giây
