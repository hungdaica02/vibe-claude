import 'dart:math';
import 'model.dart';

/// Đồ vật đếm được: hình, tên gọi kèm loại từ.
const things = [
  ('red_apple', 'quả táo'), ('strawberry', 'quả dâu'), ('balloon', 'quả bóng bay'), ('cupcake', 'cái bánh'),
  ('candy', 'cái kẹo'), ('rose', 'bông hoa'), ('butterfly', 'con bướm'), ('pencil', 'cái bút chì'), ('star', 'ngôi sao'),
  ('fish', 'con cá'), ('duck', 'con vịt'), ('cat', 'con mèo'), ('honeybee', 'con ong'), ('ribbon', 'cái nơ'),
];
/// Đồ vật cho, tặng, mua được trong bài toán có lời văn.
const gifts = [
  ('red_apple', 'quả táo'), ('strawberry', 'quả dâu'), ('balloon', 'quả bóng bay'), ('cupcake', 'cái bánh'),
  ('candy', 'cái kẹo'), ('rose', 'bông hoa'), ('pencil', 'cái bút chì'), ('ribbon', 'cái nơ'), ('blue_book', 'quyển vở'),
];
const names = ['Mai', 'Lan', 'Nam', 'Hà', 'Minh', 'Na', 'Bảo', 'Chi'];
const signs = ['>', '<', '='];
const shapeNames = {'sq': 'Hình vuông', 'rect': 'Hình chữ nhật', 'tri': 'Hình tam giác', 'circle': 'Hình tròn'};
const solidNames = {'cube': 'Khối lập phương', 'box': 'Khối hộp chữ nhật'};
const days = ['Thứ Hai', 'Thứ Ba', 'Thứ Tư', 'Thứ Năm', 'Thứ Sáu', 'Thứ Bảy', 'Chủ nhật'];

String sign(int a, int b) => a > b ? '>' : a < b ? '<' : '=';
String unitOf(String thing) => thing.split(' ').first;
/// Các số gần [n] để làm đáp án sai.
List<String> near(int n, {int lo = 0, int hi = 100}) =>
    [for (final d in [-10, -2, -1, 1, 2, 10]) if (n + d >= lo && n + d <= hi) '${n + d}'];
List<int> distinct(Random r, int count, int lo, int hi) {
  final s = <int>{};
  while (s.length < count) { s.add(rnd(r, lo, hi)); }
  return s.toList();
}

