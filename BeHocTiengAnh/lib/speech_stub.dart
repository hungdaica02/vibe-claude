import 'dart:typed_data';

bool get canListen => false;
bool get tv => false;
bool get blocked => false;
void fetchAhead(String url) {}
void play(String player, {String? url, Uint8List? bytes, String how = '', double rate = 1, required void Function(bool ok) done}) => done(false);
void pause(String player) {}
void resume(String player) {}
void stop(String player) {}
void awake(bool on) {}
void say(String text, double rate, void Function() done, [String lang = 'en']) => done();
void hush() {}
void hear(void Function(String text, String error) result) => result('', 'unsupported');
void stopHearing() {}
