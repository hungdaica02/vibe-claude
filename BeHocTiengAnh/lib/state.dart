import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'book_bundle.dart';
import 'data.dart';
import 'speech.dart' as speech;
import 'teach.dart';

/// Sao đã đạt, mỗi hoạt động hoàn thành được một sao (khoá dạng "3/learn").
class Progress extends ChangeNotifier {
  Progress._();
  static final instance = Progress._();
  SharedPreferences? _prefs;
  Set<String> _done = {};
  Map<String, dynamic> _scores = {};

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    _done = (_prefs!.getStringList('done') ?? []).toSet();
    _scores = jsonDecode(_prefs!.getString('scores') ?? '{}') as Map<String, dynamic>;
    notifyListeners();
  }

  /// Điểm cao nhất của đề [no]; null nếu chưa làm.
  int? score(int no) => _scores['$no'] as int?;
  void setScore(int no, int value) {
    if (value <= (score(no) ?? -1)) return;
    _scores['$no'] = value;
    _prefs?.setString('scores', jsonEncode(_scores));
    notifyListeners();
  }

  int get stars => _done.length;
  int get stickerCount => (stars ~/ starsPerSticker).clamp(0, stickers.length);
  bool has(String key) => _done.contains(key);
  int unitStars(Unit u) {
    if (u.grade == 1) return activities.where((a) => has(u.key(a.id))).length;
    final head = 'g${u.grade}/${u.no}/';
    return _done.where((k) => k.startsWith(head)).length;
  }

  /// Dữ liệu JSON của từng mục (bài học hôm nay, câu đã hỏi...).
  dynamic read(String key) {
    final s = _prefs?.getString(key);
    return s == null ? null : jsonDecode(s);
  }
  void write(String key, Object value) => _prefs?.setString(key, jsonEncode(value));

  /// Trả về sticker vừa mở khoá, nếu có.
  String? complete(String key) {
    final before = stickerCount;
    if (!_done.add(key)) return null;
    _prefs?.setStringList('done', _done.toList());
    notifyListeners();
    return stickerCount > before ? stickers[stickerCount - 1] : null;
  }

  void reset() {
    _done = {};
    _scores = {};
    _prefs?.remove('done');
    _prefs?.remove('scores');
    for (var g = 1; g <= 9; g++) { for (final k in ['day', 'seen', 'srs', 'log', 'teachSeen']) { _prefs?.remove('$k/$g'); } }
    notifyListeners();
  }
}

/// Nét vẽ của bé trên phiếu bài tập, lưu theo trang; chỉ giữ 80 trang gần nhất
/// để không làm đầy bộ nhớ trình duyệt (nơi còn lưu sao và điểm).
class InkStore {
  static const keep = 80;
  static Future<List<Stroke>> load(String page) async {
    final p = await SharedPreferences.getInstance();
    return [for (final s in p.getStringList('ink/$page') ?? const <String>[]) Stroke.parse(s)];
  }

  static Future<void> save(String page, List<Stroke> strokes) async {
    final p = await SharedPreferences.getInstance();
    final recent = (p.getStringList('ink') ?? [])..remove(page);
    if (strokes.isEmpty) {
      await p.remove('ink/$page');
    } else {
      recent.add(page);
      try {
        await p.setStringList('ink/$page', [for (final s in strokes) s.encode()]);
      } catch (e) {
        debugPrint('Không lưu được nét vẽ: $e');
      }
    }
    while (recent.length > keep) { await p.remove('ink/${recent.removeAt(0)}'); }
    await p.setStringList('ink', recent);
  }
}

/// Toạ độ theo phần nghìn chiều rộng trang.
class Stroke {
  final int color;
  final List<(int, int)> points;
  Stroke(this.color, this.points);
  factory Stroke.parse(String s) {
    final n = s.split(',').map(int.parse).toList();
    return Stroke(n[0], [for (var i = 1; i + 1 < n.length; i += 2) (n[i], n[i + 1])]);
  }
  String encode() => [color, for (final (x, y) in points) ...[x, y]].join(',');
}

