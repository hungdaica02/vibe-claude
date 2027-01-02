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
  const Page(this.part, this.lesson, this.label, {this.tip, this.q});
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

/// Kịch bản dạy trọn một bài.
List<Beat> teachLesson(Lesson l) {
  final out = <Beat>[], talk = teachTalk[l.id], n = l.tips.length;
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
    final p = Page(Part.ask, l, 'Câu ${i + 1} trên ${qs.length}', q: q), fig = q.fig;
    if (i == 0) out.add(Beat(p, 'Bây giờ cô và bé cùng làm thử vài câu nhé.', 1));
    if (fig is StoryFig && told.add(fig.title)) out.add(Beat(p, teachSay(l, '${fig.title}. ${fig.text}'), 1.5, show: 'Bé nghe cô đọc bài'));
    out.add(Beat(p, teachSay(l, q.say ?? q.text), .5, show: 'Bé nghe câu hỏi nhé'));
    out.add(Beat(p, 'Bé suy nghĩ rồi trả lời nhé.', 6, think: true));
    out.add(Beat(p, answerSay(l, q), 1, answer: true, show: 'Đáp án đây rồi'));
    // Lời giải chỉ lặp lại đáp án thì không đọc nữa.
    final why = teachSay(l, q.why), same = q.why.isEmpty || q.why.startsWith('Đáp án') || why.replaceAll('.', '') == teachSay(l, q.answer).replaceAll('.', '');
    if (same) { out.add(Beat(p, 'Bé trả lời đúng không nào?', 2, answer: true)); } else { out.add(Beat(p, why, 2.5, answer: true, show: q.why)); }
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

const teachNext = 'Mình nghỉ một chút, rồi học tiếp bài sau nhé.';
const teachEnd = 'Buổi học hôm nay kết thúc rồi. Hẹn gặp lại bé ở buổi học sau!';

/// Dạy lần lượt các bài, không cần bấm gì.
List<Beat> teachAll(List<Lesson> ls) => [
      for (final (i, l) in ls.indexed) ...[
        ...teachLesson(l),
        Beat(Page(Part.bye, l, 'Hết bài'), i < ls.length - 1 ? teachNext : teachEnd, i < ls.length - 1 ? 5 : 0),
      ],
    ];

/// Tên file mp3 tính từ lời đọc: đổi lời thì đổi tên nên không bao giờ nghe nhầm bản cũ.
String clipName(String text) {
  int h(int m) => text.codeUnits.fold(m, (a, c) => (a * m + c) % 2147483647);
  return h(131).toRadixString(36).padLeft(6, '0') + h(257).toRadixString(36).padLeft(6, '0');
}
String clipUrl(String text) => 'voice/${clipName(text)}.mp3';
