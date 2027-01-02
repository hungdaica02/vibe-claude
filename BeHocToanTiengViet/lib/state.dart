import 'dart:convert';
import 'dart:math';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'data/lessons.dart';
import 'data/model.dart';
import 'speech/speech.dart';
import 'sync.dart';
import 'teach.dart';

const starsPerSticker = 3;
/// Tự dạy: tốc độ giọng đọc, độ dài quãng nghỉ, số giây chờ bé nghĩ.
const paceRate = [.85, 1.0, 1.15], paceRest = [1.4, 1.0, .7], thinkTimes = [4, 6, 10];
const stickers = [
  'rabbit_face', 'cupcake', 'ribbon', 'butterfly', 'strawberry', 'panda', 'rainbow', 'lollipop', 'tulip', 'hamster', 'crown', 'ice_cream',
  'dolphin', 'rose', 'koala', 'gem_stone', 'penguin', 'cherry_blossom', 'dress', 'swan', 'ferris_wheel', 'flamingo', 'hatching_chick',
  'bouquet', 'princess', 'peacock', 'castle', 'unicorn', 'trophy',
];

/// Tiến độ của bé, lưu trong trình duyệt.
class Progress extends ChangeNotifier {
  Progress._();
  static final instance = Progress._();
  // App tiếng Anh chạy cùng tên miền nên dùng chung bộ nhớ: khoá phải khác ('done', 'scores' là của app đó).
  static const storeKey = 'toan_tv/progress';
  static Random random = Random();
  static DateTime Function() now = DateTime.now;

  SharedPreferences? _prefs;
  int stars = 0, reviewSize = 10, pace = 1, think = 1;
  /// Bài đã học theo thứ tự học.
  List<String> learned = [];
  final Map<Subject, String?> _today = {};
  final Map<Subject, String> _since = {};
  final Map<Subject, int> _start = {};
  /// Theo bài: [số câu đã làm, số câu đúng ngay lần đầu].
  Map<String, List<int>> _stats = {};

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    Map<String, dynamic> d = {};
    try {
      d = jsonDecode(_prefs!.getString(storeKey) ?? '{}') as Map<String, dynamic>;
    } catch (e) { debugPrint('Tiến độ hỏng, bắt đầu lại: $e'); }
    stars = d['stars'] as int? ?? 0;
    reviewSize = d['reviewSize'] as int? ?? 10;
    pace = (d['pace'] as int? ?? 1).clamp(0, 2);
    think = (d['think'] as int? ?? 1).clamp(0, 2);
    learned = [for (final id in d['learned'] as List? ?? []) if (lessonById.containsKey(id)) id as String];
    _stats = {for (final e in (d['stats'] as Map? ?? {}).entries) e.key as String: List<int>.from(e.value as List)};
    for (final s in Subject.values) {
      _start[s] = d['start_${s.name}'] as int? ?? 1;
      _since[s] = d['since_${s.name}'] as String? ?? '';
      final t = d['today_${s.name}'] as String?;
      _today[s] = lessonById.containsKey(t) ? t : null;
      if (_today[s] == null) _draw(s);
    }
    _save();
  }

  void _save() {
    _prefs?.setString(storeKey, jsonEncode({
      'stars': stars, 'reviewSize': reviewSize, 'pace': pace, 'think': think, 'learned': learned, 'stats': _stats,
      for (final s in Subject.values) ...{'today_${s.name}': _today[s], 'since_${s.name}': _since[s], 'start_${s.name}': _start[s]},
    }));
    notifyListeners();
  }

  void _draw(Subject s) {
    _today[s] = pickNext(s, learned.toSet(), startOf(s), random)?.id;
    _since[s] = _day(now());
  }
  static String _day(DateTime d) => d.toIso8601String().substring(0, 10);

  /// Bài học hôm nay; giữ nguyên qua nhiều ngày cho đến khi bấm "đã học". Null là hết bài.
  Lesson? today(Subject s) => lessonById[_today[s]];
  /// Bé học bài hiện tại đến ngày thứ mấy.
  int dayNo(Subject s) {
    final d = DateTime.tryParse(_since[s] ?? '');
    if (d == null) return 1;
    final n = now();
    return max(1, (DateTime(n.year, n.month, n.day).difference(DateTime(d.year, d.month, d.day)).inHours / 24).round() + 1);
  }
  int startOf(Subject s) => _start[s] ?? 1;

  bool isLearned(String id) => learned.contains(id);
  bool isToday(Lesson l) => _today[l.subject] == l.id;
  List<Lesson> learnedOf(Set<Subject> s) => [for (final id in learned) if (s.contains(lessonById[id]!.subject)) lessonById[id]!];

  /// Đánh dấu đã học và bốc bài mới. Trả về sticker vừa mở, nếu có.
  String? markLearned(Lesson l) {
    if (isLearned(l.id)) return null;
    learned.add(l.id);
    if (isToday(l)) _draw(l.subject);
    return addStar();
  }
  /// Bấm nhầm "đã học": bỏ đánh dấu và học lại bài đó.
  void unlearn(Lesson l) {
    learned.remove(l.id);
    _today[l.subject] = l.id;
    _since[l.subject] = _day(now());
    _save();
  }
  /// Phụ huynh chọn chặng bắt đầu, cho bé đã học qua phần đầu ở trường.
  void setStart(Subject s, int stage) {
    _start[s] = stage;
    _draw(s);
    _save();
  }
  void setReviewSize(int n) { reviewSize = n; _save(); }
  void setTeaching({int? pace, int? think}) { this.pace = pace ?? this.pace; this.think = think ?? this.think; _save(); }

  /// Kết quả tự làm bài: (bài, số câu đã làm, số câu đúng ngay lần đầu).
  List<(Lesson, int, int)> results() => [for (final e in _stats.entries) if (lessonById[e.key] != null) (lessonById[e.key]!, e.value[0], e.value[1])];

  SyncData pack() => SyncData(stars, {for (final s in Subject.values) s: startOf(s)}, {..._today}, learned);
  /// Gộp tiến độ từ máy khác: không bỏ bài nào đã học ở máy này.
  void merge(SyncData d) {
    learned.addAll([for (final id in d.learned) if (!learned.contains(id)) id]);
    stars = max(stars, d.stars);
    for (final s in Subject.values) {
      _start[s] = max(startOf(s), d.start[s] ?? 1);
      final theirs = d.today[s];
      if (theirs != null && lessonById[theirs]?.subject == s && !learned.contains(theirs)) {
        if (_today[s] != theirs) { _today[s] = theirs; _since[s] = _day(now()); }
      } else if (_today[s] == null || learned.contains(_today[s])) { _draw(s); }
    }
    _save();
  }

  void record(Lesson l, bool ok) {
    final s = _stats.putIfAbsent(l.id, () => [0, 0]);
    s[0]++;
    if (ok) s[1]++;
    _save();
  }
  /// Bài hay sai và bài vừa học được ôn nhiều hơn.
  double weight(Lesson l) {
    final s = _stats[l.id] ?? const [0, 0];
    final wrong = s[0] == 0 ? .5 : 1 - s[1] / s[0];
    return 1 + 3 * wrong + (learned.length - learned.indexOf(l.id) <= 3 ? 1 : 0);
  }

  int get stickerCount => (stars ~/ starsPerSticker).clamp(0, stickers.length);
  String? addStar() {
    final before = stickerCount;
    stars++;
    _save();
    return stickerCount > before ? stickers[stickerCount - 1] : null;
  }

  Future<void> reset() async {
    await _prefs?.remove(storeKey);
    await load();
  }
}