// ---- Các kiểu câu hỏi dùng chung ----
Gen count(int lo, int hi) => (r) {
  final (a, t) = one(r, things); final n = rnd(r, lo, hi);
  return Q.number('Có bao nhiêu $t?', n, fig: CountFig(a, n), why: 'Chỉ tay vào từng hình rồi đếm: có $n $t.');
};
Gen after(int lo, int hi) => (r) { final n = rnd(r, lo, hi); return Q.number('Số liền sau của $n là số mấy?', n + 1, why: 'Đếm thêm 1: $n, ${n + 1}.'); };
Gen before(int lo, int hi) => (r) { final n = rnd(r, max(1, lo), hi); return Q.number('Số liền trước của $n là số mấy?', n - 1, why: 'Đếm lùi 1: $n, ${n - 1}.'); };
Gen between(int lo, int hi) => (r) {
  final n = rnd(r, lo + 1, hi - 1);
  return Q.number('Số nào ở giữa ${n - 1} và ${n + 1}?', n, why: 'Đếm: ${n - 1}, $n, ${n + 1}.');
};
Gen compare(int lo, int hi) => (r) {
  final a = rnd(r, lo, hi), b = r.nextInt(6) == 0 ? a : rnd(r, lo, hi);
  return Q.fixed('Điền dấu: $a … $b', sign(a, b), signs, say: 'Điền dấu lớn, bé hay bằng vào giữa $a và $b',
      why: a == b ? 'Hai số giống nhau nên bằng nhau.' : a > 9 && b > 9 && a ~/ 10 == b ~/ 10 ? 'Hàng chục bằng nhau, so hàng đơn vị: $a ${sign(a, b)} $b.' : '$a ${a > b ? 'lớn' : 'bé'} hơn $b nên $a ${sign(a, b)} $b.');
};
Gen extreme(int lo, int hi) => (r) {
  final l = distinct(r, 4, lo, hi), big = r.nextBool(), v = l.reduce(big ? max : min);
  return Q.pick(r, 'Số nào ${big ? 'lớn' : 'bé'} nhất?', '$v', l.map((e) => '$e'), why: 'So sánh từng số, $v là số ${big ? 'lớn' : 'bé'} nhất.');
};
Gen sortNums(int lo, int hi, [int n = 4]) => (r) {
  final up = r.nextBool(), l = distinct(r, n, lo, hi)..sort(); final o = up ? l : l.reversed.toList();
  return Q.order(r, up ? 'Xếp các số từ bé đến lớn' : 'Xếp các số từ lớn đến bé', [for (final x in o) '$x'], join: ', ',
      why: 'Chọn số ${up ? 'bé' : 'lớn'} nhất trước: ${o.join(', ')}.');
};
Gen add(int maxSum, {int lo = 1, bool picture = false}) => (r) {
  final s = rnd(r, max(2, lo), maxSum), a = rnd(r, 1, s - 1), b = s - a; final t = one(r, things);
  return Q.number('$a + $b = ?', s, fig: picture ? CountFig(t.$1, a, art2: t.$1, n2: b) : BigFig('$a + $b'), why: 'Đếm thêm $b từ $a thì được $s.');
};
Gen sub(int maxA, {bool picture = false}) => (r) {
  final a = rnd(r, 2, maxA), b = rnd(r, 1, a); final t = one(r, things);
  return Q.number('$a − $b = ?', a - b, fig: picture ? CountFig(t.$1, a, cross: b) : BigFig('$a − $b'), why: 'Có $a, bớt đi $b thì còn ${a - b}.');
};
Gen compareSum(int m) => (r) {
  final s = rnd(r, 2, m), a = rnd(r, 0, s), c = r.nextInt(3) == 0 ? s : rnd(r, 0, m);
  return Q.fixed('Điền dấu: $a + ${s - a} … $c', sign(s, c), signs, say: 'Tính $a cộng ${s - a}, rồi so sánh với $c', why: '$a + ${s - a} = $s, mà $s ${sign(s, c)} $c.');
};
/// Cộng không nhớ hai số (chục, đơn vị) cho trước khoảng chục và đơn vị của số thứ hai.
Gen add2(int bTensMax, {bool onesToo = true}) => (r) {
  final bt = bTensMax == 0 ? 0 : rnd(r, 1, bTensMax), at = rnd(r, 1, 9 - bt);
  final ao = onesToo ? rnd(r, 1, 8) : 0, bo = onesToo ? rnd(r, 1, 9 - ao) : 0;
  final a = at * 10 + ao, b = bt * 10 + bo;
  return Q.number('$a + $b = ?', a + b, fig: BigFig('$a + $b'),
      why: '${onesToo ? 'Đơn vị: $ao + $bo = ${ao + bo}. ' : ''}${bt > 0 ? 'Chục: $at + $bt = ${at + bt}' : 'Giữ nguyên $at chục'}. Kết quả ${a + b}.');
};
Gen sub2(int bTensMax, {bool onesToo = true}) => (r) {
  final bt = bTensMax == 0 ? 0 : rnd(r, 1, bTensMax), at = rnd(r, max(1, bt), 9);
  final ao = onesToo ? rnd(r, 1, 9) : 0, bo = onesToo ? rnd(r, 1, ao) : 0;
  final a = at * 10 + ao, b = bt * 10 + bo;
  return Q.number('$a − $b = ?', a - b, fig: BigFig('$a − $b'),
      why: '${onesToo ? 'Đơn vị: $ao − $bo = ${ao - bo}. ' : ''}${bt > 0 ? 'Chục: $at − $bt = ${at - bt}' : 'Giữ nguyên $at chục'}. Kết quả ${a - b}.');
};
/// Bài toán có lời văn. [big]: số có hai chữ số, không nhớ.
Gen story(bool plus, {bool big = false}) => (r) {
  final (art, t) = one(r, gifts); final n = one(r, names), u = unitOf(t);
  int a, b;
  if (big) {
    final at = rnd(r, 2, 6), ao = rnd(r, 1, 5), bt = rnd(r, 1, plus ? 9 - at : at - 1), bo = rnd(r, 0, plus ? 9 - ao : ao);
    a = at * 10 + ao; b = bt * 10 + bo;
  } else if (plus) { final s = rnd(r, 3, 10); a = rnd(r, 1, s - 1); b = s - a; } else { a = rnd(r, 3, 10); b = rnd(r, 1, a - 1); }
  final text = plus
      ? one(r, ['$n có $a $t, mẹ cho thêm $b $u. Hỏi $n có tất cả bao nhiêu $t?', 'Buổi sáng cửa hàng bán $a $t, buổi chiều bán $b $u. Hỏi cả hai buổi bán bao nhiêu $t?', '$n có $a $t, bạn có $b $u. Hỏi cả hai bạn có bao nhiêu $t?'])
      : one(r, ['$n có $a $t, $n cho bạn $b $u. Hỏi $n còn lại bao nhiêu $t?', 'Cửa hàng có $a $t, đã bán $b $u. Hỏi cửa hàng còn lại bao nhiêu $t?']);
  return Q.number(text, plus ? a + b : a - b, unit: u, fig: ArtFig(art), why: plus ? '“Tất cả”, “cả hai” thì làm phép cộng: $a + $b = ${a + b}.' : '“Cho đi”, “bán”, “còn lại” thì làm phép trừ: $a − $b = ${a - b}.');
};
Q nameShape(Random r) { final k = one(r, shapeNames.keys.toList()); return Q.pick(r, 'Đây là hình gì?', shapeNames[k]!, shapeNames.values, fig: ShapeFig([k]), why: 'Đây là ${shapeNames[k]!.toLowerCase()}.'); }
Q countShape(Random r) {
  final l = [for (var i = 0; i < rnd(r, 4, 7); i++) one(r, shapeNames.keys.toList())], k = one(r, l), n = l.where((e) => e == k).length;
  return Q.number('Có bao nhiêu ${shapeNames[k]!.toLowerCase()}?', n, fig: ShapeFig(l), why: 'Đếm riêng ${shapeNames[k]!.toLowerCase()}: có $n hình.');
}
Gen facts(List<(String, String, List<String>, String)> l) => (r) { final (q, a, w, y) = one(r, l); return Q.pick(r, q, a, w, why: y); };
Gen numFacts(List<(String, int, String)> l) => (r) { final (q, a, y) = one(r, l); return Q.number(q, a, why: y); };

Lesson _m(int stage, String id, String title, String art, List<Tip> tips, List<Gen> gens) => Lesson(id, Subject.toan, stage, title, art, tips, gens);

