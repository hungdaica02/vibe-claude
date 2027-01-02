import 'dart:math';
import 'data.dart';
import 'state.dart';
import 'tasks.dart';

/// Một bài học hôm nay. Chỉ lưu chữ, nội dung lấy lại từ dữ liệu của lớp.
class Lesson {
  final int no;
  final String since; // ngày bắt đầu, dạng 2027-01-01
  final List<String> words, sents, qs, reads;
  const Lesson(this.no, this.since, this.words, this.sents, this.qs, this.reads);
  factory Lesson.parse(Map<String, dynamic> j) {
    List<String> l(String k) => List<String>.from(j[k] as List);
    return Lesson(j['no'] as int, j['since'] as String, l('w'), l('s'), l('q'), l('r'));
  }
  Map<String, Object> get json => {'no': no, 'since': since, 'w': words, 's': sents, 'q': qs, 'r': reads};

  Source source(Grade g) => Source(
        words: _find(g.words, words, (w) => w.en),
        sents: [for (final k in sents) ?g.sentences[k]],
        qs: _find([for (final u in g.units) ...u.qs], qs, (q) => q[0]),
        reads: _find([for (final u in g.units) ...u.reads], reads, (x) => x.text));

  static List<T> _find<T>(List<T> all, List<String> keys, String Function(T) key) {
    final m = <String, T>{for (final x in all.reversed) key(x): x};
    return [for (final k in keys) if (m[k] case final T x) x];
  }
}

/// Các bài học của một lớp. Bài đang học giữ nguyên cho tới khi bấm "Đã học" hoặc chọn bài khác trong danh sách.
class Daily {
  final Grade g;
  Lesson current;
  final List<Lesson> learned;
  final int _seed;
  final List<int> _base; // các bài đã học từ trước khi có lịch này, giữ nguyên
  final Lesson? _first; // bài đang học dở lúc đó; mọi bài khác được soạn từ _seed, nên mở lại danh sách vẫn y như cũ
  Daily._(this.g, this.current, this.learned, this._seed, this._base, this._first);

  static String _today() => DateTime.now().toIso8601String().substring(0, 10);

  factory Daily.open(Grade g, [Random? random]) {
    final j = Progress.instance.read('day/${g.no}') as Map<String, dynamic>?, r = random ?? Random();
    final learned = [for (final x in j?['done'] as List? ?? []) Lesson.parse(x as Map<String, dynamic>)];
    final saved = j?['cur'] as Map<String, dynamic>?;
    if (j?['base'] case final List base) {
      return Daily._(g, Lesson.parse(saved!), learned, j!['seed'] as int, List<int>.from(base), j['first'] == null ? null : Lesson.parse(j['first'] as Map<String, dynamic>));
    }
    // Lần đầu, hoặc máy còn bài soạn kiểu cũ: bài đã học giữ nguyên, bài đang học dở nâng lên đủ từ và mẫu câu.
    final old = saved == null ? null : Lesson.parse(saved), review = old != null && learned.any((l) => l.no == old.no);
    final cur = review ? old : compose(g, learned, r, no: old?.no, from: old);
    return Daily._(g, cur, learned, r.nextInt(1 << 31), [for (final l in learned) l.no], review ? null : cur).._save();
  }

  void _save() => Progress.instance.write('day/${g.no}',
      {'cur': current.json, 'done': [for (final l in learned) l.json], 'seed': _seed, 'base': _base, 'first': _first?.json});

  /// Đọc lại từ bộ nhớ, sau khi màn khác (Tự dạy, danh sách bài) đã chuyển bài.
  void reload() {
    final d = Daily.open(g);
    current = d.current;
    learned..clear()..addAll(d.learned);
  }

  bool isLearned(int no) => learned.any((l) => l.no == no);

  /// Bài không soạn lại: bài đã học từ trước và bài đang học dở.
  late final Map<int, Lesson> _fixed = {for (final l in learned) if (_base.contains(l.no)) l.no: l, if (_first != null) _first.no: _first};

