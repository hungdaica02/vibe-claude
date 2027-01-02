// Xuất danh sách lời giảng cho tool/build_voice.py: flutter test --no-pub tool/voice_list.dart
import 'dart:convert';
import 'dart:io';
import 'package:be_hoc_tieng_anh/data.dart';
import 'package:be_hoc_tieng_anh/teach.dart';
import 'package:flutter_test/flutter_test.dart';

void main() => test('xuất lời giảng', () {
  final packs = <String, Map<String, List<String>>>{};
  final ids = <String, String>{};
  for (var n = 1; n <= 9; n++) {
    final m = VoiceMap(Grade.parse(n, File('assets/book/g$n/data.json').readAsStringSync()));
    for (final e in m.packs.entries) {
      for (final s in e.value) {
        final t = '${s.lang}|${s.text}';
        expect(ids.putIfAbsent(s.id, () => t), t, reason: 'trùng mã');
        (packs[e.key] ??= {})[s.id] = [s.lang, s.text];
      }
    }
  }
  File('build/voice/list.json').writeAsStringSync(jsonEncode(packs));
  // ignore: avoid_print
  print('${packs.length} gói, ${ids.length} lời, ${ids.values.fold(0, (a, t) => a + t.length)} chữ');
});
