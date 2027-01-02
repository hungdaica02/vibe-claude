import 'dart:js_interop';
import 'dart:typed_data';

@JS('beSpeech')
external _Speech? get _speech;

extension type _Speech(JSObject _) implements JSObject {
  external bool get canListen;
  external void say(String text, double rate, JSFunction done, String lang);
  external void awake(bool on);
  external bool get tv;
  external bool get blocked;
  external void fetchAhead(String url);
  external void play(String player, JSAny src, String how, double rate, JSFunction done);
  external void pause(String player);
  external void resume(String player);
  external void stop(String player);
  external void hush();
  external void hear(JSFunction result);
  external void stopHearing();
}

bool get canListen => _speech?.canListen ?? false;

/// Chạy trên tivi: ưu tiên bản thu phát được bằng link.
bool get tv => _speech?.tv ?? false;
/// Lần phát vừa rồi bị trình duyệt chặn vì chưa có lần bấm nào.
bool get blocked => _speech?.blocked ?? false;
/// Tải sẵn để lát nữa phát ngay.
void fetchAhead(String url) => _speech?.fetchAhead(url);

/// Phát một link ([url]) hoặc nội dung file ([bytes]). [done] báo true khi phát hết, false khi không phát được; bị ngắt thì không báo.
/// [how]: '' tự chọn, 'blob' hoặc 'wa' để ép cách phát khi thử loa.
void play(String player, {String? url, Uint8List? bytes, String how = '', double rate = 1, required void Function(bool ok) done}) {
  final s = _speech;
  s == null ? done(false) : s.play(player, url?.toJS ?? bytes!.toJS, how, rate, ((JSBoolean ok) => done(ok.toDart)).toJS);
}
void pause(String player) => _speech?.pause(player);
void resume(String player) => _speech?.resume(player);
void stop(String player) => _speech?.stop(player);
void awake(bool on) => _speech?.awake(on);
void say(String text, double rate, void Function() done, [String lang = 'en']) {
  final s = _speech;
  s == null ? done() : s.say(text, rate, done.toJS, lang);
}
void hush() => _speech?.hush();
void hear(void Function(String text, String error) result) {
  final s = _speech;
  s == null ? result('', 'unsupported') : s.hear(((JSString t, JSString e) => result(t.toDart, e.toDart)).toJS);
}
void stopHearing() => _speech?.stopHearing();