class Sound {
  Sound._();
  static bool enabled = true; // tắt trong widget test
  static AudioPlayer? _sfx;

  static bool get hasVoice => !enabled || hasVietnameseVoice();

  /// Mốc thời gian từng từ (phần trăm giây) của các lời đã thu, theo tên file. Rỗng nếu chưa tải được.
  static Map<String, List<int>> marks = {};
  static Future<void>? marksReady;
  static Future<void> loadMarks([int turn = 0]) async {
    try {
      final s = await fetchText('voice/times.json');
      if (s != null) marks = {for (final e in (jsonDecode(s) as Map<String, dynamic>).entries) e.key: List<int>.from(e.value as List)};
      if (marks.isNotEmpty) recorded = marks.keys.toSet();
    } catch (e) {
      debugPrint('times.json: $e');
      if (turn < 3) { await Future<void>.delayed(const Duration(seconds: 3)); return loadMarks(turn + 1); } // mạng tivi chập chờn
    }
  }

  static int _turn = 0;
  /// Đọc [text]: dùng lời đã thu nếu có đủ, không thì dùng giọng của máy. [parts]: các đoạn đã thu ghép thành [text].
  static Future<void> say(String text, [List<String>? parts]) async {
    if (!enabled) return;
    stop();
    final turn = _turn, all = parts ?? [text], have = all.where((p) => marks.containsKey(clipName(p))).toList();
    if (have.length < all.length && hasVoice) { speak(text); return; }
    for (final p in have) {
      final h = await playClip(clipUrl(p));
      if (turn != _turn || h != Heard.done) return;
    }
  }
  static void stop() { if (enabled) { _turn++; stopSpeaking(); stopClip(); } }

  /// Đọc lời giảng bằng file mp3 thu sẵn; máy không phát được thì dùng giọng của trình duyệt.
  /// Xong khi đọc hết. Trả về false nếu trình duyệt chưa cho phát tiếng vì người dùng chưa bấm gì.
  static Future<bool> narrate(String text) async {
    if (!enabled) { await Future.delayed(const Duration(milliseconds: 50)); return true; }
    final h = await playClip(clipUrl(text), paceRate[Progress.instance.pace]);
    if (h == Heard.blocked) return false;
    if (h == Heard.failed) await speakWait(text);
    return true;
  }
  /// Đọc thẻ bài, không chờ.
  static void tell(String text) { if (enabled) { stop(); narrate(text); } }

  static Future<void> sfx(String name) async {
    if (!enabled) return;
    try {
      _sfx ??= AudioPlayer();
      await _sfx!.stop();
      await _sfx!.play(AssetSource('sfx/$name.wav'));
    } catch (e) {
      debugPrint('sfx $name: $e');
    }
  }
}
