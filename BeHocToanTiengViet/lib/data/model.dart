import 'dart:math';

enum Subject { toan, tv }

/// Hình minh hoạ cho thẻ bài học và câu hỏi (vẽ ở figs.dart).
sealed class Fig { const Fig(); }
class ArtFig extends Fig { final String art; const ArtFig(this.art); }
/// Chữ hoặc phép tính cỡ lớn.
class BigFig extends Fig { final String text; const BigFig(this.text); }
/// [n] hình [art], gạch đi [cross] hình cuối; có thể thêm nhóm thứ hai.
class CountFig extends Fig {
  final String art; final int n, cross; final String? art2; final int n2;
  const CountFig(this.art, this.n, {this.cross = 0, this.art2, this.n2 = 0});
}
class ShapeFig extends Fig { final List<String> shapes; const ShapeFig(this.shapes); }
class ClockFig extends Fig { final int hour, minute; const ClockFig(this.hour, [this.minute = 0]); }
/// Bảng trăm (100 ô), thẻ chục (thanh 10 ô) và đơn vị (ô lẻ).
class BlocksFig extends Fig { final int hundreds, tens, ones; const BlocksFig(this.tens, this.ones, {this.hundreds = 0}); }
/// Sơ đồ tách gộp; null là ô dấu hỏi.
class BondFig extends Fig { final int? whole, a, b; const BondFig(this.whole, this.a, this.b); }
/// Bút chì dài [cm], đầu trái đặt ở vạch [from].
class RulerFig extends Fig { final int cm, from; const RulerFig(this.cm, {this.from = 0}); }
/// Hình ghép từ nhiều mảnh, toạ độ trong khung 300 × 170. Mảnh 2 điểm là đoạn thẳng.
class LinesFig extends Fig { final String id; final List<List<(double, double)>> polys; final List<(String, double, double)> labels; const LinesFig(this.id, this.polys, [this.labels = const []]); }
/// Tháp số: ô trên bằng tổng hai ô dưới. null là ô dấu hỏi, −1 là ô trống.
class PyramidFig extends Fig { final List<List<int?>> rows; const PyramidFig(this.rows); }
/// Tờ lịch tháng: ngày 1 rơi vào thứ [start] (0 là thứ Hai), tháng có [days] ngày.
class CalFig extends Fig { final int start, days; const CalFig(this.start, this.days); }
/// Biểu đồ tranh: hình, tên, số lượng của từng hàng.
class PictoFig extends Fig { final List<(String, String, int)> rows; const PictoFig(this.rows); }
class PosFig extends Fig { final String first, second; final bool vertical; const PosFig(this.first, this.second, this.vertical); }
class StoryFig extends Fig { final String title, text; const StoryFig(this.title, this.text); }

enum Kind { pick, number, order }

class Q {
  final Kind kind;
  final String text, why;
  final String? say;     // câu đọc thành tiếng, nếu khác [text]
  final Fig? fig;
  final List<String> options; // pick: lựa chọn; order: các mảnh đã xáo
  final String answer;
  final List<String> order;   // order: các mảnh theo thứ tự đúng
  final String unit;          // number: đơn vị đi kèm
  const Q._(this.kind, this.text, this.answer, {this.options = const [], this.order = const [], this.why = '', this.say, this.fig, this.unit = ''});

  /// Chọn một đáp án: lấy tối đa 3 đáp án sai trong [wrong], xáo trộn.
  factory Q.pick(Random r, String text, String answer, Iterable<String> wrong, {String why = '', String? say, Fig? fig, int max = 3}) {
    final w = ({...wrong}..remove(answer)).toList()..shuffle(r);
    return Q._(Kind.pick, text, answer, options: [answer, ...w.take(max)]..shuffle(r), why: why, say: say, fig: fig);
  }
  /// Chọn một đáp án, giữ nguyên thứ tự lựa chọn (vd dấu > < =).
  factory Q.fixed(String text, String answer, List<String> options, {String why = '', String? say, Fig? fig}) =>
      Q._(Kind.pick, text, answer, options: options, why: why, say: say, fig: fig);
  factory Q.number(String text, int answer, {String why = '', String? say, Fig? fig, String unit = ''}) =>
      Q._(Kind.number, text, '$answer', why: why, say: say, fig: fig, unit: unit);
  factory Q.order(Random r, String text, List<String> order, {String join = ' ', String why = '', String? say}) {
    final o = [...order];
    for (var i = 0; i < 20 && o.join('|') == order.join('|'); i++) { o.shuffle(r); }
    return Q._(Kind.order, text, order.join(join), order: order, options: o, why: why, say: say);
  }

  bool check(String v) => v == answer;

  /// Hai câu cùng khoá là trùng nhau (không kể thứ tự đáp án).
  String get key {
    final f = switch (fig) {
      null => '', ArtFig f => f.art, BigFig f => f.text, CountFig f => '${f.art}${f.n}-${f.cross}-${f.art2}${f.n2}',
      ShapeFig f => f.shapes.join(), ClockFig f => '${f.hour}:${f.minute}', BlocksFig f => '${f.hundreds}.${f.tens}.${f.ones}',
      BondFig f => '${f.whole}=${f.a}+${f.b}', RulerFig f => '${f.cm}@${f.from}', LinesFig f => f.id, PyramidFig f => '${f.rows}', CalFig f => '${f.start}/${f.days}', PictoFig f => '${f.rows}', PosFig f => '${f.first}/${f.second}/${f.vertical}', StoryFig f => f.title,
    };
    return '$text|$f|$answer';
  }
  String get spoken => speakable(say ?? text);
}

