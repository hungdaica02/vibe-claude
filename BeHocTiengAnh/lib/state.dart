import 'dart:convert';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'book_bundle.dart';
import 'data.dart';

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
  int unitStars(int no) => activities.where((a) => has('$no/${a.id}')).length;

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

class Sound {
  Sound._();
  static bool enabled = true; // tắt trong widget test
  static AudioPlayer? _voice, _sfx;
  static final playing = ValueNotifier<String?>(null);
  static final paused = ValueNotifier(false);
  static int _ticket = 0;

  /// Phát, tạm dừng hoặc nghe tiếp (bài nghe dài của đề kiểm tra).
  static Future<void> toggle(String asset) async {
    if (playing.value != asset) return play(asset);
    paused.value = !paused.value;
    await (paused.value ? _voice?.pause() : _voice?.resume());
  }


  static Future<void> play(String asset) async {
    final my = ++_ticket;
    paused.value = false;
    if (!enabled) return;
    if (_voice == null) {
      _voice = AudioPlayer();
      _voice!.onPlayerComplete.listen((_) => playing.value = null);
    }
    try {
      await _voice!.stop();
      if (my != _ticket) return;
      final Source source;
      if (bookBundle case final BookBundle b) {
        final data = await b.bytes('assets/$asset');
        if (my != _ticket) return;
        source = BytesSource(data, mimeType: 'audio/mpeg');
      } else {
        source = AssetSource(asset);
      }
      playing.value = asset;
      await _voice!.play(source);
      if (my != _ticket) return;
    } catch (e) {
      // Trình duyệt chặn tự phát trước lần chạm đầu tiên: bé bấm loa để nghe.
      debugPrint('Không phát được $asset: $e');
      if (my == _ticket) playing.value = null;
    }
  }

  static Future<void> stop() async {
    _ticket++;
    paused.value = false;
    playing.value = null;
    await _voice?.stop();
  }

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
