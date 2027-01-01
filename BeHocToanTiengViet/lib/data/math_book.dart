import 'dart:math';
import 'math.dart';
import 'math_more.dart';
import 'model.dart';

/// Bài bổ sung theo các dạng trong sách ôn hè lớp 1 lên 2 và lớp 2 lên 3; số liệu, lời văn, hình vẽ tự soạn.

/// Đọc số có ba chữ số.
String readNumber3(int n) {
  const d = ['không', 'một', 'hai', 'ba', 'bốn', 'năm', 'sáu', 'bảy', 'tám', 'chín'];
  final h = n ~/ 100, t = n % 100;
  return '${d[h]} trăm${t == 0 ? '' : t < 10 ? ' linh ${t == 4 ? 'tư' : d[t]}' : ' ${readNumber(t)}'}';
}

String _low(String day) => day.replaceFirst('T', 't').replaceFirst('C', 'c');
/// Số cộng thêm vào [s] mà không nhớ, kết quả không quá 99.
int _plus(Random r, int s) { final v = rnd(r, 0, min(3, 9 - s ~/ 10)) * 10 + rnd(r, 0, 9 - s % 10); return v > 0 ? v : s % 10 < 9 ? 1 : s < 90 ? 10 : 0; }
/// Số bớt đi từ [s] mà không mượn.
int _minus(Random r, int s) { final v = rnd(r, 0, s ~/ 10) * 10 + rnd(r, 0, s % 10); return v == 0 ? (s % 10 > 0 ? 1 : 10) : v; }
/// Số có hai chữ số, chừa chỗ để cộng thêm không nhớ.
int _start(Random r) => rnd(r, 2, 5) * 10 + rnd(r, 2, 6);

Lesson _m(int stage, String id, String title, String art, List<Tip> tips, List<Gen> gens) => Lesson(id, Subject.toan, stage, title, art, tips, gens);

// ---- Hình ghép ----
LinesFig _fan(int n) => LinesFig('fan$n', [for (var i = 0; i < n; i++) [(130, 8), (20 + 260 / n * i, 160), (20 + 260 / n * (i + 1), 160)]]);
LinesFig _row(int n) => LinesFig('row$n', [for (var i = 0; i < n; i++) _box(150 - 30.0 * n + 60 * i, 30, 60, 100)]);
LinesFig _grid(int rows, int cols) { final a = rows == 3 ? 50.0 : 65.0; return LinesFig('grid$rows$cols', [for (var y = 0; y < rows; y++) for (var x = 0; x < cols; x++) _box(150 - a * cols / 2 + a * x, 85 - a * rows / 2 + a * y, a, a)]); }
List<(double, double)> _box(double x, double y, double w, double h) => [(x, y), (x + w, y), (x + w, y + h), (x, y + h)];
const _cross = LinesFig('cross', [[(75, 10), (225, 10), (150, 85)], [(225, 10), (225, 160), (150, 85)], [(225, 160), (75, 160), (150, 85)], [(75, 160), (75, 10), (150, 85)]]);
const _half = LinesFig('half', [[(75, 10), (225, 10), (75, 160)], [(225, 10), (225, 160), (75, 160)]]);

Q _fanQ(Random r) { final n = rnd(r, 2, 4), all = n * (n + 1) ~/ 2; return Q.number('Hình vẽ có tất cả bao nhiêu hình tam giác?', all, fig: _fan(n), why: 'Có $n tam giác nhỏ và ${all - n} tam giác do các hình nhỏ ghép lại. Tất cả $all.'); }
Q _rowQ(Random r) { final n = rnd(r, 2, 4), all = n * (n + 1) ~/ 2; return Q.number('Hình vẽ có tất cả bao nhiêu hình chữ nhật?', all, fig: _row(n), why: 'Có $n hình nhỏ và ${all - n} hình do các hình nhỏ ghép lại. Tất cả $all.'); }
Q _gridQ(Random r) {
  final (a, b) = one(r, const [(2, 2), (2, 3), (2, 4), (3, 3)]); var all = 0;
  for (var k = 1; k <= a; k++) { all += (a - k + 1) * (b - k + 1); }
  return Q.number('Hình vẽ có tất cả bao nhiêu hình vuông, cả nhỏ lẫn lớn?', all, fig: _grid(a, b), why: 'Có ${a * b} hình vuông nhỏ và ${all - a * b} hình vuông lớn hơn do các hình nhỏ ghép lại. Tất cả $all.');
}
Q _crossQ(Random r) => r.nextBool()
    ? Q.number('Hình vẽ có tất cả bao nhiêu hình tam giác?', 8, fig: _cross, why: 'Có 4 tam giác nhỏ và 4 tam giác do 2 hình nhỏ ghép lại. Tất cả 8.')
    : Q.number('Hình vẽ có tất cả bao nhiêu hình tam giác?', 2, fig: _half, why: 'Đường chéo chia hình vuông thành 2 tam giác.');

/// Đường gấp khúc [cm].length đoạn.
LinesFig _zigzag(List<int> cm) {
  const at = [(20.0, 120.0), (95.0, 40.0), (180.0, 125.0), (270.0, 50.0)];
  return LinesFig('zig${cm.join('-')}', [for (var i = 0; i < cm.length; i++) [at[i], at[i + 1]]], [
    for (var i = 0; i <= cm.length; i++) ('ABCD'[i], at[i].$1, at[i].$2 + (i.isOdd ? -20 : 22)),
    for (var i = 0; i < cm.length; i++) ('${cm[i]} cm', (at[i].$1 + at[i + 1].$1) / 2 + (i.isOdd ? 30 : -32), (at[i].$2 + at[i + 1].$2) / 2 - 8),
  ]);
}
LinesFig _points(int n) => LinesFig('pts$n', [for (var i = 0; i < n - 1; i++) [(20 + 260 / (n - 1) * i, 85), (20 + 260 / (n - 1) * (i + 1), 85)]],
    [for (var i = 0; i < n; i++) ('ABCDE'[i], 20 + 260 / (n - 1) * i, 60)]);

// ---- Lịch ----
CalFig _month(Random r) => CalFig(r.nextInt(7), rnd(r, 28, 31));
int _wd(CalFig c, int d) => (c.start + d - 1) % 7;