  /// Số bài đủ để học hết từ của lớp; học hết rồi vẫn có thêm bài ôn lại.
  late final int _enough = () {
    final left = {for (final w in g.words) w.en}..removeAll([for (final l in _fixed.values) ...l.words]);
    return _fixed.length + (left.length / wordsPerLesson).ceil();
  }();
  int get total => [_enough, current.no, for (final l in learned) l.no].reduce(max);

  static final _plans = <int, (String, List<Lesson>)>{};
  Lesson lesson(int no) {
    for (final l in learned) { if (l.no == no) return l; }
    if (no == current.no) return current;
    final key = '$_seed/${_base.join(',')}/${_first?.words.join()}';
    if (_plans[g.no]?.$1 != key) _plans[g.no] = (key, []);
    final plan = _plans[g.no]!.$2;
    final done = {for (final l in learned) l.no: l};
    while (plan.length < no) {
      final n = plan.length + 1;
      plan.add(_fixed[n] ?? done[n] ?? compose(g, [...plan, for (final l in _fixed.values) if (l.no > n) l], Random(_seed + n), no: n));
    }
    return plan[no - 1];
  }

  /// Chuyển sang học bài số [no].
  void choose(int no) {
    if (no == current.no) return;
    final l = lesson(no);
    current = Lesson(l.no, _today(), l.words, l.sents, l.qs, l.reads);
    _save();
  }

  void markLearned() {
    if (!isLearned(current.no)) learned.add(current);
    Srs.start(g.no, current.no);
    DayLog.add(g.no, 'learn');
    final left = [for (var n = 1; n <= total; n++) if (!isLearned(n)) n];
    choose(left.where((n) => n > current.no).firstOrNull ?? left.firstOrNull ?? total + 1);
  }

  int get level => levelFor(g.no, learned.length);
  Source get learnedSource => Source.all([for (final l in learned) l.source(g)]);

  /// Câu đã hỏi, từ cũ đến mới; giữ 2000 câu gần nhất.
  List<String> get seen => List<String>.from(Progress.instance.read('seen/${g.no}') as List? ?? []);
  void markSeen(Iterable<Task> t) {
    final ids = {for (final x in t) x.id};
    final l = [...seen.where((x) => !ids.contains(x)), ...ids];
    Progress.instance.write('seen/${g.no}', l.sublist(max(0, l.length - 2000)));
  }

  static const wordsPerLesson = 5, sentsPerWord = 2;

  /// Kho của mỗi lớp, xếp sẵn từ dễ đến khó: từ, câu đố, bài đọc.
  static final _ranked = Expando<(Map<String, Word>, List<String>, List<String>, List<String>)>();
  static (Map<String, Word>, List<String>, List<String>, List<String>) _rank(Grade g) => _ranked[g] ??= () {
    List<String> sort(Iterable<(String, double)> all) {
      final best = <String, double>{};
      for (final (k, v) in all) { best[k] = min(v, best[k] ?? double.infinity); }
      return best.keys.toList()..sort((a, b) => best[a]!.compareTo(best[b]!));
    }
    return (
      {for (final w in g.words.reversed) w.en: w},
      sort([for (final u in g.units) for (final w in u.words)
        (w.en, u.no * (g.no <= 2 ? 3.0 : 2.0) + w.say.length * .8 + ' '.allMatches(w.say).length * 3 - (w.image == null ? 0 : 3))]),
      sort([for (final u in g.units) for (final q in u.qs) (q[0], u.no * 4.0 + q[0].length * .1)]),
      sort([for (final u in g.units) for (final x in u.reads) (x.text, u.no * 4.0 + x.text.length * .05)]),
    );
  }();

