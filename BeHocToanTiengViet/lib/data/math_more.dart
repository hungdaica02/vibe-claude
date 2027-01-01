import 'dart:math';
import 'math.dart';
import 'model.dart';

/// Bài bổ sung theo các dạng trong tài liệu ôn hè lớp 1 lên 2 và lớp 2 lên 3; số liệu và lời văn tự soạn.

const _ones = ['không', 'một', 'hai', 'ba', 'bốn', 'năm', 'sáu', 'bảy', 'tám', 'chín'];
/// Đọc số có hai chữ số (10–99) bằng chữ.
String readNumber(int n) {
  final t = n ~/ 10, o = n % 10;
  if (t == 1) return o == 0 ? 'mười' : 'mười ${o == 5 ? 'lăm' : _ones[o]}';
  return '${_ones[t]} mươi${switch (o) { 0 => '', 1 => ' mốt', 4 => ' tư', 5 => ' lăm', _ => ' ${_ones[o]}' }}';
}

/// Hai số có hai chữ số (a, b) để a − b không phải mượn.
(int, int) _pairSub(Random r) {
  final at = rnd(r, 2, 9), ao = rnd(r, 0, 9), bt = rnd(r, 1, at - 1), bo = rnd(r, 0, ao);
  return (at * 10 + ao, bt * 10 + bo);
}
/// Hai số để a + b không nhớ và không quá 99.
(int, int) _pairAdd(Random r) {
  final at = rnd(r, 1, 7), ao = rnd(r, 0, 8), bt = rnd(r, 1, 9 - at), bo = rnd(r, 0, 9 - ao);
  return (at * 10 + ao, bt * 10 + bo);
}
Gen _times(int k) => (r) { final n = rnd(r, 1, 10); return Q.number('$k × $n = ?', k * n, fig: BigFig('$k × $n'), why: '$k được lấy $n lần thì được ${k * n}.'); };
Gen _divide(int k) => (r) { final n = rnd(r, 1, 10); return Q.number('${k * n} : $k = ?', n, fig: BigFig('${k * n} : $k'), why: 'Vì $k × $n = ${k * n} nên ${k * n} : $k = $n.'); };
Gen _timesStory(List<int> ks) => (r) {
  const l = [('đĩa', 'quả táo', 'red_apple'), ('hộp', 'cái bút chì', 'pencil'), ('túi', 'cái kẹo', 'candy'), ('bó', 'bông hoa', 'rose'), ('hộp', 'cái bánh', 'cupcake')];
  final (box, t, art) = one(r, l); final k = one(r, ks), n = rnd(r, 2, 8);
  return Q.number('Mỗi $box có $k $t. Hỏi $n $box như thế có bao nhiêu $t?', k * n, unit: unitOf(t), fig: ArtFig(art), why: '$k được lấy $n lần: $k × $n = ${k * n}.');
};
Lesson _m(int stage, String id, String title, String art, List<Tip> tips, List<Gen> gens) => Lesson(id, Subject.toan, stage, title, art, tips, gens);