// ---- Biểu đồ ----
PictoFig _chart(Random r) {
  final l = [...const [('red_apple', 'Táo'), ('banana', 'Chuối'), ('lemon', 'Chanh'), ('strawberry', 'Dâu'), ('mango', 'Xoài'), ('cherries', 'Anh đào')]]..shuffle(r), n = distinct(r, 3, 2, 8);
  return PictoFig([for (var i = 0; i < 3; i++) (l[i].$1, l[i].$2, n[i])]);
}

const _chance = ['Có thể', 'Chắc chắn', 'Không thể'];
(int, int) _carryAdd(Random r) { // cộng có nhớ, tổng dưới 1000
  while (true) { final a = rnd(r, 105, 790), b = rnd(r, 105, 989 - a < 105 ? 105 : 989 - a); if (a + b < 1000 && (a % 10 + b % 10 > 9) != (a ~/ 10 % 10 + b ~/ 10 % 10 > 9)) return (a, b); }
}
(int, int) _noCarry(Random r, {bool sub = false}) {
  int d(int lo, int hi) => rnd(r, lo, hi);
  final h = d(sub ? 2 : 1, sub ? 9 : 7), t = d(0, 9), o = d(0, 9);
  return sub ? (h * 100 + t * 10 + o, d(1, h - 1) * 100 + d(0, t) * 10 + d(0, o)) : (h * 100 + t * 10 + o, d(1, 9 - h) * 100 + d(0, 9 - t) * 10 + d(0, 9 - o));
}

