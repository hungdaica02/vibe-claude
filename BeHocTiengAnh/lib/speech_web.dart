import 'dart:js_interop';

@JS('beSpeech')
external _Speech? get _speech;

extension type _Speech(JSObject _) implements JSObject {
  external bool get canListen;
  external void say(String text, double rate, JSFunction done, String lang);
  external bool get hasEnglish;
  external void awake(bool on);
  external void hush();
  external void hear(JSFunction result);
  external void stopHearing();
}

bool get canListen => _speech?.canListen ?? false;
bool get hasEnglish => _speech?.hasEnglish ?? false;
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
