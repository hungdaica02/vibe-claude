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
        sents: _find([for (final u in g.units) ...u.sents], sents, (s) => s.$1),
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
  final int _seed, _from; // bài sau số _from + 1 được soạn từ _seed, nên mở lại danh sách vẫn y như cũ
  final Lesson _first; // bài số _from + 1
  Daily._(this.g, this.current, this.learned, this._seed, this._from, this._first);

  static String _today() => DateTime.now().toIso8601String().substring(0, 10);

  factory Daily.open(Grade g, [Random? random]) {
    final j = Progress.instance.read('day/${g.no}') as Map<String, dynamic>?, r = random ?? Random();
    final learned = [for (final x in j?['done'] as List? ?? []) Lesson.parse(x as Map<String, dynamic>)];
    final saved = j?['cur'] as Map<String, dynamic>?;
    final cur = saved == null ? compose(g, learned, r) : Lesson.parse(saved);
    if (j?['seed'] case final int seed) return Daily._(g, cur, learned, seed, j!['from'] as int, Lesson.parse(j['first'] as Map<String, dynamic>));
    return Daily._(g, cur, learned, r.nextInt(1 << 31), learned.length, cur).._save();
  }

  void _save() => Progress.instance.write('day/${g.no}',
      {'cur': current.json, 'done': [for (final l in learned) l.json], 'seed': _seed, 'from': _from, 'first': _first.json});

  /// Đọc lại từ bộ nhớ, sau khi màn khác (Tự dạy, danh sách bài) đã chuyển bài.
  void reload() {
    final d = Daily.open(g);
    current = d.current;
    learned..clear()..addAll(d.learned);
  }

  bool isLearned(int no) => learned.any((l) => l.no == no);

  /// Số bài đủ để học hết từ của lớp; học hết rồi vẫn có thêm bài ôn lại.
  late final int _enough = () {
    final words = {for (final w in g.words) w.en}.length;
    var n = 0;
    for (var sum = 0; sum < words; n++) { sum += wordCount(g, n); }
    return n;
  }();
  int get total => [_enough, current.no, for (final l in learned) l.no].reduce(max);

  static final _plans = <int, (String, List<Lesson>)>{};
  Lesson lesson(int no) {
    for (final l in learned) { if (l.no == no) return l; }
    if (no == current.no) return current;
    final key = '$_seed/$_from/${_first.words.join()}';
    if (_plans[g.no]?.$1 != key) _plans[g.no] = (key, [...([for (final l in learned) if (l.no <= _from) l]..sort((a, b) => a.no.compareTo(b.no))), _first]);
    final plan = _plans[g.no]!.$2;
    while (plan.length < no) { plan.add(compose(g, plan, Random(_seed + plan.length))); }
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

  /// Số từ của bài học sau [n] bài.
  static int wordCount(Grade g, int n) => min((g.no <= 2 ? 3 : g.no > 5 ? 5 : 4) + n ~/ 4, g.no <= 2 ? 6 : g.no > 5 ? 12 : 10);

  /// Soạn bài kế tiếp: rút ngẫu nhiên trong nhóm dễ nhất chưa học, số lượng tăng dần.
  static Lesson compose(Grade g, List<Lesson> learned, Random r) {
    final n = learned.length;
    Set<String> used(List<String> Function(Lesson) f) => {for (final l in learned) ...f(l)};

    List<String> draw(List<(String, double)> all, Set<String> gone, int count, int window) {
      final best = <String, double>{};
      for (final (k, v) in all) { best[k] = min(v, best[k] ?? double.infinity); }
      final fresh = [for (final e in best.entries) if (!gone.contains(e.key)) e]..sort((a, b) => a.value.compareTo(b.value));
      final out = (fresh.take(max(window, count)).toList()..shuffle(r)).take(count).toList();
      if (out.length < count) { // học hết kho rồi thì lấy lại để ôn
        out.addAll(([for (final e in best.entries) if (!out.any((x) => x.key == e.key)) e]..shuffle(r)).take(count - out.length));
      }
      out.sort((a, b) => a.value.compareTo(b.value));
      return [for (final e in out) e.key];
    }

    final count = wordCount(g, n);
    final words = draw([
      for (final u in g.units) for (final w in u.words)
        (w.en, u.no * (g.no <= 2 ? 3.0 : 2.0) + w.say.length * .8 + ' '.allMatches(w.say).length * 3 - (w.image == null ? 0 : 3)),
    ], used((l) => l.words), count, count * 3);
    final sents = draw([for (final u in g.units) for (final s in u.sents) (s.$1, u.no * 4.0 + s.$1.length * .2)], used((l) => l.sents), min(1 + n ~/ 5, 4), 5);
    final qs = draw([for (final u in g.units) for (final q in u.qs) (q[0], u.no * 4.0 + q[0].length * .1)], used((l) => l.qs), min(3 + n ~/ 4, 8), 10);
    final reads = n < 2 && g.no == 1 ? const <String>[]
        : draw([for (final u in g.units) for (final x in u.reads) (x.text, u.no * 4.0 + x.text.length * .05)], used((l) => l.reads), 1, 3);
    return Lesson(n + 1, _today(), words, sents, qs, reads);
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
