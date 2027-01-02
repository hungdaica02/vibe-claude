import 'dart:js_interop';
import 'dart:typed_data';

@JS('beSpeech')
external _Speech? get _speech;

extension type _Speech(JSObject _) implements JSObject {
  external bool get canListen;
  external void say(String text, double rate, JSFunction done, String lang);
  external void awake(bool on);
  external void play(String player, JSUint8Array bytes, String type, double rate, JSFunction done);
  external void pause(String player);
  external void resume(String player);
  external void stop(String player);
  external void hush();
  external void hear(JSFunction result);
  external void stopHearing();
}

bool get canListen => _speech?.canListen ?? false;

/// Phát một file tiếng. [done] báo true khi phát hết, false khi không phát được; bị ngắt thì không báo.
void play(String player, Uint8List bytes, String type, double rate, void Function(bool ok) done) {
  final s = _speech;
  s == null ? done(false) : s.play(player, bytes.toJS, type, rate, ((JSBoolean ok) => done(ok.toDart)).toJS);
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
