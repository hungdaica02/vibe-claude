bool get canListen => false;
void say(String text, double rate, void Function() done) => done();
void hush() {}
void hear(void Function(String text, String error) result) => result('', 'unsupported');
void stopHearing() {}
