/// Tách tiếng Việt thành âm đầu, vần, dấu thanh.
const _vowels = ['aàáảãạ', 'ăằắẳẵặ', 'âầấẩẫậ', 'eèéẻẽẹ', 'êềếểễệ', 'iìíỉĩị', 'oòóỏõọ', 'ôồốổỗộ', 'ơờớởỡợ', 'uùúủũụ', 'ưừứửữự', 'yỳýỷỹỵ'];
const tones = ['không dấu', 'dấu huyền', 'dấu sắc', 'dấu hỏi', 'dấu ngã', 'dấu nặng'];
const onsets = ['ngh', 'ng', 'nh', 'ch', 'gh', 'gi', 'kh', 'ph', 'qu', 'th', 'tr', 'b', 'c', 'd', 'đ', 'g', 'h', 'k', 'l', 'm', 'n', 'p', 'r', 's', 't', 'v', 'x'];

(String, int) stripTone(String w) {
  var tone = 0;
  final b = StringBuffer();
  for (final c in w.split('')) {
    final v = _vowels.where((v) => v.contains(c)).firstOrNull;
    if (v == null) { b.write(c); continue; }
    if (v.indexOf(c) > 0) tone = v.indexOf(c);
    b.write(v[0]);
  }
  return (b.toString(), tone);
}

class Syl {
  final String word, onset, rhyme;
  final int tone;
  const Syl(this.word, this.onset, this.rhyme, this.tone);
  factory Syl.of(String w) {
    final (s, t) = stripTone(w);
    final o = onsets.where((o) => s.startsWith(o) && s.length > o.length).firstOrNull ?? '';
    return Syl(w, o, s.substring(o.length), t);
  }
}

/// Cách đọc âm đầu theo lối đánh vần.
const sounds = {
  'b': 'bờ', 'c': 'cờ', 'd': 'dờ', 'đ': 'đờ', 'g': 'gờ', 'gh': 'gờ kép', 'h': 'hờ', 'k': 'ca', 'kh': 'khờ', 'l': 'lờ', 'm': 'mờ', 'n': 'nờ',
  'ng': 'ngờ', 'ngh': 'ngờ kép', 'nh': 'nhờ', 'p': 'pờ', 'ph': 'phờ', 'qu': 'quờ', 'gi': 'giờ', 'r': 'rờ', 's': 'sờ', 't': 'tờ', 'th': 'thờ',
  'tr': 'trờ', 'ch': 'chờ', 'v': 'vờ', 'x': 'xờ',
};
/// Các âm dễ lẫn khi đọc: không đặt cạnh nhau làm đáp án.
const _alike = [{'c', 'k', 'qu'}, {'g', 'gh', 'gi'}, {'ng', 'ngh'}, {'d', 'gi', 'r'}, {'s', 'x'}, {'ch', 'tr'}, {'l', 'n'}];
bool alike(String a, String b) => a == b || _alike.any((s) => s.contains(a) && s.contains(b));