final mathLessons = <Lesson>[
  // Chặng 1
  _m(1, 'm-dem5', 'Đếm đến 5', 'red_apple', [
    for (var i = 1; i <= 5; i++) Tip(CountFig('red_apple', i), 'Số $i', say: 'Số $i. Có $i quả táo'),
    const Tip(BigFig('0'), 'Không có quả nào thì là số 0'),
  ], [count(1, 5), (r) { final n = rnd(r, 0, 4); return Q.number('Đếm: $n, rồi đến số mấy?', n + 1, why: 'Sau $n là ${n + 1}.'); }, before(1, 5), between(0, 5)]),
  _m(1, 'm-dem10', 'Đếm đến 10', 'balloon', [
    for (var i = 6; i <= 10; i++) Tip(CountFig('balloon', i), 'Số $i', say: 'Số $i. Có $i quả bóng bay'),
    const Tip(BigFig('1 2 3 4 5 6 7 8 9 10'), 'Bé đếm từ 1 đến 10 thật to nhé'),
  ], [count(6, 10), after(5, 9), before(6, 10), between(4, 10)]),
  _m(1, 'm-nhieuhon', 'Nhiều hơn, ít hơn, bằng nhau', 'cupcake', const [
    Tip(CountFig('cat', 4, art2: 'fish', n2: 2), 'Mèo nhiều hơn cá. Cá ít hơn mèo'),
    Tip(CountFig('rose', 3, art2: 'butterfly', n2: 3), 'Mỗi bông hoa có một con bướm. Hoa và bướm bằng nhau'),
    Tip(BigFig('1 – 1'), 'Nối từng cặp, một đổi một. Bên nào còn thừa thì bên đó nhiều hơn'),
  ], [
    (r) {
      final l = [...things]..shuffle(r); final a = rnd(r, 1, 6), b = r.nextInt(4) == 0 ? a : rnd(r, 1, 6);
      final x = cap(l[0].$2), y = cap(l[1].$2);
      return Q.fixed('Bên nào nhiều hơn?', a == b ? 'Bằng nhau' : a > b ? x : y, [x, y, 'Bằng nhau'], fig: CountFig(l[0].$1, a, art2: l[1].$1, n2: b), why: '$x có $a, $y có $b.');
    },
    (r) {
      final l = [...things]..shuffle(r); final a = rnd(r, 2, 7), b = rnd(r, 2, 7);
      final x = cap(l[0].$2), y = cap(l[1].$2);
      return Q.fixed('Bên nào ít hơn?', a == b ? 'Bằng nhau' : a < b ? x : y, [x, y, 'Bằng nhau'], fig: CountFig(l[0].$1, a, art2: l[1].$1, n2: b), why: '$x có $a, $y có $b.');
    },
    (r) { final d = rnd(r, 1, 3), b = rnd(r, 1, 5); return Q.number('Có bao nhiêu con mèo chưa có cá?', d, fig: CountFig('cat', b + d, art2: 'fish', n2: b), why: 'Mỗi con mèo một con cá, còn thừa $d con mèo.'); },
  ]),
  // Chặng 2
  _m(2, 'm-dau', 'Dấu lớn, dấu bé, dấu bằng', 'fish', const [
    Tip(BigFig('5 > 3'), 'Dấu lớn: 5 lớn hơn 3', say: 'Dấu lớn. 5 lớn hơn 3'),
    Tip(BigFig('2 < 4'), 'Dấu bé: 2 bé hơn 4', say: 'Dấu bé. 2 bé hơn 4'),
    Tip(BigFig('3 = 3'), 'Dấu bằng: 3 bằng 3', say: 'Dấu bằng. 3 bằng 3'),
    Tip(ArtFig('fish'), 'Mẹo: dấu như miệng cá, luôn há về phía số lớn hơn'),
  ], [compare(0, 5), compare(0, 10), extreme(0, 10), (r) { final a = rnd(r, 0, 8); return Q.number('Số nào lớn hơn $a và bé hơn ${a + 2}?', a + 1, why: 'Ở giữa $a và ${a + 2} là ${a + 1}.'); }]),
  _m(2, 'm-lien', 'Số liền trước, số liền sau', 'front_facing_baby_chick', const [
    Tip(BigFig('4 → 5'), 'Số liền sau: đếm thêm 1. Liền sau 4 là 5', say: 'Số liền sau thì đếm thêm 1. Liền sau 4 là 5'),
    Tip(BigFig('6 ← 7'), 'Số liền trước: đếm lùi 1. Liền trước 7 là 6', say: 'Số liền trước thì đếm lùi 1. Liền trước 7 là 6'),
  ], [after(0, 9), before(1, 10), between(0, 10), (r) { final n = rnd(r, 1, 9); return Q.pick(r, 'Dãy nào đếm đúng?', '${n - 1}, $n, ${n + 1}', ['$n, ${n - 1}, ${n + 1}', '${n + 1}, ${n - 1}, $n', '${n - 1}, ${n + 1}, $n'], why: 'Đếm lần lượt: ${n - 1}, $n, ${n + 1}.'); }]),
  _m(2, 'm-hinh', 'Hình vuông, tròn, tam giác, chữ nhật', 'puzzle_piece', const [
    Tip(ShapeFig(['sq']), 'Hình vuông: 4 cạnh dài bằng nhau'), Tip(ShapeFig(['rect']), 'Hình chữ nhật: 4 cạnh, có 2 cạnh dài và 2 cạnh ngắn'),
    Tip(ShapeFig(['tri']), 'Hình tam giác: 3 cạnh'), Tip(ShapeFig(['circle']), 'Hình tròn: không có cạnh nào, lăn được'),
  ], [nameShape, countShape,
    (r) { const e = {'sq': 4, 'rect': 4, 'tri': 3}; final k = one(r, e.keys.toList()); return Q.number('${shapeNames[k]} có mấy cạnh?', e[k]!, fig: ShapeFig([k]), why: 'Đếm từng cạnh: có ${e[k]} cạnh.'); },
    facts([
      ('Bánh xe đạp có dạng hình gì?', 'Hình tròn', ['Hình vuông', 'Hình tam giác', 'Hình chữ nhật'], 'Bánh xe tròn nên lăn được.'),
      ('Cánh cửa lớp học thường có dạng hình gì?', 'Hình chữ nhật', ['Hình tròn', 'Hình tam giác'], 'Cửa có 2 cạnh dài, 2 cạnh ngắn.'),
      ('Hình nào có 3 cạnh?', 'Hình tam giác', ['Hình vuông', 'Hình tròn', 'Hình chữ nhật'], 'Tam giác có 3 cạnh.'),
      ('Hình nào không có cạnh?', 'Hình tròn', ['Hình vuông', 'Hình tam giác', 'Hình chữ nhật'], 'Hình tròn không có cạnh.'),
      ('Hình nào có 4 cạnh dài bằng nhau?', 'Hình vuông', ['Hình tam giác', 'Hình tròn'], 'Hình vuông có 4 cạnh bằng nhau.'),
    ])]),
  // Chặng 3
  _m(3, 'm-tach', 'Tách số và gộp số', 'puzzle_piece', const [
    Tip(BondFig(5, 2, 3), '5 tách thành 2 và 3'), Tip(BondFig(5, 2, 3), 'Gộp 2 và 3 lại được 5'), Tip(BondFig(10, 6, 4), '10 gồm 6 và 4'),
  ], [
    (r) { final w = rnd(r, 2, 6), a = rnd(r, 1, w - 1); return Q.number('Gộp $a và ${w - a} được mấy?', w, fig: BondFig(null, a, w - a), why: '$a và ${w - a} gộp lại là $w.'); },
    (r) { final w = rnd(r, 3, 7), a = rnd(r, 1, w - 1); return Q.number('$w gồm $a và mấy?', w - a, fig: BondFig(w, a, null), why: '$w tách thành $a và ${w - a}.'); },
    (r) { final w = rnd(r, 7, 10), a = rnd(r, 1, w - 1); return Q.number('$w gồm $a và mấy?', w - a, fig: BondFig(w, a, null), why: '$w tách thành $a và ${w - a}.'); },
  ]),
  _m(3, 'm-cong5', 'Phép cộng đầu tiên', 'strawberry', const [
    Tip(CountFig('strawberry', 2, art2: 'strawberry', n2: 1), '2 quả dâu thêm 1 quả dâu là 3 quả dâu'),
    Tip(BigFig('2 + 1 = 3'), 'Thêm vào thì làm phép cộng'), Tip(BigFig('4 + 0 = 4'), 'Cộng với 0 thì vẫn giữ nguyên'),
  ], [add(5, picture: true), add(6, picture: true), add(6), (r) { final a = rnd(r, 1, 9), f = r.nextBool(); return Q.number(f ? '$a + 0 = ?' : '0 + $a = ?', a, why: 'Cộng với 0 thì giữ nguyên.'); }]),
  _m(3, 'm-tru5', 'Phép trừ đầu tiên', 'candy', const [
    Tip(CountFig('candy', 4, cross: 1), 'Có 4 cái kẹo, ăn 1 cái, còn 3 cái'),
    Tip(BigFig('4 − 1 = 3'), 'Bớt đi thì làm phép trừ'), Tip(BigFig('5 − 5 = 0'), 'Bớt hết thì còn 0'),
  ], [sub(5, picture: true), sub(6, picture: true), sub(6), (r) { final a = rnd(r, 1, 9), f = r.nextBool(); return Q.number(f ? '$a − 0 = ?' : '$a − $a = ?', f ? a : 0, why: f ? 'Không bớt gì thì giữ nguyên.' : 'Bớt hết thì còn 0.'); }]),
  // Chặng 4
  _m(4, 'm-cong10', 'Cộng trong phạm vi 10', 'hand_with_fingers_splayed', const [
    Tip(CountFig('star', 6, art2: 'star', n2: 3), '6 + 3: bắt đầu từ 6, đếm thêm 3: 7, 8, 9', say: '6 cộng 3. Bắt đầu từ 6, đếm thêm 3: 7, 8, 9'),
    Tip(BigFig('3 + 6 = 6 + 3'), 'Đổi chỗ hai số, kết quả không đổi'), Tip(BigFig('7 + 3 = 10'), 'Nhớ các cặp bằng 10: 9 và 1, 8 và 2, 7 và 3, 6 và 4, 5 và 5'),
  ], [add(10, lo: 5, picture: true), add(10, lo: 6), (r) { final a = rnd(r, 1, 9); return Q.number('$a + ${10 - a} = ?', 10, why: '$a và ${10 - a} là cặp bằng 10.'); }, compareSum(10)]),
  _m(4, 'm-tru10', 'Trừ trong phạm vi 10', 'cherries', const [
    Tip(CountFig('cherries', 8, cross: 3), '8 − 3: gạch đi 3, đếm số còn lại được 5', say: '8 trừ 3. Gạch đi 3, đếm số còn lại được 5'),
    Tip(BigFig('9 − 2'), 'Hoặc đếm lùi 2 bước từ 9: 8, 7'),
    Tip(BondFig(8, 3, 5), '3 + 5 = 8 nên 8 − 3 = 5'),
  ], [sub(10, picture: true), sub(10), (r) { final a = rnd(r, 5, 10), b = rnd(r, 1, a), c = rnd(r, 0, 9), d = a - b; return Q.fixed('Điền dấu: $a − $b … $c', sign(d, c), signs, say: 'Tính $a trừ $b, rồi so sánh với $c', why: '$a − $b = $d, mà $d ${sign(d, c)} $c.'); }]),
  _m(4, 'm-xep10', 'Sắp xếp các số đến 10', 'trophy', const [
    Tip(BigFig('2 5 7 9'), 'Từ bé đến lớn: tìm số bé nhất xếp trước'), Tip(BigFig('9 7 5 2'), 'Từ lớn đến bé: tìm số lớn nhất xếp trước'),
  ], [extreme(0, 10), sortNums(0, 10, 3), sortNums(0, 10)]),
  _m(4, 'm-vitri', 'Trên dưới, trái phải, trước sau', 'cat', const [
    Tip(PosFig('cat', 'dog', true), 'Mèo ở trên, chó ở dưới'), Tip(PosFig('cat', 'dog', false), 'Mèo ở bên trái, chó ở bên phải'),
    Tip(ArtFig('hand_with_fingers_splayed'), 'Mẹo: bé giơ tay viết bài lên. Nếu bé viết tay phải thì đó là bên phải'),
  ], [
    (r) {
      const a = [('cat', 'con mèo'), ('dog', 'con chó'), ('duck', 'con vịt'), ('rabbit_face', 'con thỏ'), ('red_apple', 'quả táo'), ('soccer_ball', 'quả bóng')];
      final l = [...a]..shuffle(r), v = r.nextBool(), f = r.nextBool();
      final w = v ? ['trên', 'dưới'] : ['bên trái', 'bên phải'], ans = f ? w[0] : w[1], other = f ? w[1] : w[0], me = f ? l[0] : l[1], it = f ? l[1] : l[0];
      return Q.pick(r, '${cap(me.$2)} ở … ${it.$2}.', ans, [other, v ? 'bên trái' : 'trên', v ? 'bên phải' : 'dưới'], say: '${me.$2} ở đâu so với ${it.$2}?', fig: PosFig(l[0].$1, l[1].$1, v), why: '${cap(me.$2)} ở $ans.');
    },
    (r) { final n = [...names]..shuffle(r), f = r.nextBool(); return Q.pick(r, 'Xếp hàng, ${n[0]} đứng ${f ? 'trước' : 'sau'} ${n[1]}. Vậy ${n[1]} đứng … ${n[0]}.', f ? 'sau' : 'trước', ['trước', 'sau', 'trên', 'dưới'], say: 'Xếp hàng, ${n[0]} đứng ${f ? 'trước' : 'sau'} ${n[1]}. Vậy ${n[1]} đứng trước hay sau ${n[0]}?', why: 'Trước và sau ngược nhau.'); },
    (r) { final a = rnd(r, 1, 4), b = rnd(r, 1, 4), n = one(r, names); return Q.number('Trong hàng, trước $n có $a bạn, sau $n có $b bạn. Cả hàng có mấy bạn?', a + b + 1, unit: 'bạn', why: '$a bạn, thêm $n, thêm $b bạn: ${a + b + 1} bạn.'); },
  ]),
  // Chặng 5
  _m(5, 'm-thieu', 'Tìm số còn thiếu', 'magic_wand', const [
    Tip(BondFig(7, 4, null), '4 + ? = 7. Từ 4 đếm đến 7 thêm 3 bước, vậy số thiếu là 3', say: '4 cộng mấy bằng 7? Từ 4 đếm đến 7 thêm 3 bước, vậy số thiếu là 3'),
    Tip(BondFig(9, null, 6), '9 − ? = 6. Từ 9 lùi về 6 mất 3 bước', say: '9 trừ mấy bằng 6? Từ 9 lùi về 6 mất 3 bước, vậy số thiếu là 3'),
  ], [
    (r) { final s = rnd(r, 3, 10), a = rnd(r, 1, s - 1); return Q.number('$a + ? = $s', s - a, say: '$a cộng mấy bằng $s?', fig: BondFig(s, a, null), why: '$a + ${s - a} = $s.'); },
    (r) { final s = rnd(r, 3, 10), a = rnd(r, 1, s - 1); return Q.number('? + $a = $s', s - a, say: 'Mấy cộng $a bằng $s?', why: '${s - a} + $a = $s.'); },
    (r) { final a = rnd(r, 3, 10), b = rnd(r, 1, a - 1); return Q.number('$a − ? = ${a - b}', b, say: '$a trừ mấy bằng ${a - b}?', why: '$a − $b = ${a - b}.'); },
    (r) { final a = rnd(r, 3, 10), b = rnd(r, 1, a - 1); return Q.number('? − $b = ${a - b}', a, say: 'Mấy trừ $b bằng ${a - b}?', why: '$a − $b = ${a - b}.'); },
  ]),
  _m(5, 'm-haibuoc', 'Tính hai bước', 'musical_notes', const [
    Tip(BigFig('2 + 3 + 4'), 'Tính từ trái sang phải: 2 + 3 = 5, rồi 5 + 4 = 9', say: 'Tính từ trái sang phải. 2 cộng 3 bằng 5, rồi 5 cộng 4 bằng 9'),
    Tip(BigFig('8 − 3 + 1'), '8 − 3 = 5, rồi 5 + 1 = 6'),
  ], [
    (r) { final a = rnd(r, 1, 4), b = rnd(r, 1, 3), c = rnd(r, 1, 3); return Q.number('$a + $b + $c = ?', a + b + c, fig: BigFig('$a + $b + $c'), why: '$a + $b = ${a + b}, rồi ${a + b} + $c = ${a + b + c}.'); },
    (r) { final a = rnd(r, 1, 6), b = rnd(r, 1, 10 - a), c = rnd(r, 1, a + b); return Q.number('$a + $b − $c = ?', a + b - c, fig: BigFig('$a + $b − $c'), why: '$a + $b = ${a + b}, rồi ${a + b} − $c = ${a + b - c}.'); },
    (r) { final a = rnd(r, 4, 10), b = rnd(r, 1, a - 1), c = rnd(r, 1, 10 - a + b); return Q.number('$a − $b + $c = ?', a - b + c, fig: BigFig('$a − $b + $c'), why: '$a − $b = ${a - b}, rồi ${a - b} + $c = ${a - b + c}.'); },
    (r) { final a = rnd(r, 5, 10), b = rnd(r, 1, a - 2), c = rnd(r, 1, a - b); return Q.number('$a − $b − $c = ?', a - b - c, fig: BigFig('$a − $b − $c'), why: '$a − $b = ${a - b}, rồi ${a - b} − $c = ${a - b - c}.'); },
  ]),
  _m(5, 'm-loivan10', 'Bài toán có lời văn', 'shopping_bags', const [
    Tip(CountFig('balloon', 3, art2: 'balloon', n2: 2), '“Thêm”, “tất cả”, “cả hai” thì làm phép cộng'), Tip(CountFig('cupcake', 5, cross: 2), '“Cho đi”, “bán”, “còn lại” thì làm phép trừ'),
    Tip(ArtFig('pencil'), 'Đọc kĩ bài, tìm hai số, chọn cộng hay trừ, rồi tính'),
  ], [story(true), story(false),
    (r) { final p = r.nextBool(), a = rnd(r, 2, 5), b = rnd(r, 1, a - 1), n = one(r, names); final (_, t) = one(r, gifts); final u = unitOf(t);
      return Q.pick(r, p ? '$n có $a $t, được tặng thêm $b $u. Chọn phép tính đúng để biết có tất cả bao nhiêu.' : '$n có $a $t, cho bạn $b $u. Chọn phép tính đúng để biết còn lại bao nhiêu.',
        p ? '$a + $b' : '$a − $b', ['$a + $b', '$a − $b', '$a + ${b + 1}'], why: p ? 'Được tặng thêm nên làm phép cộng.' : 'Cho bạn là bớt đi nên làm phép trừ.'); }]),
  _m(5, 'm-khoi', 'Khối lập phương, khối hộp chữ nhật', 'wrapped_gift', const [
    Tip(ShapeFig(['cube']), 'Khối lập phương: như viên xúc xắc, mặt nào cũng là hình vuông'), Tip(ShapeFig(['box']), 'Khối hộp chữ nhật: như hộp sữa, viên gạch'),
  ], [
    (r) { final k = one(r, ['cube', 'box']); return Q.pick(r, 'Đây là khối gì?', solidNames[k]!, [...solidNames.values, 'Hình tròn', 'Hình tam giác'], fig: ShapeFig([k]), why: 'Đây là ${solidNames[k]!.toLowerCase()}.'); },
    (r) { final l = [for (var i = 0; i < rnd(r, 3, 6); i++) one(r, ['cube', 'box'])], k = one(r, l), n = l.where((e) => e == k).length; return Q.number('Có bao nhiêu ${solidNames[k]!.toLowerCase()}?', n, fig: ShapeFig(l), why: 'Đếm riêng ${solidNames[k]!.toLowerCase()}: có $n khối.'); },
    facts([
      for (final t in ['Viên xúc xắc', 'Khối rubik']) ('$t có dạng khối gì?', 'Khối lập phương', ['Khối hộp chữ nhật', 'Hình tròn', 'Hình tam giác'], 'Mặt nào cũng là hình vuông.'),
      for (final t in ['Viên gạch', 'Hộp kem đánh răng', 'Bao diêm']) ('$t có dạng khối gì?', 'Khối hộp chữ nhật', ['Khối lập phương', 'Hình tròn', 'Hình tam giác'], 'Các mặt là hình chữ nhật.'),
      ('Mỗi mặt của khối lập phương là hình gì?', 'Hình vuông', ['Hình tròn', 'Hình tam giác'], 'Khối lập phương có các mặt là hình vuông.'),
    ]), countShape]),
  // Chặng 6
  _m(6, 'm-so20', 'Các số từ 11 đến 20', 'birthday_cake', const [
    Tip(BlocksFig(1, 1), '11: mười một. Gồm 1 chục và 1 đơn vị', say: '11 gồm 1 chục và 1 đơn vị'), Tip(BlocksFig(1, 5), '15: mười lăm. Gồm 1 chục và 5 đơn vị', say: '15 gồm 1 chục và 5 đơn vị'), Tip(BlocksFig(2, 0), '20: hai mươi. Gồm 2 chục', say: '20 gồm 2 chục'),
  ], [
    (r) { final n = rnd(r, 11, 19); return Q.number('Có bao nhiêu ô vuông?', n, fig: BlocksFig(1, n - 10), why: '1 chục và ${n - 10} đơn vị là $n.'); },
    after(10, 19), before(11, 20), (r) { final n = rnd(r, 1, 9); return Q.number('10 + $n = ?', 10 + n, why: '1 chục và $n đơn vị là ${10 + n}.'); }, compare(10, 20)]),
  _m(6, 'm-trochuc', 'Các số tròn chục', 'money_bag', const [
    Tip(BlocksFig(3, 0), '3 chục là 30'), Tip(BigFig('10 20 30 40 50'), 'Đếm theo chục: 10, 20, 30, 40, 50'), Tip(BigFig('60 70 80 90 100'), '60, 70, 80, 90, 100. 10 chục là 100'),
  ], [
    (r) { final n = rnd(r, 1, 9); return Q.number('$n chục là số nào?', n * 10, fig: BlocksFig(n, 0), why: '$n chục là ${n * 10}.'); },
    (r) { final n = rnd(r, 1, 9); return Q.number('${n * 10} gồm mấy chục?', n, why: '${n * 10} gồm $n chục.'); },
    (r) { final n = rnd(r, 1, 8); return Q.number('Đếm theo chục: ${n * 10}, rồi đến số nào?', n * 10 + 10, why: 'Thêm 1 chục: ${n * 10 + 10}.'); },
    (r) { final a = rnd(r, 1, 9) * 10, b = rnd(r, 1, 9) * 10; return Q.fixed('Điền dấu: $a … $b', sign(a, b), signs, say: 'Điền dấu lớn, bé hay bằng vào giữa $a và $b', why: '$a là ${a ~/ 10} chục, $b là ${b ~/ 10} chục.'); }]),
  _m(6, 'm-chucdv', 'Chục và đơn vị', 'gem_stone', const [
    Tip(BlocksFig(2, 4), '24 gồm 2 chục và 4 đơn vị'), Tip(BigFig('35 = 30 + 5'), 'Chữ số đứng trước chỉ chục, chữ số đứng sau chỉ đơn vị'),
  ], [
    (r) { final a = rnd(r, 2, 5), b = rnd(r, 1, 9); return Q.number('Có bao nhiêu ô vuông?', a * 10 + b, fig: BlocksFig(a, b), why: '$a chục và $b đơn vị là ${a * 10 + b}.'); },
    (r) { final a = rnd(r, 2, 9), b = rnd(r, 0, 9); return Q.number('Số gồm $a chục và $b đơn vị là số nào?', a * 10 + b, why: 'Viết $a trước, $b sau: ${a * 10 + b}.'); },
    (r) { final a = rnd(r, 2, 9), b = rnd(r, 1, 9), t = r.nextBool(); return Q.number('Số ${a * 10 + b} có mấy ${t ? 'chục' : 'đơn vị'}?', t ? a : b, why: '${a * 10 + b} gồm $a chục và $b đơn vị.'); },
    after(20, 98), before(21, 99)]),
  // Chặng 7
  _m(7, 'm-sosanh100', 'So sánh số có hai chữ số', 'crown', const [
    Tip(BigFig('52 > 38'), 'So hàng chục trước: 5 chục lớn hơn 3 chục'), Tip(BigFig('46 < 49'), 'Chục bằng nhau thì so đơn vị: 6 bé hơn 9'),
  ], [compare(10, 50), compare(20, 99), (r) { final t = rnd(r, 2, 9) * 10, a = t + rnd(r, 0, 9), b = t + rnd(r, 0, 9); return Q.fixed('Điền dấu: $a … $b', sign(a, b), signs, say: 'Điền dấu lớn, bé hay bằng vào giữa $a và $b', why: 'Hàng chục bằng nhau, so hàng đơn vị.'); }, extreme(11, 99), sortNums(11, 99, 3), sortNums(11, 99)]),
  _m(7, 'm-cm', 'Đo độ dài: xăng-ti-mét', 'pencil', const [
    Tip(RulerFig(6), 'Xăng-ti-mét viết tắt là cm. Bút chì này dài 6 cm', say: 'Xăng ti mét viết tắt là xê mờ. Bút chì này dài 6 xăng ti mét'),
    Tip(ArtFig('pencil'), 'Đặt một đầu đúng vạch số 0, rồi đọc số ở đầu kia'),
  ], [
    (r) { final n = rnd(r, 2, 10); return Q.number('Bút chì dài bao nhiêu xăng-ti-mét?', n, unit: 'cm', say: 'Bút chì dài bao nhiêu xăng ti mét?', fig: RulerFig(n), why: 'Từ vạch 0 đến vạch $n là $n cm.'); },
    (r) { final l = distinct(r, 2, 5, 19), o = (['Cái bút', 'Cái thước', 'Sợi dây', 'Cái hộp']..shuffle(r)), d = r.nextBool(), i = (l[0] > l[1]) == d ? 0 : 1; return Q.fixed('${o[0]} dài ${l[0]} cm, ${o[1].toLowerCase()} dài ${l[1]} cm. Cái nào ${d ? 'dài' : 'ngắn'} hơn?', o[i], [o[0], o[1]], why: '${max(l[0], l[1])} cm dài hơn ${min(l[0], l[1])} cm.'); },
    (r) { final a = rnd(r, 2, 8), b = rnd(r, 1, 10 - a); return Q.number('$a cm + $b cm = ?', a + b, unit: 'cm', why: '$a + $b = ${a + b}, nhớ viết cm.'); },
    (r) { final a = rnd(r, 4, 15), b = rnd(r, 1, min(a - 1, a >= 10 ? a - 10 + (a == 10 ? 1 : 0) : 9)); return Q.number('$a cm − $b cm = ?', a - b, unit: 'cm', why: '$a − $b = ${a - b}, nhớ viết cm.'); },
  ]),
  _m(7, 'm-gio', 'Xem đồng hồ', 'alarm_clock', const [
    Tip(ClockFig(3), 'Kim dài chỉ số 12, kim ngắn chỉ số 3: 3 giờ'), Tip(ClockFig(7), 'Kim ngắn chỉ số 7: 7 giờ. Giờ đi học rồi!'), Tip(ArtFig('alarm_clock'), 'Kim ngắn chỉ giờ, kim dài chỉ phút'),
  ], [
    (r) { final h = rnd(r, 1, 12); return Q.number('Đồng hồ chỉ mấy giờ?', h, unit: 'giờ', fig: ClockFig(h), why: 'Kim ngắn chỉ số $h, kim dài chỉ số 12: $h giờ.'); },
    (r) { final h = rnd(r, 1, 12); return Q.pick(r, 'Đồng hồ chỉ mấy giờ?', '$h giờ', ['${h % 12 + 1} giờ', '${(h + 10) % 12 + 1} giờ', if (h != 12) '12 giờ', '${(h + 5) % 12 + 1} giờ'], fig: ClockFig(h), why: 'Kim ngắn chỉ số $h.'); },
    (r) { final h = rnd(r, 1, 9), d = rnd(r, 1, 3); return Q.number('Bây giờ là $h giờ. $d giờ nữa là mấy giờ?', h + d, unit: 'giờ', why: '$h + $d = ${h + d}.'); },
    facts([
      ('Em thường ăn sáng lúc mấy giờ?', '6 giờ sáng', ['12 giờ đêm', '3 giờ chiều', '9 giờ tối'], 'Buổi sáng trước khi đi học.'),
      ('Em thường đi ngủ lúc mấy giờ?', '9 giờ tối', ['9 giờ sáng', '12 giờ trưa', '5 giờ chiều'], 'Buổi tối, ngủ sớm để khoẻ.'),
    ])]),
  _m(7, 'm-tuan', 'Các ngày trong tuần', 'sun_with_face', [
    Tip(const BigFig('7 ngày'), 'Một tuần có 7 ngày: ${days.join(', ')}'), const Tip(ArtFig('backpack'), 'Em đi học từ thứ Hai đến thứ Sáu, nghỉ thứ Bảy và Chủ nhật'),
  ], [
    (r) { final i = r.nextInt(7), f = r.nextBool(), j = (i + (f ? 1 : 6)) % 7; return Q.pick(r, 'Hôm nay là ${days[i].replaceFirst('T', 't')}. ${f ? 'Ngày mai' : 'Hôm qua'} là thứ mấy?', days[j], days, why: '${f ? 'Sau' : 'Trước'} ${days[i].replaceFirst('T', 't')} là ${days[j].replaceFirst('T', 't')}.'); },
    (r) { final i = r.nextInt(7); return Q.pick(r, 'Hôm nay là ${days[i].replaceFirst('T', 't')}. Ngày kia là thứ mấy?', days[(i + 2) % 7], days, say: 'Hôm nay là ${days[i]}. Hai ngày nữa là thứ mấy?', why: 'Ngày kia là sau hôm nay 2 ngày.'); },
    numFacts(const [('Một tuần có mấy ngày?', 7, 'Từ thứ Hai đến Chủ nhật là 7 ngày.'), ('Từ thứ Hai đến thứ Sáu có mấy ngày đi học?', 5, 'Hai, Ba, Tư, Năm, Sáu: 5 ngày.')]),
  ]),
  // Chặng 8
  _m(8, 'm-congtrochuc', 'Cộng, trừ số tròn chục', 'books', const [
    Tip(BigFig('30 + 20 = 50'), '3 chục thêm 2 chục là 5 chục'), Tip(BigFig('70 − 40 = 30'), '7 chục bớt 4 chục còn 3 chục'),
  ], [add2(5, onesToo: false), sub2(5, onesToo: false), (r) { final t = rnd(r, 2, 9), a = rnd(r, 1, t - 1); return Q.number('${a * 10} + ? = ${t * 10}', (t - a) * 10, say: '${a * 10} cộng mấy bằng ${t * 10}?', why: '$a chục thêm ${t - a} chục là $t chục.'); }]),
  _m(8, 'm-cong100a', 'Cộng số có hai chữ số với số có một chữ số', 'honeybee', const [
    Tip(BlocksFig(3, 4), '34 + 5: cộng đơn vị 4 + 5 = 9, giữ nguyên 3 chục, được 39', say: '34 cộng 5. Cộng đơn vị: 4 cộng 5 bằng 9. Giữ nguyên 3 chục, được 39'),
  ], [add2(0), (r) { final t = rnd(r, 2, 9) * 10, b = rnd(r, 1, 9); return Q.number('$t + $b = ?', t + b, why: '${t ~/ 10} chục và $b đơn vị là ${t + b}.'); }, (r) { final q = add2(0)(r); final n = int.parse(q.answer); return Q.pick(r, q.text, q.answer, near(n, lo: 1, hi: 99), fig: q.fig, why: q.why); }]),
  _m(8, 'm-tru100a', 'Trừ số có hai chữ số với số có một chữ số', 'snail', const [
    Tip(BlocksFig(4, 7), '47 − 3: trừ đơn vị 7 − 3 = 4, giữ nguyên 4 chục, được 44', say: '47 trừ 3. Trừ đơn vị: 7 trừ 3 bằng 4. Giữ nguyên 4 chục, được 44'),
  ], [sub2(0), (r) { final q = sub2(0)(r); return Q.pick(r, q.text, q.answer, near(int.parse(q.answer), lo: 1, hi: 99), fig: q.fig, why: q.why); }]),
  // Chặng 9
  _m(9, 'm-congtru100', 'Cộng, trừ các số có hai chữ số', 'unicorn', const [
    Tip(BigFig('42 + 35 = 77'), 'Đơn vị cộng đơn vị: 2 + 5 = 7. Chục cộng chục: 4 + 3 = 7'), Tip(BigFig('68 − 25 = 43'), 'Đơn vị trừ đơn vị: 8 − 5 = 3. Chục trừ chục: 6 − 2 = 4'),
  ], [add2(5), sub2(6), (r) { final q = r.nextBool() ? add2(5)(r) : sub2(5)(r), n = int.parse(q.answer), c = r.nextInt(3) == 0 ? n : max(0, n + rnd(r, -5, 5)), e = q.text.replaceAll(' = ?', ''); return Q.fixed('Điền dấu: $e … $c', sign(n, c), signs, say: 'Tính $e, rồi so sánh với $c', why: '$e = $n, mà $n ${sign(n, c)} $c.'); }]),
  _m(9, 'm-loivan100', 'Bài toán có lời văn với số lớn hơn', 'delivery_truck', const [
    Tip(ArtFig('delivery_truck'), 'Lớp 1A trồng 23 cây, lớp 1B trồng 25 cây. Cả hai lớp trồng 23 + 25 = 48 cây'), Tip(ArtFig('balloon'), 'Có 38 quả bóng, bán 15 quả. Còn lại 38 − 15 = 23 quả bóng'),
  ], [story(true, big: true), story(false, big: true)]),
  _m(9, 'm-quyluat', 'Dãy số có quy luật', 'rainbow', const [
    Tip(BigFig('2 4 6 8'), 'Mỗi số thêm 2. Số tiếp theo là 10'), Tip(BigFig('50 40 30 20'), 'Mỗi số bớt 10. Số tiếp theo là 10'),
  ], [
    (r) { final s = one(r, [1, 2]), a = rnd(r, 1, 12), up = r.nextBool(), st = up ? a : a + 4 * s, d = up ? s : -s; return Q.number('${[for (var i = 0; i < 4; i++) st + d * i].join(', ')}, …  Số tiếp theo là số nào?', st + 4 * d, say: 'Nhìn dãy số, số tiếp theo là số nào?', why: 'Mỗi số ${up ? 'thêm' : 'bớt'} $s.'); },
    (r) { final s = one(r, [5, 10]), a = rnd(r, 0, 5) * s, up = r.nextBool(), st = up ? a : a + 4 * s, d = up ? s : -s; return Q.number('${[for (var i = 0; i < 4; i++) st + d * i].join(', ')}, …  Số tiếp theo là số nào?', st + 4 * d, say: 'Nhìn dãy số, số tiếp theo là số nào?', why: 'Mỗi số ${up ? 'thêm' : 'bớt'} $s.'); },
    (r) { final s = one(r, [1, 2, 10]), a = rnd(r, 1, 20), k = rnd(r, 1, 3); return Q.number('Số nào còn thiếu: ${[for (var i = 0; i < 5; i++) i == k ? '…' : '${a + s * i}'].join(', ')}', a + s * k, say: 'Tìm số còn thiếu trong dãy', why: 'Mỗi số thêm $s nên số thiếu là ${a + s * k}.'); },
  ]),
  _m(9, 'm-lich', 'Xem lịch', 'mantelpiece_clock', const [
    Tip(BigFig('+ 7'), 'Một tuần có 7 ngày. Thứ Ba này là ngày 4 thì thứ Ba tuần sau là ngày 11', say: 'Một tuần có 7 ngày. Thứ Ba này là ngày 4 thì thứ Ba tuần sau là ngày 11'),
  ], [
    (r) { final d = one(r, days).replaceFirst('T', 't'), n = rnd(r, 1, 21); return Q.number('${cap(d)} tuần này là ngày $n. ${cap(d)} tuần sau là ngày bao nhiêu?', n + 7, why: '$n + 7 = ${n + 7}.'); },
    (r) { final n = rnd(r, 2, 27), k = rnd(r, 1, 3); return Q.number('Hôm nay là ngày $n. $k ngày nữa là ngày bao nhiêu?', n + k, why: '$n + $k = ${n + k}.'); },
    (r) { final i = r.nextInt(7), n = rnd(r, 1, 27), k = rnd(r, 1, 2); return Q.pick(r, '${days[i]} là ngày $n. Vậy ngày ${n + k} là thứ mấy?', days[(i + k) % 7], days, why: 'Đếm tiếp $k ngày từ ${days[i].replaceFirst('T', 't')}.'); },
  ]),
];