final bookMath = <Lesson>[
  _m(7, 'm-aihon', 'Ai cao hơn, ai nhiều hơn?', 'trophy', const [
    Tip(BigFig('94 > 92 > 89'), 'Muốn biết ai cao nhất thì so sánh các số rồi tìm số lớn nhất', say: 'Muốn biết ai cao nhất thì so sánh các số rồi tìm số lớn nhất'),
    Tip(ArtFig('trophy'), 'An cao hơn Bình, Bình cao hơn Chi. Vậy An cao nhất, Chi thấp nhất'),
  ], [
    (r) {
      final n = [...names]..shuffle(r), v = distinct(r, 3, 80, 99), big = r.nextBool(), k = v.indexOf(v.reduce(big ? max : min));
      return Q.pick(r, '${n[0]} cao ${v[0]} cm, ${n[1]} cao ${v[1]} cm, ${n[2]} cao ${v[2]} cm. Ai ${big ? 'cao' : 'thấp'} nhất?', n[k], n.take(3), why: 'Số ${big ? 'lớn' : 'bé'} nhất là ${v[k]}, đó là ${n[k]}.');
    },
    (r) {
      final n = [...names]..shuffle(r), v = distinct(r, 3, 20, 60), big = r.nextBool(), k = v.indexOf(v.reduce(big ? max : min)); final (art, t) = one(r, gifts);
      return Q.pick(r, '${n[0]} có ${v[0]} $t, ${n[1]} có ${v[1]} ${unitOf(t)}, ${n[2]} có ${v[2]} ${unitOf(t)}. Ai có ${big ? 'nhiều' : 'ít'} nhất?', n[k], n.take(3), fig: ArtFig(art), why: 'Số ${big ? 'lớn' : 'bé'} nhất là ${v[k]}, đó là ${n[k]}.');
    },
    (r) {
      final n = [...names]..shuffle(r), up = r.nextBool(); final (w, top, low) = one(r, const [('cao hơn', 'cao nhất', 'thấp nhất'), ('hái nhiều cam hơn', 'hái nhiều cam nhất', 'hái ít cam nhất'), ('chạy nhanh hơn', 'chạy nhanh nhất', 'chạy chậm nhất')]);
      return Q.pick(r, '${n[0]} $w ${n[1]}. ${n[1]} $w ${n[2]}. Ai ${up ? top : low}?', up ? n[0] : n[2], n.take(3), why: 'Xếp theo thứ tự: ${n[0]}, ${n[1]}, ${n[2]}.');
    },
  ]),
  _m(8, 'm-demhinh', 'Đếm hình ghép', 'puzzle_piece', [
    Tip(_fan(2), 'Có 2 tam giác nhỏ. Ghép lại được thêm 1 tam giác lớn. Tất cả 3 hình'),
    Tip(_grid(2, 2), 'Có 4 hình vuông nhỏ và 1 hình vuông lớn. Tất cả 5 hình'),
    const Tip(ArtFig('puzzle_piece'), 'Mẹo: đếm hình nhỏ trước, rồi đếm hình ghép từ 2 hình, 3 hình'),
  ], [countShape, _fanQ, _rowQ, _crossQ, _gridQ]),
  _m(8, 'm-thuoc2', 'Đo khi không bắt đầu từ số 0', 'pencil', const [
    Tip(RulerFig(4, from: 2), 'Bút bắt đầu ở vạch 2, kết thúc ở vạch 6. Dài 6 − 2 = 4 cm', say: 'Bút bắt đầu ở vạch 2, kết thúc ở vạch 6. Lấy 6 trừ 2 bằng 4. Bút dài 4 xăng ti mét'),
  ], [
    (r) { final a = rnd(r, 1, 5), n = rnd(r, 2, 10 - a); return Q.number('Bút chì dài bao nhiêu xăng-ti-mét?', n, unit: 'cm', say: 'Bút chì dài bao nhiêu xăng ti mét?', fig: RulerFig(n, from: a), why: 'Từ vạch $a đến vạch ${a + n}: ${a + n} − $a = $n.'); },
    (r) { final a = rnd(r, 1, 4), n = rnd(r, 2, 6); return Q.number('Một đầu sợi dây ở vạch $a, đầu kia ở vạch ${a + n}. Sợi dây dài bao nhiêu xăng-ti-mét?', n, unit: 'cm', why: '${a + n} − $a = $n.'); },
    (r) { final (a, b) = (rnd(r, 3, 9) * 10 + rnd(r, 3, 9), rnd(r, 1, 2) * 10 + rnd(r, 0, 3)); return Q.number('Sợi dây dài $a cm, cắt đi $b cm. Còn lại bao nhiêu xăng-ti-mét?', a - b, unit: 'cm', why: '$a − $b = ${a - b}.'); },
  ]),
  _m(9, 'm-baso', 'Tính ba số trong phạm vi 100', 'musical_notes', const [
    Tip(BigFig('45 + 21 − 33'), 'Tính lần lượt từ trái sang phải: 45 + 21 = 66, rồi 66 − 33 = 33'),
  ], [
    (r) { final a = rnd(r, 1, 4) * 10, b = rnd(r, 1, 3) * 10, c = rnd(r, 1, (a + b) ~/ 10) * 10; return Q.number('$a + $b − $c = ?', a + b - c, fig: BigFig('$a + $b − $c'), why: '$a + $b = ${a + b}, rồi ${a + b} − $c = ${a + b - c}.'); },
    (r) { final a = _start(r), b = _plus(r, a), c = _minus(r, a + b); return Q.number('$a + $b − $c = ?', a + b - c, fig: BigFig('$a + $b − $c'), why: '$a + $b = ${a + b}, rồi ${a + b} − $c = ${a + b - c}.'); },
    (r) { final a = _start(r) + 30, b = _minus(r, a), c = _plus(r, a - b); return Q.number('$a − $b + $c = ?', a - b + c, fig: BigFig('$a − $b + $c'), why: '$a − $b = ${a - b}, rồi ${a - b} + $c = ${a - b + c}.'); },
  ]),
  _m(9, 'm-chuoi', 'Đoàn tàu phép tính', 'bus', const [
    Tip(BigFig('12 → 17 → 14'), 'Bắt đầu từ 12, cộng 5 được 17, trừ 3 được 14. Tính từng toa một', say: 'Bắt đầu từ 12, cộng 5 được 17, trừ 3 được 14. Tính từng toa một'),
  ], [
    (r) { final a = rnd(r, 3, 6), b = rnd(r, 1, 10 - a), c = rnd(r, 1, a + b); return Q.number('Bắt đầu từ $a, cộng $b, rồi trừ $c. Được số nào?', a + b - c, why: '$a → ${a + b} → ${a + b - c}.'); },
    (r) { final a = _start(r), b = _plus(r, a), c = _minus(r, a + b); return Q.number('Bắt đầu từ $a, cộng $b, rồi trừ $c. Được số nào?', a + b - c, why: '$a → ${a + b} → ${a + b - c}.'); },
    (r) { final a = _start(r), b = _plus(r, a), x = a + b, c = _minus(r, x), y = x - c, d = _plus(r, y); return Q.number('Bắt đầu từ $a, cộng $b, trừ $c, rồi cộng $d. Được số nào?', y + d, why: '$a → $x → $y → ${y + d}.'); },
  ]),
  _m(9, 'm-tolich', 'Đọc tờ lịch tháng', 'mantelpiece_clock', const [
    Tip(CalFig(2, 30), 'Mỗi cột là một thứ trong tuần. Tìm ngày, rồi nhìn lên đầu cột để biết là thứ mấy'),
    Tip(BigFig('28, 29, 30, 31'), 'Một tháng có 30 hoặc 31 ngày. Riêng tháng Hai có 28 hoặc 29 ngày', say: 'Một tháng có 30 hoặc 31 ngày. Riêng tháng Hai có 28 hoặc 29 ngày'),
  ], [
    (r) { final c = _month(r), d = rnd(r, 1, c.days); return Q.pick(r, 'Ngày $d là thứ mấy?', days[_wd(c, d)], days, fig: c, why: 'Ngày $d nằm ở cột ${_low(days[_wd(c, d)])}.'); },
    (r) { final c = _month(r); return Q.number('Tháng này có bao nhiêu ngày?', c.days, unit: 'ngày', fig: c, why: 'Ngày cuối cùng là ngày ${c.days}.'); },
    (r) { final c = _month(r), w = r.nextInt(7), d = (w - c.start + 7) % 7 + 1; return Q.number('${days[w]} đầu tiên của tháng là ngày bao nhiêu?', d, fig: c, why: 'Nhìn cột ${_low(days[w])}, số trên cùng là $d.'); },
    (r) { final c = _month(r), w = r.nextInt(7), n = [for (var d = 1; d <= c.days; d++) if (_wd(c, d) == w) d]; return Q.number('Tháng này có mấy ngày ${_low(days[w])}?', n.length, unit: 'ngày', fig: c, why: 'Đó là các ngày ${n.join(', ')}.'); },
  ]),
  _m(10, 'm-thapso', 'Tháp số', 'castle', const [
    Tip(PyramidFig([[8], [3, 5]]), 'Ô ở trên bằng tổng hai ô ngay bên dưới: 3 + 5 = 8'),
    Tip(PyramidFig([[17], [8, 9], [5, 3, 6]]), '5 + 3 = 8, 3 + 6 = 9, rồi 8 + 9 = 17'),
  ], [
    (r) { final a = rnd(r, 1, 9), b = rnd(r, 1, 9); return Q.number('Ô trên cùng là số nào?', a + b, fig: PyramidFig([[null], [a, b]]), why: '$a + $b = ${a + b}.'); },
    (r) { final a = _start(r), b = _plus(r, a), f = r.nextBool(); return Q.number('Ô có dấu hỏi là số nào?', f ? a : b, fig: PyramidFig([[a + b], [f ? null : a, f ? b : null]]), why: '${a + b} − ${f ? b : a} = ${f ? a : b}.'); },
    (r) { final a = rnd(r, 1, 4), b = rnd(r, 1, 3), c = rnd(r, 1, 4); return Q.number('Ô trên cùng là số nào?', a + b + b + c, fig: PyramidFig([[null], [-1, -1], [a, b, c]]), why: '$a + $b = ${a + b}, $b + $c = ${b + c}, rồi ${a + b} + ${b + c} = ${a + b + b + c}.'); },
  ]),
  _m(10, 'm-haibuocvan', 'Bài toán có hai bước', 'bus', const [
    Tip(ArtFig('bus'), 'Xe có 25 người, xuống 3 người còn 22 người, rồi lên 6 người là 28 người'), Tip(BigFig('10 + 10 + 10 + 4'), '3 đĩa, mỗi đĩa 10 cái bánh, thừa 4 cái: tất cả 34 cái'),
  ], [
    (r) { final k = rnd(r, 2, 9), m = rnd(r, 1, 9); return Q.number('Mẹ xếp bánh vào $k đĩa, mỗi đĩa 10 cái, còn thừa $m cái. Mẹ có bao nhiêu cái bánh?', k * 10 + m, unit: 'cái', fig: const ArtFig('cupcake'), why: '$k đĩa là ${k * 10} cái, thêm $m là ${k * 10 + m}.'); },
    (r) { final a = _start(r), x = rnd(r, 1, a % 10), y = rnd(r, 1, 9 - a % 10 + x); return Q.number('Xe buýt có $a người. Đến bến, $x người xuống và $y người lên. Trên xe còn bao nhiêu người?', a - x + y, unit: 'người', fig: const ArtFig('bus'), why: '$a − $x = ${a - x}, rồi ${a - x} + $y = ${a - x + y}.'); },
    (r) { final n = [...names]..shuffle(r), a = rnd(r, 3, 9) * 10 + rnd(r, 1, 9); final (art, t) = one(r, gifts); return Q.number('${n[0]} có $a $t, cho ${n[1]} và ${n[2]} mỗi bạn 1 chục ${unitOf(t)}. ${n[0]} còn lại bao nhiêu $t?', a - 20, unit: unitOf(t), fig: ArtFig(art), why: 'Hai bạn nhận 2 chục là 20: $a − 20 = ${a - 20}.'); },
    (r) { final a = rnd(r, 1, 3), b = rnd(r, 1, 3), n = one(r, names); return Q.number('$n ở nhà bà nội 1 tuần $a ngày, ở nhà bà ngoại 1 tuần $b ngày. Tất cả bao nhiêu ngày?', 14 + a + b, unit: 'ngày', why: '${7 + a} + ${7 + b} = ${14 + a + b}.'); },
  ]),
  _m(10, 'm-lonnhat', 'Phép tính nào lớn nhất?', 'crown', const [
    Tip(BigFig('34 + 31 > 67 − 21'), '34 + 31 = 65, 67 − 21 = 46. Tính hết rồi mới so sánh', say: '34 cộng 31 bằng 65, 67 trừ 21 bằng 46. Tính hết rồi mới so sánh'),
  ], [
    for (final n in [3, 4]) (r) {
      final m = <int, String>{};
      while (m.length < n) { final a = _start(r) + rnd(r, 0, 3) * 10, up = r.nextBool(), b = up ? _plus(r, a) : _minus(r, a); m[up ? a + b : a - b] = '$a ${up ? '+' : '−'} $b'; }
      final big = r.nextBool(), v = m.keys.reduce(big ? max : min);
      return Q.pick(r, 'Phép tính nào có kết quả ${big ? 'lớn' : 'bé'} nhất?', m[v]!, m.values, why: [for (final e in m.entries) '${e.value} = ${e.key}'].join(', '));
    },
    (r) { final a = _start(r), b = 10 - a % 10, t = rnd(r, 1, 3) * 10, w = {for (var i = 0; i < 3; i++) '${_start(r)} + ${one(r, const [1, 2, 3])}'}; final f = r.nextBool(); return Q.pick(r, 'Phép tính nào có kết quả là số tròn chục?', f ? '${a + 20} − ${a % 10}' : '${t + 10 - b} − ${10 - b}', w, why: 'Đơn vị bằng nhau, trừ đi thì đơn vị bằng 0.'); },
  ]),

  // Chặng 11 trở đi: lớp 2
  _m(11, 'm-tenphep', 'Số hạng, tổng, số trừ, hiệu', 'books', const [
    Tip(BigFig('7 + 2 = 9'), '7 và 2 là số hạng, 9 là tổng'), Tip(BigFig('9 − 3 = 6'), '9 là số bị trừ, 3 là số trừ, 6 là hiệu'),
  ], [
    (r) { final a = rnd(r, 2, 9), b = rnd(r, 1, 9), k = r.nextInt(3); return Q.pick(r, 'Trong phép tính $a + $b = ${a + b}, số ${[a, b, a + b][k]} ở ${k == 0 ? 'đầu tiên' : k == 1 ? 'giữa' : 'cuối'} gọi là gì?', k == 2 ? 'Tổng' : 'Số hạng', const ['Tổng', 'Số hạng', 'Hiệu', 'Số trừ'], why: 'Số hạng + số hạng = tổng.'); },
    (r) { final a = rnd(r, 6, 18), b = rnd(r, 1, 5), k = r.nextInt(3); return Q.pick(r, 'Trong phép tính $a − $b = ${a - b}, số ${[a, b, a - b][k]} ở ${k == 0 ? 'đầu tiên' : k == 1 ? 'giữa' : 'cuối'} gọi là gì?', const ['Số bị trừ', 'Số trừ', 'Hiệu'][k], const ['Số bị trừ', 'Số trừ', 'Hiệu', 'Tổng'], why: 'Số bị trừ − số trừ = hiệu.'); },
    (r) { final a = _start(r), b = _plus(r, a); return Q.number('Tổng của $a và $b là bao nhiêu?', a + b, why: 'Tổng thì làm phép cộng: $a + $b = ${a + b}.'); },
    (r) { final a = _start(r), b = _minus(r, a); return Q.number('Hiệu của $a và $b là bao nhiêu?', a - b, why: 'Hiệu thì làm phép trừ: $a − $b = ${a - b}.'); },
  ]),
  _m(12, 'm-dm', 'Đề-xi-mét và mét', 'pencil', const [
    Tip(BigFig('1 dm = 10 cm'), 'Đề-xi-mét viết tắt là dm. 1 đề-xi-mét bằng 10 xăng-ti-mét'), Tip(BigFig('1 m = 10 dm'), 'Mét viết tắt là m. 1 mét bằng 10 đề-xi-mét, bằng 100 xăng-ti-mét'),
  ], [
    (r) { final k = rnd(r, 1, 9), f = r.nextBool(); return f ? Q.number('$k dm = … cm', k * 10, unit: 'cm', say: '$k đề xi mét bằng bao nhiêu xăng ti mét?', why: '1 dm = 10 cm nên $k dm = ${k * 10} cm.') : Q.number('${k * 10} cm = … dm', k, unit: 'dm', say: '${k * 10} xăng ti mét bằng bao nhiêu đề xi mét?', why: '10 cm = 1 dm nên ${k * 10} cm = $k dm.'); },
    (r) { final k = rnd(r, 1, 9), f = r.nextBool(); return f ? Q.number('$k m = … dm', k * 10, unit: 'dm', say: '$k mét bằng bao nhiêu đề xi mét?', why: '1 m = 10 dm nên $k m = ${k * 10} dm.') : Q.number('$k m = … cm', k * 100, unit: 'cm', say: '$k mét bằng bao nhiêu xăng ti mét?', why: '1 m = 100 cm nên $k m = ${k * 100} cm.'); },
    (r) { final a = rnd(r, 11, 49), b = rnd(r, 11, 49); return Q.number('$a dm + $b dm = ?', a + b, unit: 'dm', why: '$a + $b = ${a + b}, nhớ viết dm.'); },
    facts(const [
      ('Cái bàn học cao khoảng bao nhiêu?', '7 dm', ['7 cm', '7 m', '70 m'], '7 dm là 70 cm, vừa tầm em ngồi học.'), ('Cây bút chì dài khoảng bao nhiêu?', '15 cm', ['15 dm', '15 m', '1 cm'], 'Bút chì ngắn hơn hai gang tay.'), ('Cửa ra vào cao khoảng bao nhiêu?', '2 m', ['2 cm', '2 dm', '20 m'], 'Cửa cao hơn người lớn một chút.'),
      ('Quãng đường giữa hai thành phố đo bằng gì?', 'ki-lô-mét', ['xăng-ti-mét', 'đề-xi-mét', 'lít'], 'Đường rất dài đo bằng ki-lô-mét.'), ('1 km bằng bao nhiêu?', '1000 m', ['100 m', '10 m', '1000 cm'], '1 km = 1000 m.'),
    ]),
  ]),
  _m(12, 'm-phut', 'Giờ và phút', 'alarm_clock', const [
    Tip(ClockFig(7, 15), 'Kim dài chỉ số 3: 7 giờ 15 phút'), Tip(ClockFig(8, 30), 'Kim dài chỉ số 6: 8 giờ 30 phút, hay 8 giờ rưỡi'), Tip(BigFig('1 giờ = 60 phút'), '1 giờ có 60 phút. 1 ngày có 24 giờ'),
    Tip(BigFig('3 giờ chiều = 15 giờ'), 'Buổi chiều, tối thì lấy số giờ cộng thêm 12', say: '3 giờ chiều còn gọi là 15 giờ. Buổi chiều, tối thì lấy số giờ cộng thêm 12'),
  ], [
    (r) { final h = rnd(r, 1, 12), m = one(r, const [15, 30]); return Q.pick(r, 'Đồng hồ chỉ mấy giờ?', '$h giờ $m phút', ['${h % 12 + 1} giờ $m phút', '$h giờ ${45 - m} phút', '${(h + 5) % 12 + 1} giờ $m phút'], fig: ClockFig(h, m), why: 'Kim dài chỉ số ${m ~/ 5} là $m phút. Kim ngắn vừa qua số $h.'); },
    (r) { final h = rnd(r, 1, 11); return Q.number('$h giờ ${h < 6 ? 'chiều' : h < 10 ? 'tối' : 'đêm'} còn gọi là mấy giờ?', h + 12, unit: 'giờ', why: '$h + 12 = ${h + 12}.'); },
    (r) { final h = rnd(r, 1, 11), m = one(r, const [15, 30]), n = one(r, names); return Q.pick(r, '$n bắt đầu học lúc $h giờ, học $m phút thì xong. $n học xong lúc nào?', '$h giờ $m phút', ['${h + 1} giờ', '$h giờ ${45 - m} phút', '${h + 1} giờ $m phút'], why: 'Từ $h giờ thêm $m phút là $h giờ $m phút.'); },
    numFacts(const [('1 giờ có bao nhiêu phút?', 60, 'Kim dài đi một vòng là 60 phút.'), ('Nửa giờ là bao nhiêu phút?', 30, 'Nửa vòng của kim dài là 30 phút.'), ('1 ngày có bao nhiêu giờ?', 24, '12 giờ ban ngày và 12 giờ ban đêm.'), ('Kim dài chỉ số 3 là bao nhiêu phút?', 15, 'Mỗi số cách nhau 5 phút: 5, 10, 15.')]),
  ]),
  _m(13, 'm-tram', 'Số có ba chữ số', 'gem_stone', const [
    Tip(BlocksFig(3, 6, hundreds: 2), '2 trăm, 3 chục và 6 đơn vị là 236'), Tip(BigFig('704'), '704 đọc là bảy trăm linh tư'), Tip(BigFig('236 = 200 + 30 + 6'), 'Tách số thành trăm, chục và đơn vị'),
  ], [
    (r) { final a = rnd(r, 1, 4), b = rnd(r, 0, 5), c = rnd(r, 1, 9); return Q.number('Có bao nhiêu ô vuông?', a * 100 + b * 10 + c, fig: BlocksFig(b, c, hundreds: a), why: '$a trăm, $b chục và $c đơn vị.'); },
    (r) { final a = rnd(r, 1, 9), b = rnd(r, 0, 9), c = rnd(r, 0, 9); return Q.number('Số gồm $a trăm, $b chục và $c đơn vị là số nào?', a * 100 + b * 10 + c, why: 'Viết lần lượt $a, $b, $c.'); },
    (r) { final n = rnd(r, 101, 989), h = n ~/ 100, t = n ~/ 10 % 10, o = n % 10; return Q.pick(r, 'Số $n đọc là gì?', readNumber3(n), {h * 100 + o * 10 + t, (h % 9 + 1) * 100 + n % 100, n + 10}.where((x) => x != n).map(readNumber3), say: 'Nhìn số này, chọn cách đọc đúng', fig: BigFig('$n'), why: '$n đọc là ${readNumber3(n)}.'); },
    (r) { final a = rnd(r, 1, 9) * 100, b = rnd(r, 1, 9) * 10, c = rnd(r, 1, 9); return Q.number('$a + $b + $c = ?', a + b + c, why: 'Ghép trăm, chục, đơn vị lại.'); },
  ]),
  _m(13, 'm-sosanh1000', 'So sánh số có ba chữ số', 'lion', const [
    Tip(BigFig('381 > 329'), 'So trăm trước, rồi đến chục, rồi đến đơn vị'), Tip(BigFig('199 → 200'), 'Liền sau 199 là 200'),
  ], [
    (r) { final a = rnd(r, 100, 999), h = a ~/ 100 * 100, b = r.nextInt(6) == 0 ? a : r.nextBool() ? h + rnd(r, 0, 99) : rnd(r, 100, 999); return Q.fixed('Điền dấu: $a … $b', sign(a, b), signs, say: 'Điền dấu lớn, bé hay bằng vào giữa $a và $b', why: a == b ? 'Hai số giống nhau.' : a ~/ 100 != b ~/ 100 ? 'So hàng trăm: $a ${sign(a, b)} $b.' : a ~/ 10 != b ~/ 10 ? 'Trăm bằng nhau, so hàng chục: $a ${sign(a, b)} $b.' : 'Trăm và chục bằng nhau, so đơn vị: $a ${sign(a, b)} $b.'); },
    extreme(100, 999), after(199, 998), before(101, 999),
    (r) { final n = rnd(r, 1, 8) * 100 + 90; return Q.number('Đếm thêm 10: ${n - 20}, ${n - 10}, $n, rồi đến số nào?', n + 10, why: '$n + 10 = ${n + 10}.'); },
    sortNums(100, 999),
  ]),
  _m(13, 'm-tugiac', 'Hình tứ giác, khối trụ, khối cầu', 'soccer_ball', const [
    Tip(ShapeFig(['quad', 'rect', 'sq']), 'Hình tứ giác có 4 cạnh. Hình vuông, hình chữ nhật cũng là tứ giác'), Tip(ShapeFig(['cyl']), 'Khối trụ: như hộp sữa bò, lon nước'), Tip(ShapeFig(['ball']), 'Khối cầu: như quả bóng, viên bi'),
  ], [
    (r) { const k = {'cyl': 'Khối trụ', 'ball': 'Khối cầu', 'cube': 'Khối lập phương', 'box': 'Khối hộp chữ nhật'}; final s = one(r, k.keys.toList()); return Q.pick(r, 'Đây là khối gì?', k[s]!, k.values, fig: ShapeFig([s]), why: 'Đây là ${k[s]!.toLowerCase()}.'); },
    (r) { final l = [for (var i = 0; i < rnd(r, 4, 7); i++) one(r, const ['quad', 'rect', 'sq', 'tri', 'circle'])], n = l.where((e) => e != 'tri' && e != 'circle').length; return Q.number('Có bao nhiêu hình tứ giác?', n, fig: ShapeFig(l), why: 'Hình nào có 4 cạnh là tứ giác: có $n hình.'); },
    (r) { final k = one(r, const ['cyl', 'ball']), l = [for (var i = 0; i < rnd(r, 4, 7); i++) one(r, const ['cyl', 'ball', 'cube'])], n = l.where((e) => e == k).length; return Q.number('Có bao nhiêu ${k == 'cyl' ? 'khối trụ' : 'khối cầu'}?', n, fig: ShapeFig(l), why: 'Đếm riêng ${k == 'cyl' ? 'khối trụ' : 'khối cầu'}: có $n khối.'); },
    facts([
      for (final t in ['Quả bóng đá', 'Viên bi', 'Quả địa cầu']) ('$t có dạng khối gì?', 'Khối cầu', ['Khối trụ', 'Khối lập phương', 'Khối hộp chữ nhật'], 'Tròn đều mọi phía nên là khối cầu.'),
      for (final t in ['Lon nước ngọt', 'Cái trống', 'Khúc gỗ tròn dài']) ('$t có dạng khối gì?', 'Khối trụ', ['Khối cầu', 'Khối lập phương', 'Khối hộp chữ nhật'], 'Hai đầu tròn bằng nhau, thân thẳng nên là khối trụ.'),
    ]),
  ]),
  _m(14, 'm-gapkhuc', 'Đoạn thẳng, đường gấp khúc', 'snail', [
    Tip(_points(3), 'Ba điểm A, B, C thẳng hàng. Có 3 đoạn thẳng: AB, BC và AC'),
    Tip(_zigzag(const [2, 3, 4]), 'Độ dài đường gấp khúc bằng tổng các đoạn: 2 + 3 + 4 = 9 cm'),
  ], [
    (r) { final n = rnd(r, 2, 3), l = [for (var i = 0; i < n; i++) rnd(r, 2, 9)], s = l.fold(0, (a, b) => a + b); return Q.number('Đường gấp khúc ${'ABCD'.substring(0, n + 1)} dài bao nhiêu xăng-ti-mét?', s, unit: 'cm', fig: _zigzag(l), why: '${l.join(' + ')} = $s.'); },
    (r) { final n = rnd(r, 3, 5), s = n * (n - 1) ~/ 2; return Q.number('Hình vẽ có tất cả bao nhiêu đoạn thẳng?', s, fig: _points(n), why: 'Cứ nối 2 điểm được một đoạn, đếm cả đoạn dài: có $s đoạn.'); },
    (r) { final n = rnd(r, 2, 9), k = one(r, const [2, 5]); return Q.number('Đường gấp khúc có $n đoạn, mỗi đoạn dài $k cm. Đường gấp khúc dài bao nhiêu xăng-ti-mét?', n * k, unit: 'cm', why: '$k × $n = ${n * k}.'); },
  ]),
  _m(14, 'm-bieudo', 'Biểu đồ tranh', 'strawberry', const [
    Tip(PictoFig([('red_apple', 'Táo', 5), ('banana', 'Chuối', 3), ('lemon', 'Chanh', 6)]), 'Mỗi hình là 1 quả. Hàng dài nhất là nhiều nhất: chanh'),
  ], [
    (r) { final c = _chart(r), i = r.nextInt(3); return Q.number('Có bao nhiêu quả ${c.rows[i].$2.toLowerCase()}?', c.rows[i].$3, unit: 'quả', fig: c, why: 'Đếm hàng ${c.rows[i].$2.toLowerCase()}: ${c.rows[i].$3} quả.'); },
    (r) { final c = _chart(r), big = r.nextBool(), m = c.rows.map((e) => e.$3).reduce(big ? max : min); return Q.pick(r, 'Loại quả nào ${big ? 'nhiều' : 'ít'} nhất?', c.rows.firstWhere((e) => e.$3 == m).$2, c.rows.map((e) => e.$2), fig: c, why: 'Hàng ${big ? 'dài' : 'ngắn'} nhất có $m quả.'); },
    (r) { final c = _chart(r), l = [...c.rows]..sort((a, b) => b.$3 - a.$3), d = l[0].$3 - l[1].$3; return Q.number('${l[0].$2} nhiều hơn ${l[1].$2.toLowerCase()} bao nhiêu quả?', d, unit: 'quả', fig: c, why: '${l[0].$3} − ${l[1].$3} = $d.'); },
    (r) { final c = _chart(r), s = c.rows.fold(0, (a, e) => a + e.$3); return Q.number('Có tất cả bao nhiêu quả?', s, unit: 'quả', fig: c, why: '${c.rows.map((e) => e.$3).join(' + ')} = $s.'); },
  ]),
  _m(14, 'm-cothe', 'Có thể, chắc chắn, không thể', 'basket', const [
    Tip(CountFig('red_apple', 3, art2: 'lemon', n2: 2), 'Giỏ có táo và chanh. Nhắm mắt lấy 1 quả: có thể được táo'), Tip(CountFig('red_apple', 4), 'Giỏ chỉ có táo: chắc chắn lấy được táo, không thể lấy được chanh'),
  ], [
    (r) {
      final l = [...const [('red_apple', 'táo'), ('lemon', 'chanh'), ('strawberry', 'dâu'), ('mango', 'xoài'), ('banana', 'chuối')]]..shuffle(r), k = r.nextInt(3), a = rnd(r, 2, 5), b = rnd(r, 1, 4);
      return Q.fixed('Nhắm mắt lấy 1 quả trong giỏ. Em … lấy được quả ${l[0].$2}.', _chance[k], _chance, fig: k == 0 ? CountFig(l[0].$1, a, art2: l[1].$1, n2: b) : CountFig(l[k == 1 ? 0 : 1].$1, a), say: 'Nhắm mắt lấy 1 quả trong giỏ. Em có thể, chắc chắn hay không thể lấy được quả ${l[0].$2}?',
          why: k == 0 ? 'Giỏ có cả ${l[0].$2} và ${l[1].$2} nên có thể.' : k == 1 ? 'Giỏ chỉ có ${l[0].$2} nên chắc chắn.' : 'Giỏ không có ${l[0].$2} nên không thể.');
    },
    (r) { final (s, k) = one(r, const [('Mặt trời mọc ở phía đông', 1), ('Ngày mai trời mưa', 0), ('Con cá đọc sách', 2), ('Sau thứ Hai là thứ Ba', 1), ('Em gieo xúc xắc được 6 chấm', 0), ('Em gieo xúc xắc được 7 chấm', 2), ('Một tuần có 7 ngày', 1), ('Con mèo biết bay', 2), ('Tuần này cô khen em', 0), ('Cái bàn tự đi học', 2)]); return Q.fixed('“$s.” Điều này … xảy ra.', _chance[k], _chance, say: '$s. Điều này có thể, chắc chắn hay không thể xảy ra?', why: '$s: ${_chance[k].toLowerCase()}.'); },
  ]),
  _m(15, 'm-cong1000', 'Cộng trong phạm vi 1000', 'rainbow', const [
    Tip(BigFig('329 + 256 = 585'), '9 + 6 = 15, viết 5 nhớ 1. 2 + 5 thêm 1 là 8. 3 + 2 = 5. Được 585'),
  ], [
    (r) { final a = rnd(r, 1, 7), b = rnd(r, 1, 9 - a); return Q.number('${a}00 + ${b}00 = ?', (a + b) * 100, fig: BigFig('${a}00 + ${b}00'), why: '$a trăm thêm $b trăm là ${a + b} trăm.'); },
    (r) { final (a, b) = _noCarry(r); return Q.number('$a + $b = ?', a + b, fig: BigFig('$a + $b'), why: 'Cộng đơn vị, rồi chục, rồi trăm: được ${a + b}.'); },
    (r) { final (a, b) = _carryAdd(r); return Q.number('$a + $b = ?', a + b, fig: BigFig('$a + $b'), why: a % 10 + b % 10 > 9 ? 'Đơn vị: ${a % 10} + ${b % 10} = ${a % 10 + b % 10}, nhớ 1 sang chục. Được ${a + b}.' : 'Chục: ${a ~/ 10 % 10} + ${b ~/ 10 % 10} = ${a ~/ 10 % 10 + b ~/ 10 % 10}, nhớ 1 sang trăm. Được ${a + b}.'); },
    (r) { final (a, b) = _noCarry(r); return Q.number('Trường có $a bạn nam và $b bạn nữ. Trường có tất cả bao nhiêu bạn?', a + b, unit: 'bạn', why: '$a + $b = ${a + b}.'); },
  ]),
  _m(15, 'm-tru1000', 'Trừ trong phạm vi 1000', 'balloon', const [
    Tip(BigFig('572 − 124 = 448'), '2 không trừ được 4, lấy 12 − 4 = 8, nhớ 1. 2 thêm 1 là 3, 7 − 3 = 4. 5 − 1 = 4. Được 448'),
  ], [
    (r) { final a = rnd(r, 2, 9), b = rnd(r, 1, a - 1); return Q.number('${a}00 − ${b}00 = ?', (a - b) * 100, fig: BigFig('${a}00 − ${b}00'), why: '$a trăm bớt $b trăm còn ${a - b} trăm.'); },
    (r) { final (a, b) = _noCarry(r, sub: true); return Q.number('$a − $b = ?', a - b, fig: BigFig('$a − $b'), why: 'Trừ đơn vị, rồi chục, rồi trăm: được ${a - b}.'); },
    (r) { final (b, c) = _carryAdd(r); final a = b + c; return Q.number('$a − $b = ?', c, fig: BigFig('$a − $b'), why: 'Trừ từ đơn vị, không đủ thì mượn 1 ở hàng bên trái. Thử lại: $c + $b = $a.'); },
    (r) { final (a, b) = _noCarry(r, sub: true); return Q.number('Trại có $a con gà, đã bán $b con. Trại còn lại bao nhiêu con gà?', a - b, unit: 'con', why: '$a − $b = ${a - b}.'); },
  ]),
  _m(15, 'm-tichthuong', 'Tích, thương và số còn thiếu', 'cherries', const [
    Tip(BigFig('2 × 5 = 10'), '2 và 5 là thừa số, 10 là tích'), Tip(BigFig('10 : 5 = 2'), '10 là số bị chia, 5 là số chia, 2 là thương'), Tip(BigFig('2 × ? = 12'), 'Tìm số thiếu: lấy 12 chia cho 2 được 6', say: '2 nhân mấy bằng 12? Lấy 12 chia cho 2 được 6'),
  ], [
    (r) { final k = one(r, const [2, 5]), n = rnd(r, 1, 10); return Q.number('Tích của $k và $n là bao nhiêu?', k * n, why: 'Tích thì làm phép nhân: $k × $n = ${k * n}.'); },
    (r) { final k = one(r, const [2, 5]), n = rnd(r, 1, 10); return Q.number('Thương của ${k * n} và $k là bao nhiêu?', n, why: 'Thương thì làm phép chia: ${k * n} : $k = $n.'); },
    (r) { final k = one(r, const [2, 5]), n = rnd(r, 1, 10); return Q.number('$k × ? = ${k * n}', n, say: '$k nhân mấy bằng ${k * n}?', why: '${k * n} : $k = $n.'); },
    (r) { final k = one(r, const [2, 5]), n = rnd(r, 1, 10); return Q.number('? : $k = $n', k * n, say: 'Mấy chia $k bằng $n?', why: '$n × $k = ${k * n}.'); },
  ]),
  _m(16, 'm-ghepso', 'Ghép thẻ số', 'magic_wand', const [
    Tip(BigFig('2  9  8'), 'Ghép 3 thẻ: số lớn nhất là 982, số bé nhất là 289', say: 'Có ba thẻ 2, 9, 8. Ghép lại, số lớn nhất là 982, số bé nhất là 289'), Tip(BigFig('5  0'), 'Số 0 không đứng đầu: chỉ ghép được 50'),
  ], [
    (r) { final l = distinct(r, 2, 1, 9), big = r.nextBool(), s = [...l]..sort(); final v = big ? s[1] * 10 + s[0] : s[0] * 10 + s[1]; return Q.number('Ghép 2 thẻ số thành số ${big ? 'lớn' : 'bé'} nhất.', v, fig: BigFig(l.join('   ')), why: 'Đặt thẻ ${big ? 'lớn' : 'bé'} hơn ở hàng chục: $v.'); },
    (r) { final l = distinct(r, 3, 1, 9), big = r.nextBool(), s = [...l]..sort(); final o = big ? s.reversed : s, v = int.parse(o.join()); return Q.number('Ghép cả 3 thẻ số thành số ${big ? 'lớn' : 'bé'} nhất.', v, fig: BigFig(l.join('   ')), why: 'Xếp các thẻ từ ${big ? 'lớn đến bé' : 'bé đến lớn'}: $v.'); },
    (r) { final l = distinct(r, 2, 1, 9)..sort(), v = l[0] * 100 + l[1]; return Q.number('Ghép cả 3 thẻ số thành số có ba chữ số bé nhất.', v, fig: BigFig([0, ...l].join('   ')), why: 'Số 0 không đứng đầu, nên xếp ${l[0]}, 0, ${l[1]}.'); },
    numFacts(const [('Số lớn nhất có ba chữ số là số nào?', 999, 'Sau 999 là 1000 có bốn chữ số.'), ('Số bé nhất có ba chữ số là số nào?', 100, 'Trước 100 là 99 chỉ có hai chữ số.'), ('Số lớn nhất có ba chữ số khác nhau là số nào?', 987, 'Xếp ba chữ số lớn nhất: 9, 8, 7.'), ('Số bé nhất có ba chữ số khác nhau là số nào?', 102, 'Trăm là 1, chục là 0, đơn vị là 2.'), ('Số tròn chục lớn nhất có ba chữ số là số nào?', 990, 'Sau 990 là 1000.')]),
  ]),
  _m(16, 'm-canbang', 'Cân thăng bằng', 'shopping_bags', const [
    Tip(BigFig('? = 2 kg + 1 kg'), 'Cân thăng bằng thì hai bên nặng bằng nhau. Con gà nặng 2 + 1 = 3 kg', say: 'Cân thăng bằng thì hai bên nặng bằng nhau. Một bên là con gà, một bên là quả cân 2 ki lô gam và 1 ki lô gam. Con gà nặng 3 ki lô gam'),
  ], [
    (r) { final a = rnd(r, 1, 9), b = rnd(r, 1, 9), t = one(r, const ['con gà', 'quả dưa hấu', 'con thỏ', 'túi gạo']); return Q.number('Cân thăng bằng. Một bên là $t, bên kia là quả cân $a kg và $b kg. Hỏi $t nặng bao nhiêu ki-lô-gam?', a + b, unit: 'kg', why: '$a + $b = ${a + b}.'); },
    (r) { final a = rnd(r, 1, 5), b = rnd(r, 2, 9), c = rnd(r, 4, 9), t = one(r, const ['con chó', 'con mèo', 'túi gạo']); return Q.number('Cân thăng bằng. Một bên là $t và quả cân $a kg, bên kia là quả cân $b kg và $c kg. Hỏi $t nặng bao nhiêu ki-lô-gam?', b + c - a, unit: 'kg', why: 'Bên kia nặng $b + $c = ${b + c}. Bớt $a còn ${b + c - a}.'); },
    (r) { final k = one(r, const [2, 5]), n = rnd(r, 2, 6), t = one(r, const ['con gà', 'con thỏ', 'túi gạo']); return Q.number('$k $t nặng bằng nhau, tất cả nặng ${k * n} kg. Hỏi mỗi $t nặng bao nhiêu ki-lô-gam?', n, unit: 'kg', why: '${k * n} : $k = $n.'); },
  ]),
  _m(16, 'm-timso2', 'Tìm số còn thiếu, có nhớ', 'locked', const [
    Tip(BigFig('36 + ? = 65'), 'Lấy tổng trừ đi số hạng đã biết: 65 − 36 = 29', say: '36 cộng mấy bằng 65? Lấy 65 trừ 36 bằng 29'), Tip(BigFig('? − 28 = 47'), 'Lấy hiệu cộng với số trừ: 47 + 28 = 75', say: 'Mấy trừ 28 bằng 47? Lấy 47 cộng 28 bằng 75'),
  ], [
    (r) { final a = rnd(r, 12, 49), b = rnd(r, 12, 49); return Q.number('$a + ? = ${a + b}', b, say: '$a cộng mấy bằng ${a + b}?', why: '${a + b} − $a = $b.'); },
    (r) { final b = rnd(r, 12, 49), c = rnd(r, 12, 49); return Q.number('? − $b = $c', b + c, say: 'Mấy trừ $b bằng $c?', why: '$c + $b = ${b + c}.'); },
    (r) { final b = rnd(r, 12, 49), c = rnd(r, 12, 49); return Q.number('${b + c} − ? = $c', b, say: '${b + c} trừ mấy bằng $c?', why: '${b + c} − $c = $b.'); },
    (r) { final n = rnd(r, 2, 9) * 2, x = [...names]..shuffle(r); return Q.number('${x[0]} có nhiều hơn ${x[1]} $n viên bi. ${x[0]} phải cho ${x[1]} mấy viên để hai bạn bằng nhau?', n ~/ 2, unit: 'viên', why: 'Chia đôi phần hơn: $n : 2 = ${n ~/ 2}.'); },
  ]),
];