final moreMath = <Lesson>[
  _m(7, 'm-docso', 'Đọc số, viết số', 'microphone', const [
    Tip(BigFig('36'), '36 đọc là ba mươi sáu'), Tip(BigFig('21 – 25'), '21 đọc là hai mươi mốt, 25 đọc là hai mươi lăm', say: 'Hai mươi mốt. Hai mươi lăm'),
    Tip(BigFig('84 = 80 + 4'), '84 gồm 8 chục và 4 đơn vị nên 84 = 80 + 4'),
  ], [
    (r) { final n = rnd(r, 11, 99); return Q.pick(r, 'Số $n đọc là gì?', readNumber(n), [readNumber(n % 10 == 0 ? n + 1 : max(10, n - n % 10)), readNumber(n % 10 * 10 + n ~/ 10 < 10 ? 99 : n % 10 * 10 + n ~/ 10), readNumber(n > 88 ? n - 10 : n + 10)], say: 'Nhìn số này, chọn cách đọc đúng', fig: BigFig('$n'), why: '$n đọc là ${readNumber(n)}.'); },
    (r) { final n = rnd(r, 11, 99); return Q.number('Viết số “${readNumber(n)}”', n, why: '${cap(readNumber(n))} viết là $n.'); },
    (r) { final t = rnd(r, 2, 9) * 10, o = rnd(r, 1, 9), f = r.nextBool(); return f ? Q.number('${t + o} = $t + ?', o, say: '${t + o} bằng $t cộng mấy?', why: '${t + o} gồm ${t ~/ 10} chục và $o đơn vị.') : Q.number('$t + $o = ?', t + o, why: '${t ~/ 10} chục và $o đơn vị là ${t + o}.'); },
  ]),
  _m(9, 'm-loaikia', 'Bài toán: biết tất cả, tìm một phần', 'basket', const [
    Tip(CountFig('red_apple', 7, art2: 'lemon', n2: 3), 'Có 10 quả táo và chanh, trong đó 7 quả táo. Số chanh là 10 − 7 = 3', say: 'Có 10 quả táo và chanh, trong đó có 7 quả táo. Lấy tất cả trừ đi số táo thì được số chanh: 3 quả'),
    Tip(BondFig(10, 7, null), 'Biết cả hai phần cộng lại, muốn tìm một phần thì làm phép trừ'),
  ], [
    (r) {
      const l = [('Trong vườn có', 'cây cam', 'cây bưởi'), ('Nhà Lan nuôi', 'con gà', 'con vịt'), ('Lớp em có', 'bạn nam', 'bạn nữ'), ('Nam có', 'viên bi xanh', 'viên bi đỏ'), ('Trên giá có', 'quyển sách', 'quyển vở'), ('Mẹ mua', 'quả hồng', 'quả lê')];
      final (head, x, y) = one(r, l); final (a, b) = _pairSub(r);
      return Q.number('$head $a $x và $y, trong đó có $b $x. Hỏi có bao nhiêu $y?', a - b, unit: unitOf(y), why: 'Lấy tất cả trừ đi số $x: $a − $b = ${a - b}.');
    },
    (r) { final n = one(r, names); final (a, b) = _pairSub(r); return Q.number('Quyển truyện có $a trang, $n đã đọc $b trang. Hỏi còn bao nhiêu trang chưa đọc?', a - b, unit: 'trang', fig: const ArtFig('blue_book'), why: '$a − $b = ${a - b}.'); },
    (r) { final n = one(r, names); final (a, b) = _pairAdd(r); final (art, t) = one(r, gifts); return Q.number('$n cho bạn $b $t thì còn lại $a ${unitOf(t)}. Hỏi lúc đầu $n có bao nhiêu $t?', a + b, unit: unitOf(t), fig: ArtFig(art), why: 'Gộp số đã cho và số còn lại: $a + $b = ${a + b}.'); },
  ]),
  _m(9, 'm-tuoi', 'Bài toán về tuổi, tuần và ngày', 'birthday_cake', const [
    Tip(ArtFig('birthday_cake'), 'Mỗi năm thêm 1 tuổi. Em 7 tuổi, 3 năm nữa em 10 tuổi'), Tip(BigFig('1 tuần = 7 ngày'), '1 tuần 2 ngày là 7 + 2 = 9 ngày'),
  ], [
    (r) { final n = one(r, names), a = rnd(r, 6, 15), d = rnd(r, 1, 4), up = r.nextBool(); return Q.number('Năm nay $n $a tuổi. ${up ? '$d năm nữa' : '$d năm trước'} $n bao nhiêu tuổi?', up ? a + d : a - d, unit: 'tuổi', why: up ? '$d năm nữa thì thêm $d tuổi: $a + $d = ${a + d}.' : '$d năm trước thì bớt $d tuổi: $a − $d = ${a - d}.'); },
    (r) { final d = rnd(r, 1, 6), n = one(r, names); return Q.number('$n về quê 1 tuần và $d ngày. Hỏi $n ở quê bao nhiêu ngày?', 7 + d, unit: 'ngày', why: '1 tuần là 7 ngày, 7 + $d = ${7 + d}.'); },
    (r) { final d = rnd(r, 1, 6); return Q.number('Bố đi công tác 1 tuần, đã đi được $d ngày. Mấy ngày nữa bố về?', 7 - d, unit: 'ngày', why: '1 tuần có 7 ngày: 7 − $d = ${7 - d}.'); },
    (r) { final a = rnd(r, 1, 8), d = rnd(r, 1, 4); return Q.number('Em bắt đầu học lúc $a giờ và học xong lúc ${a + d} giờ. Em học trong mấy giờ?', d, unit: 'giờ', why: '${a + d} − $a = $d.'); },
  ]),
  // Chặng 10: nâng cao lớp 1
  _m(10, 'm-dacbiet', 'Những số đặc biệt', 'glowing_star', const [
    Tip(BigFig('9'), 'Số lớn nhất có một chữ số là 9'), Tip(BigFig('10'), 'Số bé nhất có hai chữ số là 10'), Tip(BigFig('99'), 'Số lớn nhất có hai chữ số là 99. Số tròn chục lớn nhất có hai chữ số là 90'),
  ], [
    numFacts(const [
      ('Số lớn nhất có một chữ số là số nào?', 9, 'Sau 9 là 10 đã có hai chữ số.'), ('Số bé nhất có hai chữ số là số nào?', 10, 'Trước 10 là 9 chỉ có một chữ số.'), ('Số lớn nhất có hai chữ số là số nào?', 99, 'Sau 99 là 100 đã có ba chữ số.'),
      ('Số tròn chục bé nhất có hai chữ số là số nào?', 10, 'Các số tròn chục: 10, 20, 30…'), ('Số tròn chục lớn nhất có hai chữ số là số nào?', 90, 'Sau 90 là 100 có ba chữ số.'), ('Số liền sau của 99 là số nào?', 100, '99 thêm 1 là 100.'),
      ('Số bé nhất có hai chữ số giống nhau là số nào?', 11, '11, 22, 33… bé nhất là 11.'), ('Có bao nhiêu số có một chữ số?', 10, 'Từ 0 đến 9 là 10 số.'),
    ]),
    (r) { final t = rnd(r, 1, 9), big = r.nextBool(); return Q.number('Số ${big ? 'lớn' : 'bé'} nhất có hai chữ số và có $t chục là số nào?', t * 10 + (big ? 9 : 0), why: '$t chục, đơn vị ${big ? 'lớn nhất là 9' : 'bé nhất là 0'}.'); },
    (r) { final l = distinct(r, 2, 1, 9)..sort(), big = r.nextBool(), v = big ? l[1] * 10 + l[0] : l[0] * 10 + l[1]; return Q.number('Dùng cả hai chữ số ${l[0]} và ${l[1]}, viết số ${big ? 'lớn' : 'bé'} nhất có hai chữ số.', v, why: 'Đặt chữ số ${big ? 'lớn' : 'bé'} hơn ở hàng chục: $v.'); },
    (r) { final n = rnd(r, 11, 89), up = r.nextBool(), v = up ? (n ~/ 10 + 1) * 10 : (n % 10 == 0 ? n - 10 : n ~/ 10 * 10); return Q.number('Số tròn chục liền ${up ? 'sau' : 'trước'} $n là số nào?', v, why: 'Đếm theo chục: số cần tìm là $v.'); },
  ]),
  _m(10, 'm-dienphep', 'Điền dấu cộng hay dấu trừ', 'magic_wand', const [
    Tip(BigFig('12 … 5 = 17'), '17 lớn hơn 12 nên phải cộng thêm: điền dấu cộng', say: '17 lớn hơn 12 nên phải cộng thêm, điền dấu cộng'), Tip(BigFig('18 … 3 = 15'), '15 bé hơn 18 nên phải bớt đi: điền dấu trừ', say: '15 bé hơn 18 nên phải bớt đi, điền dấu trừ'),
  ], [
    for (final big in [false, true]) (r) {
      final up = r.nextBool(); final (a, b) = big ? (up ? _pairAdd(r) : _pairSub(r)) : up ? (rnd(r, 10, 14), rnd(r, 1, 5)) : (rnd(r, 16, 19), rnd(r, 1, 6)); final c = up ? a + b : a - b;
      return b == 0 ? add2(3)(r) : Q.fixed('Điền dấu + hay −: $a … $b = $c', up ? '+' : '−', const ['+', '−'], say: '$a cộng hay trừ $b để được $c?', why: '$c ${up ? 'lớn' : 'bé'} hơn $a nên ${up ? 'cộng' : 'trừ'}.');
    },
    (r) { final up = r.nextBool(); final (a, b) = up ? _pairAdd(r) : _pairSub(r); final c = up ? a + b : a - b, ok = r.nextBool(), show = ok ? c : c + one(r, [1, -1, 10]); return Q.fixed('$a ${up ? '+' : '−'} $b = $show. Đúng hay sai?', show == c ? 'Đúng' : 'Sai', const ['Đúng', 'Sai'], why: '$a ${up ? '+' : '−'} $b = $c.'); },
  ]),
  _m(10, 'm-timso', 'Tìm số bí mật', 'locked', const [
    Tip(BigFig('? + 5 = 12'), 'Số nào cộng 5 được 12? Lấy 12 bớt 5 là 7', say: 'Số nào cộng 5 được 12? Lấy 12 bớt 5 là 7'), Tip(BigFig('? − 4 = 6'), 'Số nào bớt 4 còn 6? Lấy 6 thêm 4 là 10', say: 'Số nào bớt 4 còn 6? Lấy 6 thêm 4 là 10'),
  ], [
    (r) { final x = rnd(r, 1, 10), a = rnd(r, 1, 9); return Q.number('Tìm một số, biết số đó cộng với $a thì được ${x + a}.', x, why: 'Lấy ${x + a} − $a = $x.'); },
    (r) { final y = rnd(r, 1, 9), a = rnd(r, 1, 10 - y); return Q.number('Tìm một số, biết số đó bớt đi $a thì còn $y.', y + a, why: 'Lấy $y + $a = ${y + a}.'); },
    (r) { final x = rnd(r, 3, 10), a = rnd(r, 1, 5), b = rnd(r, 1, x); return Q.number('Tìm một số, biết số đó cộng $a rồi bớt $b thì được ${x + a - b}.', x, why: 'Tính ngược: ${x + a - b} + $b = ${x + a}, rồi ${x + a} − $a = $x.'); },
    (r) { final (a, b) = _pairAdd(r); return Q.number('$a + ? = ${a + b}', b, say: '$a cộng mấy bằng ${a + b}?', why: '${a + b} − $a = $b.'); },
    (r) { final (a, b) = _pairSub(r); return Q.number('$a − ? = ${a - b}', b, say: '$a trừ mấy bằng ${a - b}?', why: '$a − ${a - b} = $b.'); },
  ]),
  _m(10, 'm-sosanhtong', 'So sánh hai phép tính', 'clinking_glasses', const [Tip(BigFig('20 + 5 > 22'), 'Tính xong mới so sánh: 20 + 5 = 25, mà 25 > 22')], [
    for (final both in [false, true]) (r) {
      final (a, b) = _pairAdd(r); final s = a + b, d = r.nextInt(3) == 0 ? 0 : rnd(r, -6, 6), c = s + d > 99 ? s - d : s + d, k = rnd(r, 1, 9);
      if (!both) return Q.fixed('Điền dấu: $a + $b … $c', sign(s, c), signs, say: 'Tính $a cộng $b, rồi so sánh với $c', why: '$a + $b = $s, mà $s ${sign(s, c)} $c.');
      return Q.fixed('Điền dấu: $a + $b … ${c - k} + $k', sign(s, c), signs, say: 'Tính hai bên rồi so sánh', why: '$a + $b = $s và ${c - k} + $k = $c.');
    },
    (r) { final a = rnd(r, 10, 70), d = rnd(r, 2, 9); return Q.number('Có bao nhiêu số lớn hơn $a và bé hơn ${a + d + 1}?', d, why: 'Đó là các số từ ${a + 1} đến ${a + d}: có $d số.'); },
  ]),
  // Chặng 11–13: làm quen lớp 2
  _m(11, 'm-nho20', 'Cộng qua 10', 'rainbow', const [
    Tip(CountFig('star', 9, art2: 'star', n2: 5), '9 + 5: mượn 1 cho đủ 10, còn 4. 10 + 4 = 14', say: '9 cộng 5. Lấy 1 cho đủ 10, còn 4. 10 cộng 4 bằng 14'), Tip(BigFig('8 + 6 = 14'), '8 thêm 2 là 10, còn 4 nữa là 14'),
  ], [
    (r) { final a = rnd(r, 8, 9), b = rnd(r, 11 - a, 9); return Q.number('$a + $b = ?', a + b, fig: CountFig('star', a, art2: 'star', n2: b), why: '$a thêm ${10 - a} là 10, còn ${b - 10 + a} nữa là ${a + b}.'); },
    (r) { final a = rnd(r, 2, 9), b = rnd(r, 11 - a, 9); return Q.number('$a + $b = ?', a + b, fig: BigFig('$a + $b'), why: '$a thêm ${10 - a} là 10, còn ${b - 10 + a} nữa là ${a + b}.'); },
  ]),
  _m(11, 'm-tru20', 'Trừ qua 10', 'balloon', const [
    Tip(CountFig('balloon', 13, cross: 5), '13 − 5: bớt 3 còn 10, bớt thêm 2 còn 8', say: '13 trừ 5. Bớt 3 còn 10, bớt thêm 2 còn 8'),
  ], [
    for (final pic in [true, false]) (r) { final o = rnd(r, 1, 8), b = rnd(r, o + 1, 9), a = 10 + o; return Q.number('$a − $b = ?', a - b, fig: pic ? CountFig('balloon', a, cross: b) : BigFig('$a − $b'), why: '$a bớt $o còn 10, bớt thêm ${b - o} còn ${a - b}.'); },
  ]),
  _m(11, 'm-honkem', 'Bài toán nhiều hơn, ít hơn', 'two_hearts', const [
    Tip(ArtFig('candy'), 'Lan có 12 cái kẹo, Hà nhiều hơn Lan 5 cái. Hà có 12 + 5 = 17 cái'), Tip(ArtFig('red_apple'), 'Ít hơn thì làm phép trừ: 12 quả, ít hơn 2 quả là 12 − 2 = 10 quả'),
  ], [
    (r) {
      final n = [...names]..shuffle(r), more = r.nextBool(); final (art, t) = one(r, gifts); final u = unitOf(t); final (a, b) = more ? _pairAdd(r) : _pairSub(r);
      return Q.number('${n[0]} có $a $t, ${n[1]} có ${more ? 'nhiều' : 'ít'} hơn ${n[0]} $b $u. Hỏi ${n[1]} có bao nhiêu $t?', more ? a + b : a - b, unit: u, fig: ArtFig(art), why: more ? 'Nhiều hơn thì cộng: $a + $b = ${a + b}.' : 'Ít hơn thì trừ: $a − $b = ${a - b}.');
    },
    (r) { final n = [...names]..shuffle(r); final (a, b) = _pairSub(r); final (_, t) = one(r, gifts); return Q.number('${n[0]} có $a $t, ${n[1]} có $b ${unitOf(t)}. Hỏi ${n[0]} có nhiều hơn ${n[1]} bao nhiêu $t?', a - b, unit: unitOf(t), why: 'Lấy số lớn trừ số bé: $a − $b = ${a - b}.'); },
  ]),
  _m(12, 'm-nho100', 'Cộng có nhớ trong phạm vi 100', 'honeybee', const [
    Tip(BigFig('38 + 25 = 63'), '8 + 5 = 13, viết 3 nhớ 1. 3 + 2 = 5, thêm 1 là 6. Được 63'),
  ], [
    for (final two in [false, true]) (r) { final ao = rnd(r, 2, 9), bo = rnd(r, 11 - ao > 9 ? 9 : 11 - ao, 9), at = rnd(r, 1, 6), bt = two ? rnd(r, 1, 8 - at) : 0, a = at * 10 + ao, b = bt * 10 + bo; return Q.number('$a + $b = ?', a + b, fig: BigFig('$a + $b'), why: '$ao + $bo = ${ao + bo}, viết ${(ao + bo) % 10} nhớ 1. Chục: ${two ? '$at + $bt' : '$at'} thêm 1 là ${at + bt + 1}. Được ${a + b}.'); },
  ]),
  _m(12, 'm-tru100nho', 'Trừ có nhớ trong phạm vi 100', 'snail', const [
    Tip(BigFig('52 − 27 = 25'), '2 không trừ được 7, lấy 12 − 7 = 5, nhớ 1. 2 thêm 1 là 3, 5 − 3 = 2. Được 25'),
  ], [
    for (final two in [false, true]) (r) { final ao = rnd(r, 0, 8), bo = rnd(r, ao + 1, 9), at = rnd(r, 2, 9), bt = two ? rnd(r, 1, at - 1) : 0, a = at * 10 + ao, b = bt * 10 + bo; return Q.number('$a − $b = ?', a - b, fig: BigFig('$a − $b'), why: '${10 + ao} − $bo = ${10 + ao - bo}, nhớ 1. Chục: $at − ${bt + 1} = ${at - bt - 1}. Được ${a - b}.'); },
  ]),
  _m(12, 'm-kglit', 'Ki-lô-gam và lít', 'glass_of_milk', const [
    Tip(ArtFig('shopping_bags'), 'Cân nặng đo bằng ki-lô-gam, viết tắt là kg', say: 'Cân nặng đo bằng ki lô gam'), Tip(ArtFig('glass_of_milk'), 'Nước, sữa, dầu đo bằng lít'),
  ], [
    facts(const [('Muốn biết con gà nặng bao nhiêu, ta dùng đơn vị nào?', 'ki-lô-gam', ['lít', 'giờ', 'xăng-ti-mét'], 'Cân nặng đo bằng ki-lô-gam.'), ('Muốn biết can chứa bao nhiêu nước, ta dùng đơn vị nào?', 'lít', ['ki-lô-gam', 'giờ', 'xăng-ti-mét'], 'Chất lỏng đo bằng lít.'), ('Muốn biết cái bút dài bao nhiêu, ta dùng đơn vị nào?', 'xăng-ti-mét', ['lít', 'ki-lô-gam', 'giờ'], 'Độ dài đo bằng xăng-ti-mét.')]),
    (r) { final (a, b) = _pairAdd(r); return Q.number('Bao gạo nặng $a kg, bao ngô nặng $b kg. Hỏi cả hai bao nặng bao nhiêu ki-lô-gam?', a + b, unit: 'kg', why: '$a + $b = ${a + b}.'); },
    (r) { final (a, b) = _pairSub(r); return Q.number('Thùng có $a lít nước, đã dùng $b lít. Hỏi còn lại bao nhiêu lít nước?', a - b, unit: 'lít', why: '$a − $b = ${a - b}.'); },
  ]),
  _m(13, 'm-nhan2', 'Bảng nhân 2', 'cherries', const [
    Tip(CountFig('cherries', 3), 'Mỗi chùm có 2 quả. 3 chùm là 2 + 2 + 2 = 6 quả'), Tip(BigFig('2 × 3 = 6'), '2 được lấy 3 lần, viết là 2 × 3', say: '2 được lấy 3 lần, đọc là 2 nhân 3, bằng 6'),
  ], [(r) { final n = rnd(r, 2, 5); return Q.number('${List.filled(n, '2').join(' + ')} = ?', 2 * n, why: '2 được lấy $n lần: 2 × $n = ${2 * n}.'); }, _times(2), _timesStory([2])]),
  _m(13, 'm-nhan5', 'Bảng nhân 5', 'hand_with_fingers_splayed', const [
    Tip(CountFig('hand_with_fingers_splayed', 3), 'Mỗi bàn tay có 5 ngón. 3 bàn tay có 5 + 5 + 5 = 15 ngón'), Tip(BigFig('5 10 15 20 25'), 'Đếm thêm 5 là thuộc bảng nhân 5'),
  ], [(r) { final n = rnd(r, 1, 9); return Q.number('Đếm thêm 5: ${5 * n}, rồi đến số nào?', 5 * n + 5, why: '${5 * n} + 5 = ${5 * n + 5}.'); }, _times(5), _timesStory([5])]),
  _m(14, 'm-nhan34', 'Bảng nhân 3 và bảng nhân 4', 'leaf_fluttering_in_wind', const [
    Tip(BigFig('3 6 9 12 15'), 'Bảng nhân 3: đếm thêm 3'), Tip(BigFig('4 8 12 16 20'), 'Bảng nhân 4: đếm thêm 4'),
  ], [_times(3), _times(4), _timesStory([3, 4])]),
  _m(14, 'm-chia', 'Phép chia cho 2 và cho 5', 'birthday_cake', const [
    Tip(CountFig('cupcake', 6), '6 cái bánh chia đều cho 2 bạn, mỗi bạn 3 cái'), Tip(BigFig('6 : 2 = 3'), 'Vì 2 × 3 = 6 nên 6 : 2 = 3', say: 'Vì 2 nhân 3 bằng 6 nên 6 chia 2 bằng 3'),
  ], [_divide(2), _divide(5), (r) { final k = one(r, [2, 5]), n = rnd(r, 2, 9); final (art, t) = one(r, gifts); return Q.number('Chia đều ${k * n} $t cho $k bạn. Hỏi mỗi bạn được mấy $t?', n, unit: unitOf(t), fig: ArtFig(art), why: '${k * n} : $k = $n.'); }]),
];