/// Đổi kí hiệu toán thành lời để máy đọc.
String speakable(String s) => s
    .replaceAllMapped(RegExp(r'(?<=\d) (?=\d{3}(?!\d))'), (_) => '')
    .replaceAll('km/giờ', 'ki lô mét trên giờ')
    .replaceAllMapped(RegExp(r'(?<![\wÀ-ỹ])(cm|dm|m)([²³])'), (m) => '${const {'cm': 'xăng ti mét', 'dm': 'đề xi mét', 'm': 'mét'}[m[1]]} ${m[2] == '²' ? 'vuông' : 'khối'}')
    .replaceAll('³√', ' căn bậc ba của ').replaceAll('√', ' căn bậc hai của ')
    .replaceAllMapped(RegExp(r'[⁰¹²³⁴⁵⁶⁷⁸⁹]'), (m) => m[0] == '²' ? ' bình phương' : ' mũ ${'⁰¹²³⁴⁵⁶⁷⁸⁹'.indexOf(m[0]!)}')
    .replaceAllMapped(RegExp(r'\|−(\d+)\|'), (m) => 'giá trị tuyệt đối của âm ${m[1]}')
    .replaceAllMapped(RegExp(r'(\d+|x)/(\d+)'), (m) => '${m[1]} phần ${m[2]}').replaceAllMapped(RegExp(r'(?<=[AB-Z]{2})/(?=[A-Z]{2})'), (_) => ' trên ').replaceAll('/', ' phần ')
    .replaceAllMapped(RegExp(r'(^|[(=<>;:] ?|là: |và |là |, )−(?=[\d ]|căn|x)'), (m) => '${m[1]}âm ')
    .replaceAll('°', ' độ').replaceAll('%', ' phần trăm').replaceAll('Δ', 'đen ta').replaceAll('π', ' pi').replaceAll('≈', ' gần bằng ')
    .replaceAll('“', '').replaceAll('”', '')
    .replaceAll(RegExp(r'\bcm\b'), 'xăng ti mét')
    .replaceAll(RegExp(r'\bkg\b'), 'ki lô gam').replaceAll(RegExp(r'\bdm\b'), 'đề xi mét').replaceAll(RegExp(r'\bkm\b'), 'ki lô mét')
    .replaceAllMapped(RegExp(r'(\d) m(?![\wÀ-ỹ])'), (m) => '${m[1]} mét')
    .replaceAll('×', ' nhân ').replaceAllMapped(RegExp(r'(\d) : (\d)'), (m) => '${m[1]} chia ${m[2]}')
    .replaceAll('+', ' cộng ').replaceAll('−', ' trừ ').replaceAll('= ?', ' bằng mấy?').replaceAll('=', ' bằng ')
    .replaceAll('>', ' lớn hơn ').replaceAll('<', ' bé hơn ').replaceAll('…', ', ').replaceAll(RegExp(r' +'), ' ').trim();

/// Một thẻ giảng bài.
class Tip {
  final Fig fig;
  final String text;
  final String? say;
  const Tip(this.fig, this.text, {this.say});
  String get spoken => speakable(say ?? text);
}

typedef Gen = Q Function(Random r);

class Lesson {
  final String id, title, art;
  final Subject subject;
  final int stage; // chặng: càng lớn càng khó
  final List<Tip> tips;
  final List<Gen> gens; // xếp từ dễ đến khó
  final List<String>? talk; // lời cô giảng thêm cho từng thẻ; null thì lấy ở teach_talk.dart
  final List<Gen> more; // câu thêm về sau: để riêng để các câu đã thu tiếng từ [gens] không đổi
  const Lesson(this.id, this.subject, this.stage, this.title, this.art, this.tips, this.gens, {this.talk, this.more = const []});
  List<Gen> get all => [...gens, ...more];
  int get grade => gradeOf(stage);
}

/// Lớp 1: chặng 1–10, lớp 2: 11–16, từ lớp 3 mỗi lớp 3 chặng.
int firstStage(int grade) => grade == 1 ? 1 : grade == 2 ? 11 : 17 + (grade - 3) * 3;
int gradeOf(int stage) => stage < 11 ? 1 : stage < 17 ? 2 : 3 + (stage - 17) ~/ 3;

T one<T>(Random r, List<T> l) => l[r.nextInt(l.length)];
/// Số ngẫu nhiên từ [a] đến [b], tính cả hai đầu.
int rnd(Random r, int a, int b) => a + r.nextInt(b - a + 1);
String cap(String s) => s[0].toUpperCase() + s.substring(1);

/// Ngẫu nhiên cho kết quả giống hệt nhau trên mọi máy: file mp3 được tạo sẵn cho đúng các câu này.
class SameRandom implements Random {
  int _s;
  SameRandom(String seed) : _s = seed.codeUnits.fold(7, (a, c) => (a * 131 + c) % 2147483647);
  SameRandom.at(this._s);
  int get state => _s;
  @override
  int nextInt(int max) { _s = (_s * 48271 + 11) % 2147483647; return (_s ~/ 64) % max; }
  @override
  double nextDouble() => nextInt(1 << 24) / (1 << 24);
  @override
  bool nextBool() => nextInt(2) == 1;
}
