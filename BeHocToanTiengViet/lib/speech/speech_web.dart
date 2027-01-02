import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'package:web/web.dart' as web;
import 'heard.dart';

web.SpeechSynthesis? get _synth => globalContext.has('speechSynthesis') ? web.window.speechSynthesis : null;

web.SpeechSynthesisVoice? _voice() {
  final l = (_synth?.getVoices().toDart ?? const <web.SpeechSynthesisVoice>[]).where((v) => v.lang.toLowerCase().startsWith('vi')).toList();
  // Giọng "Natural"/"Google" nghe tự nhiên hơn giọng cài kèm máy.
  return l.where((v) => v.name.contains('Natural') || v.name.contains('Google')).firstOrNull ?? l.firstOrNull;
}

bool hasVietnameseVoice() => _voice() != null;

web.SpeechSynthesisUtterance? _now; // giữ tham chiếu, nếu không Chrome có thể ngắt giữa chừng

void speak(String text) {
  final s = _synth;
  if (s == null) return;
  s.cancel();
  final v = _voice();
  // Có danh sách giọng mà không có tiếng Việt: im lặng còn hơn đọc bằng giọng Anh.
  if (v == null && s.getVoices().toDart.isNotEmpty) return;
  final u = web.SpeechSynthesisUtterance(text)..lang = 'vi-VN'..rate = .85;
  if (v != null) u.voice = v;
  _now = u;
  s.speak(_now!);
}

void stopSpeaking() => _synth?.cancel();

/// Chờ đủ lâu để đọc xong [text], kể cả khi máy không có giọng (bé vẫn kịp nhìn chữ).
Future<void> speakWait(String text) async {
  final guess = Duration(milliseconds: 1200 + text.split(' ').length * 420);
  if (!hasVietnameseVoice()) return Future.delayed(guess);
  speak(text);
  final end = Completer<void>();
  void finish(web.Event _) { if (!end.isCompleted) end.complete(); }
  _now?.onend = finish.toJS;
  _now?.onerror = finish.toJS;
  await end.future.timeout(guess * 2, onTimeout: () {});
}

// Dùng lại một thẻ audio: trình duyệt tivi và Safari chỉ cho phát tự động trên thẻ đã được bấm phát.
web.HTMLAudioElement? _audio;
Completer<Heard>? _clip;

/// Đoạn đang phát đã chạy được bao nhiêu mili giây (theo bản thu, không tính tốc độ phát).
int clipMs() => ((_audio?.currentTime ?? 0) * 1000).round();

Future<String?> fetchText(String url) async {
  final r = await web.window.fetch(url.toJS).toDart;
  return r.ok ? (await r.text().toDart).toDart : null;
}

Future<Heard> playClip(String url, [double rate = 1]) {
  stopClip();
  final a = _audio ??= web.HTMLAudioElement(), c = _clip = Completer<Heard>();
  Timer? guard;
  void end(Heard h) { guard?.cancel(); if (!c.isCompleted) c.complete(h); }
  // Mạng đứng hoặc máy treo: quá 15 giây không nhúc nhích thì bỏ qua đoạn này.
  void alive() { guard?.cancel(); if (!c.isCompleted) guard = Timer(const Duration(seconds: 15), () { if (identical(_clip, c)) a.pause(); end(Heard.failed); }); }
  a.onended = ((web.Event _) => end(Heard.done)).toJS;
  a.onerror = ((web.Event _) => end(Heard.failed)).toJS;
  a.ontimeupdate = ((web.Event _) => alive()).toJS;
  a.defaultPlaybackRate = rate; // giữ nguyên cao độ giọng
  a.src = url;
  alive();
  a.play().toDart.then((_) {}, onError: (Object e) {
    final blocked = '$e'.contains('NotAllowed');
    if ('$e'.contains('Abort')) return; // bị đoạn sau thay thế
    end(blocked ? Heard.blocked : Heard.failed);
  });
  return c.future;
}

void stopClip() {
  final c = _clip;
  _clip = null;
  _audio?.pause();
  if (c != null && !c.isCompleted) c.complete(Heard.stopped);
}

/// Tải trước để sang đoạn sau không bị khựng.
void preloadClip(String url) => web.window.fetch(url.toJS).toDart.then((_) {}, onError: (_) {});

web.WakeLockSentinel? _lock;
/// Giữ màn hình sáng trong lúc dạy. Trình duyệt cũ không có thì thôi.
Future<void> keepAwake(bool on) async {
  try {
    if (!on) { await _lock?.release().toDart; _lock = null; return; }
    if ((web.window.navigator as JSObject).has('wakeLock')) _lock = await web.window.navigator.wakeLock.request('screen').toDart;
  } catch (_) {}
}
