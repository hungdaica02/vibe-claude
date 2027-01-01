import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'package:web/web.dart' as web;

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
