import 'heard.dart';

void speak(String text) {}
void stopSpeaking() {}
bool hasVietnameseVoice() => true;
Future<Heard> playClip(String url, [double rate = 1]) async => Heard.done;
void stopClip() {}
void preloadClip(String url) {}
Future<void> speakWait(String text) async {}
void keepAwake(bool on) {}
int clipMs() => 0;
Future<String?> fetchText(String url) async => null;
