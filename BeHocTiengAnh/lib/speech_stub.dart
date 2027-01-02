bool get canListen => false;
bool get hasEnglish => false;
void awake(bool on) {}
void say(String text, double rate, void Function() done, [String lang = 'en']) => done();
void hush() {}
void hear(void Function(String text, String error) result) => result('', 'unsupported');
void stopHearing() {}