/// Mọi tiếng trong app. Đường dẫn "tts:..." là đoạn tiếng Anh: dùng bản thu sẵn, thiếu bản thu mới nhờ giọng của máy.
class Sound {
  Sound._();
  static bool enabled = true; // tắt trong widget test
  static final playing = ValueNotifier<String?>(null);
  static final paused = ValueNotifier(false);
  static int _ticket = 0;

  /// Phát, tạm dừng hoặc nghe tiếp (bài nghe dài của đề kiểm tra).
  static Future<void> toggle(String asset) async {
    if (playing.value != asset || asset.startsWith('tts:')) return play(asset);
    paused.value = !paused.value;
    paused.value ? speech.pause('voice') : speech.resume('voice');
  }

  static Future<void> play(String asset) async {
    final my = ++_ticket;
    paused.value = false;
    if (!enabled) return;
    speech.hush(); speech.stop('voice'); speech.stop('clip');
    _clipEnd(false);
    void over() { if (my == _ticket) playing.value = null; }
    if (asset.startsWith('tts:')) {
      playing.value = asset;
      final text = asset.substring(4);
      // Không hỏi máy có giọng hay không: nhiều tivi báo có mà đọc không ra tiếng.
      final l = currentGrade == null ? null : await Voices.english(bookBundle, currentGrade!, text);
      if (my != _ticket) return;
      var ok = l != null;
      for (final x in l ?? const <Uint8List>[]) { ok = await _play(x, 1); if (my != _ticket) return; if (!ok) break; }
      if (ok) return over();
      speech.say(text, (currentGrade?.no ?? 1) < 6 ? .82 : .92, over); // lớp nhỏ đọc chậm hơn
      return;
    }
    try {
      final b = bookBundle;
      final data = b is BookBundle ? await b.bytes('assets/$asset') : Uint8List.sublistView(await b.load('assets/$asset'));
      if (my != _ticket) return;
      playing.value = asset;
      speech.play('voice', data, 'audio/mpeg', 1, (_) => over());
    } catch (e) {
      debugPrint('Không phát được $asset: $e');
      over();
    }
  }

  static Completer<bool>? _clipDone;
  static void _clipEnd(bool ok) {
    final c = _clipDone; _clipDone = null;
    if (c != null && !c.isCompleted) c.complete(ok);
  }

  /// Phát một bản thu ngắn, xong khi đọc hết. Trả false nếu không phát được hoặc bị ngắt.
  static Future<bool> clip(Uint8List mp3, double rate) async {
    if (!enabled) return false;
    _ticket++; // ngắt hẳn tiếng đang phát dở của màn trước
    playing.value = null;
    return _play(mp3, rate);
  }

  static Future<bool> _play(Uint8List mp3, double rate) async {
    _clipEnd(false);
    final c = _clipDone = Completer<bool>();
    // Hẹn giờ dự phòng: trình duyệt quên báo hết thì bài giảng vẫn chạy tiếp.
    final late = Timer(Duration(milliseconds: (clipMs(mp3) / rate).round() + 4000), () { if (!c.isCompleted) c.complete(true); });
    speech.play('clip', mp3, 'audio/mpeg', rate, (ok) { if (!c.isCompleted) c.complete(ok); });
    final ok = await c.future;
    late.cancel();
    return ok;
  }

  static Future<void> stop() async {
    _ticket++;
    _clipEnd(false);
    paused.value = false;
    playing.value = null;
    if (enabled) { speech.hush(); speech.stop('voice'); speech.stop('clip'); }
  }

  static Future<void> sfx(String name) async {
    if (!enabled) return;
    try {
      speech.play('sfx', Uint8List.sublistView(await rootBundle.load('assets/sfx/$name.wav')), 'audio/wav', 1, (_) {});
    } catch (e) {
      debugPrint('sfx $name: $e');
    }
  }
}