  /// Soạn bài kế tiếp: rút ngẫu nhiên từ trong nhóm dễ nhất chưa học, mỗi từ kèm hai mẫu câu có từ đó.
  /// [from] là bài soạn kiểu cũ cần nâng lên: giữ từ, câu đố và bài đọc của nó.
  static Lesson compose(Grade g, List<Lesson> learned, Random r, {int? no, Lesson? from}) {
    final n = learned.length;
    final (at, allWords, allQs, allReads) = _rank(g);
    Set<String> used(List<String> Function(Lesson) f) => {for (final l in learned) ...f(l)};

    /// Thứ tự ưu tiên: nhóm [window] mục dễ nhất chưa học đã xáo, các mục chưa học khác, rồi mục đã học để ôn.
    Iterable<String> order(List<String> all, Set<String> gone, int window) sync* {
      final fresh = [for (final k in all) if (!gone.contains(k)) k];
      yield* fresh.take(window).toList()..shuffle(r);
      yield* fresh.skip(window);
      yield* [for (final k in all) if (gone.contains(k)) k]..shuffle(r);
    }
    List<String> draw(List<String> all, Set<String> gone, int count, int window) {
      final out = order(all, gone, window).take(count).toSet();
      return [for (final k in all) if (out.contains(k)) k];
    }

    final words = <String, List<String>>{}, said = <String>{};
    bool add(String k) {
      final w = at[k];
      if (w == null || words.containsKey(k)) return false;
      final s = [for (final x in g.examples(w)) if (!said.contains(x.$1)) x.$1].take(sentsPerWord).toList();
      if (s.length < sentsPerWord) return false; // trùng mẫu câu với từ khác trong bài: để bài sau
      words[k] = s; said.addAll(s);
      return true;
    }
    from?.words.take(wordsPerLesson).forEach(add);
    final keep = words.keys.toList();
    for (final k in order(allWords, used((l) => l.words), wordsPerLesson * 3)) {
      if (words.length == wordsPerLesson) break;
      add(k);
    }
    final list = [...keep, for (final k in allWords) if (words.containsKey(k) && !keep.contains(k)) k];
    final qs = from?.qs ?? draw(allQs, used((l) => l.qs), min(4 + n ~/ 5, 8), 10);
    final reads = from?.reads ?? (n < 2 && g.no == 1 ? const <String>[] : draw(allReads, used((l) => l.reads), 1, 3));
    return Lesson(no ?? n + 1, from?.since ?? _today(), list, [for (final k in list) ...words[k]!], qs, reads);
  }
}

String dayText(DateTime d) => d.toIso8601String().substring(0, 10);
DateTime _now() { final n = DateTime.now(); return DateTime.utc(n.year, n.month, n.day); }

/// Lịch nhớ: bài học xong được ôn lại sau 1, 3, 7, 14, 30 rồi 60 ngày. Lưu {số bài: [lần thứ mấy, ngày đến hạn]}.
class Srs {
  static const gaps = [1, 3, 7, 14, 30, 60];
  static Map<String, dynamic> _all(int g) => {...Progress.instance.read('srs/$g') as Map<String, dynamic>? ?? {}};
  static void start(int g, int no) => Progress.instance.write('srs/$g', _all(g)..['$no'] = [0, dayText(_now().add(Duration(days: gaps[0])))]);

  /// Các bài đến hạn. Bài học từ trước khi có lịch thì coi như đến hạn ngay.
  static Set<int> due(int g, List<Lesson> learned, [DateTime? now]) {
    final m = _all(g), t = dayText(now ?? _now());
    return {for (final l in learned) if (m['${l.no}'] == null || (m['${l.no}'][1] as String).compareTo(t) <= 0) l.no};
  }

  static void done(int g, Iterable<int> lessons, [DateTime? now]) {
    final m = _all(g);
    for (final no in lessons) {
      final k = min(((m['$no']?[0] as int?) ?? 0) + 1, gaps.length - 1);
      m['$no'] = [k, dayText((now ?? _now()).add(Duration(days: gaps[k])))];
    }
    Progress.instance.write('srs/$g', m);
  }
}

/// Nhật ký theo ngày cho trang bố mẹ: {ngày: {việc: số lần}}.
class DayLog {
  static Map<String, dynamic> read(int g) => Progress.instance.read('log/$g') as Map<String, dynamic>? ?? {};
  static void add(int g, String what, [int n = 1]) {
    final all = {...read(g)}, t = dayText(_now()), d = {...all[t] as Map<String, dynamic>? ?? {}};
    d[what] = ((d[what] as num?) ?? 0) + n;
    Progress.instance.write('log/$g', all..[t] = d);
  }
}
