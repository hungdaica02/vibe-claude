import 'dart:math';
import 'model.dart';
import 'viet_word.dart';

part 'viet_book.dart';
part 'viet_more.dart';
part 'upper_viet.dart';
part 'viet_extra.dart';

/// Tiếng có hình minh hoạ.
const artOf = {
  'mèo': 'cat', 'chó': 'dog', 'cá': 'fish', 'vịt': 'duck', 'ong': 'honeybee', 'ốc': 'snail', 'cáo': 'fox', 'hổ': 'tiger', 'rùa': 'turtle', 'chuột': 'mouse',
  'khỉ': 'monkey', 'thỏ': 'rabbit_face', 'dê': 'goat', 'ngựa': 'horse', 'gà': 'front_facing_baby_chick', 'bướm': 'butterfly', 'công': 'peacock',
  'chuối': 'banana', 'chanh': 'lemon', 'xoài': 'mango', 'dâu': 'strawberry', 'táo': 'red_apple', 'khoai': 'roasted_sweet_potato', 'kẹo': 'candy',
  'hoa': 'rose', 'trăng': 'crescent_moon', 'sao': 'star', 'mây': 'cloud', 'lá': 'leaf_fluttering_in_wind', 'cây': 'potted_plant',
  'cặp': 'backpack', 'bóng': 'soccer_ball', 'giỏ': 'basket', 'chuông': 'bell', 'sách': 'books', 'vở': 'blue_book', 'bút': 'pen', 'chổi': 'broom', 'cửa': 'door',
  'váy': 'dress', 'nhà': 'house_with_garden', 'quà': 'wrapped_gift', 'mũ': 'womans_hat', 'túi': 'handbag', 'ấm': 'teapot', 'tai': 'ear', 'chân': 'foot',
  'tay': 'hand_with_fingers_splayed', 'sữa': 'glass_of_milk', 'kem': 'ice_cream', 'nơ': 'ribbon', 'bánh': 'cupcake', 'khoá': 'locked', 'nhạc': 'musical_notes',
  'múa': 'woman_dancing', 'tắm': 'person_taking_bath', 'gấu': 'teddy_bear', 'nắng': 'sun',
};
String? pic(String w) { final a = artOf[w]; return a == null || a.isEmpty ? null : a; }
Fig? picFig(String w) => pic(w) == null ? null : ArtFig(pic(w)!);

/// Kho tiếng để học âm và vần. Âm đầu, vần, dấu được tách tự động.
const _words = 'bà bé bò bố bơ bi bàn bạn bảng bánh bát bóng bốn bông bút bột bơi bay bướm bưởi buồn biển '
    'cá cò cô cờ cua cáo cân cam cơm con công cây cặp cốc cóc cột cát cắt cầu cửa cay cau cánh cách '
    'dê dế dâu dao dây da dịu đá đò đi đỏ đủ đèn đôi đất đường đọc điện đuôi đơn đếm '
    'hổ hoa hè hồ hề hai hát hạt học hót hôm hình hươu họp lá lê lọ lúa lan lều lưới lịch làng lớp lợn leo loa lươn lau '
    'mẹ mơ mũ mí mèo mây mắt máy mít mưa múa mứt măng muối mật mận nơ na nụ nồi nón nai nấm nắng năm ngon nương '
    'gà gỗ gấu gạo gối gái gạch gốc gấc gương gần rổ rễ rùa rau rắn rìu răng rêu rơm ruộng sẻ số sò sao sách sóng sữa sen sân sông sáu suối sét sóc '
    'tổ tô tủ tò táo tai tay tôm tên túi trăng tóc tập tháp tính tốt tiền tiếng vở ve vẽ võ về vịt váy voi vàng vườn vui võng vợt viên vẹt vần '
    'xe xô xa xỉ xoài xanh xôi xinh xuống xoè kẻ kê kì kéo kẹo kem kim kính kênh kiến kết kể kịch '
    'chó chị chú chợ chè chuối chanh chuông chổi chim chân chăn chín chuột chơi cháo khế khỉ khô kho khoai khoá khăn khách khoe khiêng khen '
    'nhà nhỏ nho nhớ nhị nhạc nhãn nhiều nhanh nhìn thỏ thơ thư thị thầy thích thơm thuyền thêu thìa tre trà trê trẻ trường trời trống trâu tròn trứng trái '
    'phở phố phà phi pha phòng phim pháo giỏ giá giò già giày giường giọt giấy quà quả quê quế quần quạt quýt ngô ngà ngủ ngõ ngã ngựa ngồi ngọt nghe nghé nghỉ nghệ nghề '
    'ong ốc ấm ớt ếch ôm ông yên yến múi luỹ huy bia mía kia tỉa dưa cưa đùa mua '
    'rét kẹt nết tết bệt ít lụt hút nứt vứt đẹp kẹp chép bếp nếp xếp nhịp kịp tắp lắp gặp tạp nháp mập nấp góp chóp hộp tốp hợp '
    'mắc lắc bắc gật bật giật nhảy vẫy sấy còi ngói nói tôi mới bày tạm khám năm tắm tăm mầm ngầm xóm khóm đốm cốm thơm '
    'hàng trang măng vâng tầng nâng vầng trông không bệnh lệnh đênh lính bình gỗ lạc bác rác bậc giấc móc gốc lốc '
    'ngoan toán khoan đoàn khoang hoàng choàng thoáng khoanh doanh hoành tuần xuân khuân luân khuyên truyện chuyện tuyết thuyết duyệt '
    'buộc cuốn cuộn muốn luôn mượn sườn vượn chiêng riêng miệng luống xuồng khe khoẻ hoe toà thuỷ tuy suy quay loài ngoài '
    'người tươi cười cuối ruồi khướu bướu địu chịu kêu nếu sếu sắc mặc tắc nhắc nhấc vác hột một mốt thớt bớt bắt mặt đặt tất';
final bank = {for (final w in _words.split(' ')) w}.map(Syl.of).toList();

List<String> _wordsNot(Random r, bool Function(Syl) bad, [int n = 3]) => (bank.where((s) => !bad(s)).toList()..shuffle(r)).take(n).map((s) => s.word).toList();

Lesson _v(int stage, String id, String title, String art, List<Tip> tips, List<Gen> gens) => Lesson(id, Subject.tv, stage, title, art, tips, gens);

/// Bài học nguyên âm: nhận ra chữ trong tiếng mở (không có âm cuối).
Lesson _vowels(int stage, String id, List<String> ls, String art, Map<String, String> sample) {
  final open = bank.where((s) => s.rhyme.length == 1 && ls.contains(s.rhyme)).toList();
  final pics = open.where((s) => pic(s.word) != null).toList();
  return _v(stage, id, 'Chữ ${ls.join(', ')}', art, [for (final l in ls) Tip(picFig(sample[l]!) ?? BigFig(l), '$l – ${sample[l]}', say: '$l. $l. ${sample[l]}')], [
    (r) { final s = one(r, open); return Q.pick(r, 'Tiếng “${s.word}” có chữ nào?', s.rhyme, [...ls, 'a', 'o', 'e', 'ê', 'ô', 'u'].where((x) => !s.word.contains(x)), fig: picFig(s.word) ?? BigFig(s.word), why: '“${s.word}” có chữ “${s.rhyme}”.'); },
    (r) { final l = one(r, ls), s = one(r, open.where((s) => s.rhyme == l).toList()); return Q.pick(r, 'Tiếng nào có chữ “$l”?', s.word, _wordsNot(r, (x) => stripTone(x.word).$1.contains(l) || x.rhyme.length > 1), why: '“${s.word}” có chữ “$l”.'); },
    if (pics.length > 2) (r) { final s = one(r, pics); return Q.pick(r, 'Tiếng nào đúng với hình?', s.word, _wordsNot(r, (x) => x.word == s.word || x.rhyme.length > 1), fig: picFig(s.word), why: 'Đây là ${s.word}.'); },
    (r) { final s = one(r, open.where((s) => s.onset.isNotEmpty).toList()); return _build(r, s); },
  ]);
}

/// Ghép âm, vần, dấu thành tiếng.
Q _build(Random r, Syl s) => Q.pick(r, 'Ghép “${s.onset}” với “${s.rhyme}”${s.tone == 0 ? ', không thêm dấu,' : ' và ${tones[s.tone]}'} được tiếng nào?', s.word,
    [...bank.where((x) => x.onset == s.onset && x.rhyme != s.rhyme).map((x) => x.word).toList()..shuffle(r)].take(2).followedBy(_wordsNot(r, (x) => x.onset == s.onset || x.word == s.word, 1)),
    say: 'Ghép ${sounds[s.onset]} với ${s.rhyme}${s.tone == 0 ? ', không thêm dấu' : ' và ${tones[s.tone]}'} được tiếng nào?',
    why: '${s.onset} + ${s.rhyme}${s.tone == 0 ? '' : ' + ${tones[s.tone]}'} → ${s.word}.');

/// Bài học âm đầu.
Lesson _onset(int stage, String id, List<String> ls, String art, Map<String, String> sample) {
  final mine = bank.where((s) => ls.contains(s.onset)).toList();
  final pics = mine.where((s) => pic(s.word) != null).toList();
  return _v(stage, id, 'Âm ${ls.join(', ')}', art, [for (final l in ls) Tip(picFig(sample[l]!) ?? BigFig(l), '$l – ${sample[l]}', say: '${sounds[l]}. ${sample[l]}')], [
    (r) { final s = one(r, mine); return Q.pick(r, 'Tiếng “${s.word}” bắt đầu bằng âm nào?', s.onset, [...ls, 'b', 'm', 'h', 't', 'v'].where((o) => !alike(o, s.onset)), fig: picFig(s.word) ?? BigFig(s.word), why: '“${s.word}” đọc là ${sounds[s.onset]}…, bắt đầu bằng âm “${s.onset}”.'); },
    (r) { final l = one(r, ls), s = one(r, mine.where((s) => s.onset == l).toList()); return Q.pick(r, 'Tiếng nào bắt đầu bằng âm “$l”?', s.word, _wordsNot(r, (x) => alike(x.onset, l)), say: 'Tiếng nào bắt đầu bằng âm ${sounds[l]}?', why: '“${s.word}” bắt đầu bằng âm “$l”.'); },
    if (pics.length > 2) (r) { final s = one(r, pics); return Q.pick(r, 'Điền vào chỗ trống: “…${s.word.substring(s.onset.length)}”', s.onset, onsets.where((o) => !alike(o, s.onset)), say: 'Điền chữ còn thiếu của tiếng ${s.word}', fig: picFig(s.word), why: 'Đây là ${s.word}, viết bằng “${s.onset}”.'); },
    if (pics.length > 2) (r) { final s = one(r, pics); return Q.pick(r, 'Tiếng nào đúng với hình?', s.word, [...mine.map((e) => e.word)], fig: picFig(s.word), why: 'Đây là ${s.word}.'); },
    (r) => _build(r, one(r, mine)),
  ]);
}

/// Bài học vần.
Lesson _rhyme(int stage, String id, List<String> ls, String art, Map<String, String> sample) {
  final mine = bank.where((s) => ls.contains(s.rhyme)).toList();
  final pics = mine.where((s) => pic(s.word) != null).toList();
  return _v(stage, id, 'Vần ${ls.join(', ')}', art, [for (final l in ls) Tip(picFig(sample[l]!) ?? BigFig(l), '$l – ${sample[l]}', say: '$l. $l. ${sample[l]}')], [
    (r) { final s = one(r, mine); return Q.pick(r, 'Tiếng “${s.word}” có vần gì?', s.rhyme, ls.length > 3 ? ls : [...ls, 'an', 'eo', 'ông', 'ai'], fig: picFig(s.word) ?? BigFig(s.word), why: 'Bỏ âm đầu${s.onset.isEmpty ? '' : ' “${s.onset}”'} và dấu, còn vần “${s.rhyme}”.'); },
    (r) { final l = one(r, ls), s = one(r, mine.where((s) => s.rhyme == l).toList()); return Q.pick(r, 'Tiếng nào có vần “$l”?', s.word, _wordsNot(r, (x) => x.rhyme == l), why: '“${s.word}” có vần “$l”.'); },
    if (pics.length > 1) (r) { final s = one(r, pics); return Q.pick(r, 'Tiếng nào đúng với hình?', s.word, [...mine.map((e) => e.word)], fig: picFig(s.word), why: 'Đây là ${s.word}.'); },
    (r) => _build(r, one(r, mine.where((s) => s.onset.isNotEmpty).toList())),
  ]);
}

Gen _table(List<(String, String, List<String>)> l, {String Function(String q, String a)? why}) => (r) {
  final (q, a, w) = one(r, l);
  return Q.pick(r, q, a, w, why: why?.call(q, a) ?? 'Đáp án là “$a”.', say: q.replaceAll('…', ' gì đó '));
};

const _groups = {
  'người': ['cô giáo', 'bác sĩ', 'em bé', 'bố mẹ', 'ông bà', 'học sinh', 'chú công an', 'bạn gái', 'cô ca sĩ'],
  'con vật': ['con mèo', 'con gà', 'con voi', 'con cá', 'con ong', 'con trâu', 'con thỏ', 'con chim', 'con ếch'],
  'đồ vật': ['cái bàn', 'cái ghế', 'cái bút', 'quyển vở', 'cái cặp', 'cái nồi', 'cái đèn', 'cái chổi', 'chiếc xe đạp'],
  'cây cối, hoa quả': ['cây tre', 'quả cam', 'hoa hồng', 'cây bàng', 'quả chuối', 'hoa sen', 'cây dừa', 'quả xoài'],
};
const _acts = ['hát', 'chạy', 'nhảy', 'bơi', 'đọc sách', 'viết bài', 'vẽ tranh', 'múa', 'ăn cơm', 'quét nhà', 'nấu cơm', 'rửa tay', 'tưới cây', 'đá bóng'];
const _notActs = ['cái bàn', 'màu đỏ', 'quả cam', 'con mèo', 'xinh đẹp', 'cô giáo', 'quyển vở', 'mùa xuân', 'cái ghế', 'rất cao'];
const _features = [
  ('Lá cây thường có màu gì?', 'xanh', ['đen', 'tím', 'hồng']), ('Quả chuối chín có màu gì?', 'vàng', ['đen', 'tím', 'trắng']), ('Hạt gạo có màu gì?', 'trắng', ['đen', 'tím', 'xanh']),
  ('Than có màu gì?', 'đen', ['trắng', 'hồng', 'vàng']), ('Quả dâu chín có màu gì?', 'đỏ', ['xanh', 'đen', 'trắng']), ('Lông gà con thường có màu gì?', 'vàng', ['xanh', 'tím', 'hồng']),
  ('Quả chanh có vị gì?', 'chua', ['ngọt', 'cay', 'mặn']), ('Cái kẹo có vị gì?', 'ngọt', ['chua', 'cay', 'mặn']), ('Quả ớt có vị gì?', 'cay', ['ngọt', 'mặn', 'chua']), ('Hạt muối có vị gì?', 'mặn', ['ngọt', 'cay', 'chua']),
  ('Cục đá thì thế nào?', 'cứng', ['mềm', 'chua', 'dài']), ('Cái gối thì thế nào?', 'mềm', ['cứng', 'cay', 'nhọn']), ('Nước đá thì thế nào?', 'lạnh', ['nóng', 'cay', 'mềm']), ('Ngọn lửa thì thế nào?', 'nóng', ['lạnh', 'ngọt', 'cứng']),
  ('Con voi thì thế nào?', 'to lớn', ['bé xíu', 'nhẹ', 'mỏng']), ('Con kiến thì thế nào?', 'bé xíu', ['to lớn', 'nặng', 'cao']), ('Con rùa đi thế nào?', 'chậm chạp', ['nhanh nhẹn', 'bay cao']), ('Từ nào chỉ màu sắc?', 'hồng', ['bàn', 'chạy', 'cá']), ('Từ nào chỉ màu sắc?', 'xanh', ['mẹ', 'ngủ', 'ghế']),
];
const _opposites = [('cao', 'thấp'), ('to', 'nhỏ'), ('dài', 'ngắn'), ('nhanh', 'chậm'), ('nóng', 'lạnh'), ('đen', 'trắng'), ('ngày', 'đêm'), ('vui', 'buồn'), ('trên', 'dưới'), ('trong', 'ngoài'), ('mở', 'đóng'), ('khóc', 'cười'), ('nhiều', 'ít'), ('cứng', 'mềm'), ('mới', 'cũ'), ('no', 'đói'), ('sạch', 'bẩn'), ('đúng', 'sai'), ('xa', 'gần'), ('dày', 'mỏng'), ('nặng', 'nhẹ'), ('trước', 'sau')];
/// Các từ chỉ kích thước gần nghĩa nhau, không dùng lẫn làm đáp án sai.
const _sizes = {'cao', 'to', 'dài', 'nhiều', 'dày', 'thấp', 'nhỏ', 'ngắn', 'ít', 'mỏng', 'vui', 'cười', 'buồn', 'khóc'};
const _spell = [
  ('con …âu', 'tr', 'ch'), ('…ăng tròn', 'tr', 'ch'), ('bức …anh vẽ', 'tr', 'ch'), ('cái …ống', 'tr', 'ch'), ('…ường học', 'tr', 'ch'), ('bầu …ời', 'tr', 'ch'), ('…ơi bóng', 'ch', 'tr'), ('…im hót', 'ch', 'tr'), ('cá …ép', 'ch', 'tr'), ('quả …uối', 'ch', 'tr'), ('đôi …ân', 'ch', 'tr'),
  ('hoa …en', 's', 'x'), ('ngôi …ao', 's', 'x'), ('quyển …ách', 's', 'x'), ('dòng …ông', 's', 'x'), ('chim …ẻ', 's', 'x'), ('buổi …áng', 's', 'x'), ('…e đạp', 'x', 's'), ('màu …anh', 'x', 's'), ('…inh đẹp', 'x', 's'), ('quả …oài', 'x', 's'), ('mùa …uân', 'x', 's'),
  ('…á cây', 'l', 'n'), ('bông …úa', 'l', 'n'), ('con …ợn', 'l', 'n'), ('…ớp học', 'l', 'n'), ('…àm bài', 'l', 'n'), ('cái …ón', 'n', 'l'), ('trời …ắng', 'n', 'l'), ('quả …a', 'n', 'l'), ('…ấu cơm', 'n', 'l'), ('dòng …ước', 'n', 'l'),
];
const _fill = [
  ('Bé … mẹ.', 'yêu', ['bàn', 'xanh', 'cá']), ('Mẹ … cơm trong bếp.', 'nấu', ['bay', 'bơi', 'hót']), ('Con chim … trên cành cây.', 'hót', ['viết', 'nấu', 'cày']), ('Con cá … dưới nước.', 'bơi', ['bay', 'đọc', 'hót']),
  ('Em … răng trước khi đi ngủ.', 'đánh', ['ăn', 'chạy', 'đọc']), ('Mặt trời toả … rực rỡ.', 'nắng', ['mưa', 'bút', 'cá']), ('Bà … chuyện cho bé nghe.', 'kể', ['ăn', 'bơi', 'rửa']), ('Trời mưa, em mang theo cái ….', 'ô', ['quạt', 'bánh', 'gối']),
  ('Cô giáo … bài cho chúng em.', 'giảng', ['bay', 'bơi', 'ngủ']), ('Bố … cây trong vườn.', 'tưới', ['uống', 'đọc', 'mặc']), ('Con mèo … chuột.', 'bắt', ['viết', 'đọc', 'hát']), ('Em … áo ấm khi trời lạnh.', 'mặc', ['ăn', 'uống', 'đọc']),
  ('Bầu trời hôm nay rất ….', 'xanh', ['chạy', 'ghế', 'mèo']), ('Em dùng … để viết bài.', 'bút', ['bát', 'chổi', 'gối']), ('Chị dùng chổi để … nhà.', 'quét', ['ăn', 'đọc', 'vẽ']), ('Con ong … mật trên bông hoa.', 'hút', ['đọc', 'quét', 'nói']),
  ('Buổi tối, … sáng trên bầu trời.', 'trăng', ['cá', 'bàn', 'cặp']), ('Em … tay trước khi ăn cơm.', 'rửa', ['uống', 'đọc', 'chạy']), ('Chú gà trống gáy vào buổi ….', 'sáng', ['bàn', 'cơm', 'xanh']), ('Em khoanh tay … ông bà.', 'chào', ['ăn', 'bơi', 'vẽ']),
];
const _sentences = [
  ['Bà', 'kể', 'chuyện.'], ['Mẹ', 'nấu', 'cơm.'], ['Bé', 'vẽ', 'con', 'mèo.'], ['Em', 'yêu', 'bố', 'mẹ.'], ['Con', 'chim', 'hót.'], ['Bố', 'đi', 'làm.'], ['Em', 'đi', 'học', 'cùng', 'mẹ.'], ['Hoa', 'hồng', 'rất', 'thơm.'],
  ['Cô', 'giáo', 'giảng', 'bài.'], ['Chú', 'mèo', 'đang', 'ngủ.'], ['Cả', 'nhà', 'ăn', 'cơm.'], ['Bạn', 'Lan', 'hát', 'hay.'], ['Ông', 'tưới', 'cây.'], ['Trời', 'hôm', 'nay', 'đẹp.'], ['Em', 'quét', 'nhà', 'giúp', 'mẹ.'], ['Con', 'cá', 'bơi', 'dưới', 'nước.'],
  ['Đàn', 'gà', 'con', 'kêu', 'chiếp', 'chiếp.'], ['Mặt', 'trăng', 'tròn', 'như', 'quả', 'bóng.'],
];
const _marks = [
  ('Bạn tên là gì', '?'), ('Hôm nay là thứ mấy', '?'), ('Mẹ đang làm gì', '?'), ('Em thích quả nào', '?'), ('Ai đưa em đi học', '?'), ('Con mèo ở đâu', '?'), ('Bạn có khoẻ không', '?'), ('Vì sao bé khóc', '?'), ('Bao giờ bố về', '?'),
  ('Em đi học', '.'), ('Bà trồng rau', '.'), ('Con mèo nằm ngủ', '.'), ('Mẹ mua cho em cái bút', '.'), ('Hoa phượng nở đỏ', '.'), ('Bố đọc báo', '.'), ('Bé rửa tay sạch sẽ', '.'), ('Lớp em có nhiều bạn', '.'), ('Chú chó vẫy đuôi', '.'),
];
const _capital = [('Lan', 'học bài.', 'Bạn'), ('Nam', 'đá bóng.', 'Bạn'), ('Hà', 'cho em kẹo.', 'Chị'), ('Minh', 'vẽ tranh.', 'Anh'), ('Mai', 'dạy hát.', 'Cô'), ('Bảo', 'đi bơi.', 'Em'), ('Na', 'ngủ trưa.', 'Bé'), ('Hoa', 'bán rau.', 'Bác')];
const _polite = [
  ('Khi đến lớp gặp cô giáo, em nói gì?', 'Em chào cô ạ!', ['Cô ơi, đi đi!', 'Tạm biệt cô!', 'Em xin lỗi cô!']), ('Khi được bạn cho mượn bút, em nói gì?', 'Cảm ơn bạn!', ['Xin lỗi bạn!', 'Mình không thích!', 'Chào bạn!']),
  ('Khi lỡ làm bạn ngã, em nói gì?', 'Mình xin lỗi bạn!', ['Cảm ơn bạn!', 'Kệ bạn!', 'Chúc mừng bạn!']), ('Khi đi học về, em nói gì với bố mẹ?', 'Con chào bố mẹ, con đã về ạ!', ['Con chúc bố mẹ ngủ ngon!', 'Con cảm ơn bố mẹ!', 'Con xin lỗi!']),
  ('Trước khi đi ngủ, em nói gì với mẹ?', 'Chúc mẹ ngủ ngon ạ!', ['Chúc mẹ buổi sáng vui vẻ!', 'Con xin lỗi mẹ!', 'Con đi học đây!']), ('Khi bà cho em quà, em làm thế nào?', 'Nhận bằng hai tay và cảm ơn bà', ['Giật lấy quà', 'Không nói gì', 'Chạy đi luôn']),
  ('Sinh nhật bạn, em nói gì?', 'Chúc mừng sinh nhật bạn!', ['Mình xin lỗi!', 'Tạm biệt bạn!', 'Cảm ơn bạn!']), ('Muốn nói trong giờ học, em làm gì?', 'Giơ tay xin phép cô', ['Nói thật to', 'Chạy lên bảng', 'Đập bàn']),
  ('Khi bạn buồn, em nên làm gì?', 'Hỏi thăm và an ủi bạn', ['Cười bạn', 'Bỏ đi chỗ khác', 'Lấy đồ của bạn']), ('Khi tan học chia tay bạn, em nói gì?', 'Tạm biệt, hẹn gặp lại bạn!', ['Chúc bạn ngủ ngon!', 'Mình xin lỗi!', 'Cảm ơn bạn!']),
  ('Nhặt được bút của bạn, em làm gì?', 'Trả lại cho bạn', ['Giấu đi', 'Mang về nhà', 'Vứt đi']), ('Khi người lớn đang nói chuyện, em nên làm gì?', 'Chờ người lớn nói xong', ['Hét thật to', 'Ngắt lời ngay', 'Kéo áo người lớn']),
];
const _riddles = [
  ('Con gì kêu meo meo, thích bắt chuột?', 'Con mèo', ['Con chó', 'Con gà', 'Con vịt']), ('Con gì có cái vòi dài, tai to như cái quạt?', 'Con voi', ['Con bò', 'Con mèo', 'Con thỏ']), ('Con gì cõng nhà trên lưng, bò thật chậm?', 'Con ốc sên', ['Con chim', 'Con ngựa', 'Con khỉ']),
  ('Con gì tai dài, thích ăn cà rốt?', 'Con thỏ', ['Con cá', 'Con gà', 'Con trâu']), ('Con gì chăm chỉ bay đi tìm hoa làm mật?', 'Con ong', ['Con kiến', 'Con cua', 'Con vịt']), ('Con gì gáy ò ó o mỗi sáng?', 'Con gà trống', ['Con vịt', 'Con chó', 'Con ếch']),
  ('Cái gì có kim mà không khâu, ngày đêm kêu tích tắc?', 'Cái đồng hồ', ['Cái bàn', 'Cái áo', 'Cái bút']), ('Cái gì che mưa che nắng, mở ra như bông hoa?', 'Cái ô', ['Cái nồi', 'Cái ghế', 'Cái thước']), ('Quả gì vỏ vàng, cong cong như trăng khuyết?', 'Quả chuối', ['Quả dưa hấu', 'Quả nho', 'Quả mít']),
  ('Cái gì ban ngày trốn mất, ban đêm sáng, lúc tròn lúc khuyết?', 'Mặt trăng', ['Mặt trời', 'Cái đèn pin', 'Đám mây']), ('Cái gì có nhiều trang, dạy em bao điều hay?', 'Quyển sách', ['Cái cặp', 'Cái bảng', 'Cái bút']), ('Con gì sống dưới nước, có vây, không có chân?', 'Con cá', ['Con ếch', 'Con chim', 'Con mèo']),
  ('Hoa gì mọc dưới ao, lá tròn to, thơm mát?', 'Hoa sen', ['Hoa hồng', 'Hoa cúc', 'Hoa đào']), ('Con gì mặc áo đen trắng, đi lạch bạch trên băng?', 'Chim cánh cụt', ['Con hổ', 'Con khỉ', 'Con ngựa']),
];

// Bài đọc tự soạn. Mỗi câu hỏi: câu hỏi, đáp án, đáp án sai.
typedef _Story = (String title, String text, List<(String, String, List<String>)> qs);
const _stories1 = <_Story>[
  ('Chó Đốm', 'Nhà Na có chó Đốm. Đốm có lông trắng và đốm đen. Đốm thích gặm xương. Na đi học về, Đốm vẫy đuôi mừng.', [
    ('Nhà Na có con gì?', 'Con chó', ['Con mèo', 'Con gà', 'Con thỏ']), ('Đốm thích gì?', 'Gặm xương', ['Ăn cỏ', 'Bắt cá', 'Leo cây']), ('Na đi học về, Đốm làm gì?', 'Vẫy đuôi mừng', ['Đi ngủ', 'Trốn đi', 'Ăn cơm']), ('Lông của Đốm màu gì?', 'Trắng và đen', ['Vàng và nâu', 'Xám', 'Đỏ'])]),
  ('Bé giúp mẹ', 'Mẹ nấu cơm. Bé nhặt rau. Bố lau nhà. Cả nhà cùng làm, thật là vui.', [
    ('Ai nấu cơm?', 'Mẹ', ['Bố', 'Bé', 'Bà']), ('Bé làm gì?', 'Nhặt rau', ['Lau nhà', 'Nấu cơm', 'Xem ti vi']), ('Ai lau nhà?', 'Bố', ['Mẹ', 'Bé', 'Ông']), ('Cả nhà cùng làm thì thế nào?', 'Thật là vui', ['Rất buồn', 'Rất mệt', 'Rất sợ'])]),
  ('Trời mưa', 'Trời mưa to. Ếch kêu ộp ộp. Vịt tắm mưa. Gà con chạy vào nấp dưới cánh mẹ.', [
    ('Trời thế nào?', 'Mưa to', ['Nắng to', 'Có tuyết', 'Nhiều sao']), ('Con gì kêu ộp ộp?', 'Ếch', ['Vịt', 'Gà con', 'Chó']), ('Con gì tắm mưa?', 'Vịt', ['Gà con', 'Mèo', 'Ếch']), ('Gà con nấp ở đâu?', 'Dưới cánh mẹ', ['Trong nhà', 'Dưới ao', 'Trên cây'])]),
];
const _stories2 = <_Story>[
  ('Cây xoài của ông', 'Trước nhà ông có một cây xoài to. Mùa hè, xoài chín vàng, thơm khắp sân. Ông hái xoài cho cả nhà ăn. Ông để dành quả ngon nhất cho bà.', [
    ('Cây xoài ở đâu?', 'Trước nhà ông', ['Sau trường học', 'Bên bờ sông', 'Trong công viên']), ('Xoài chín vào mùa nào?', 'Mùa hè', ['Mùa đông', 'Mùa xuân', 'Mùa thu']), ('Ông để dành quả ngon nhất cho ai?', 'Cho bà', ['Cho bố', 'Cho bạn', 'Cho chim']), ('Ông là người thế nào?', 'Yêu thương mọi người', ['Lười biếng', 'Hay quên', 'Khó tính'])]),
  ('Chiếc bút của Minh', 'Giờ tập viết, bút của Nam bị hết mực. Nam lo lắng. Minh liền cho Nam mượn một chiếc bút. Nam cười và nói: “Cảm ơn Minh nhé!”.', [
    ('Vì sao Nam lo lắng?', 'Vì bút hết mực', ['Vì quên vở', 'Vì đói bụng', 'Vì trời mưa']), ('Ai cho Nam mượn bút?', 'Minh', ['Cô giáo', 'Mẹ', 'Lan']), ('Nam nói gì với Minh?', 'Cảm ơn Minh nhé!', ['Xin lỗi Minh!', 'Chào Minh!', 'Tạm biệt Minh!']), ('Minh là người bạn thế nào?', 'Tốt bụng', ['Ích kỉ', 'Nghịch ngợm', 'Nhút nhát'])]),
  ('Đi biển', 'Chủ nhật, cả nhà Mai đi biển. Mai xây lâu đài cát. Em Bi nhặt vỏ ốc. Sóng vỗ rì rào. Chiều về, hai chị em vẫn nhớ biển.', [
    ('Nhà Mai đi biển ngày nào?', 'Chủ nhật', ['Thứ Hai', 'Thứ Năm', 'Thứ Bảy']), ('Mai làm gì ở biển?', 'Xây lâu đài cát', ['Nhặt vỏ ốc', 'Câu cá', 'Ngủ trưa']), ('Ai nhặt vỏ ốc?', 'Em Bi', ['Mai', 'Bố', 'Mẹ']), ('Từ nào tả tiếng sóng?', 'rì rào', ['lâu đài', 'vỏ ốc', 'chủ nhật'])]),
];
const _stories3 = <_Story>[
  ('Kiến và chim nhỏ', 'Kiến bị rơi xuống suối. Chim nhỏ thấy vậy liền thả xuống một chiếc lá. Kiến bám vào lá và lên được bờ. Hôm sau, kiến thấy một chiếc bẫy đặt gần tổ chim. Kiến vội báo cho chim bay đi. Từ đó, hai bạn chơi với nhau rất thân.', [
    ('Chuyện gì xảy ra với kiến?', 'Bị rơi xuống suối', ['Bị lạc đường', 'Bị ốm', 'Bị đói']), ('Chim nhỏ giúp kiến bằng cách nào?', 'Thả xuống một chiếc lá', ['Gọi bạn bè', 'Nhảy xuống suối', 'Cho kiến ăn']), ('Kiến giúp chim việc gì?', 'Báo có bẫy để chim bay đi', ['Tìm thức ăn', 'Xây tổ', 'Hát cho chim nghe']), ('Câu chuyện khuyên em điều gì?', 'Giúp đỡ lẫn nhau', ['Không chơi với bạn', 'Đi ngủ sớm', 'Ăn nhiều rau'])]),
  ('Hạt giống nhỏ', 'Một hạt giống nhỏ nằm dưới đất. Mưa xuân tưới mát cho hạt. Nắng ấm gọi hạt dậy. Hạt nảy mầm, lớn dần thành cây hoa. Bướm bay đến nói: “Bạn đẹp quá!”. Cây hoa mỉm cười cảm ơn mưa và nắng.', [
    ('Lúc đầu hạt giống nằm ở đâu?', 'Dưới đất', ['Trên cây', 'Trong hộp', 'Dưới nước']), ('Ai tưới mát cho hạt?', 'Mưa xuân', ['Nắng', 'Bướm', 'Cô giáo']), ('Hạt lớn lên thành gì?', 'Cây hoa', ['Con bướm', 'Cây dừa', 'Đám mây']), ('Cây hoa cảm ơn ai?', 'Mưa và nắng', ['Bướm và ong', 'Đất và đá', 'Chim và gió'])]),
  ('Rùa tập múa', 'Trường trong rừng sắp mở hội. Rùa muốn múa nhưng chân rùa rất chậm. Các bạn bảo rùa nghỉ đi. Rùa không nản. Ngày nào rùa cũng tập. Đến hôm hội, rùa múa thật đều và đẹp. Ai cũng vỗ tay khen rùa.', [
    ('Trường trong rừng sắp có gì?', 'Mở hội', ['Nghỉ hè', 'Thi chạy', 'Trồng cây']), ('Chân rùa thế nào?', 'Rất chậm', ['Rất nhanh', 'Rất dài', 'Rất cao']), ('Rùa đã làm gì để múa đẹp?', 'Ngày nào cũng tập', ['Nhờ bạn múa hộ', 'Nghỉ ở nhà', 'Mua váy đẹp']), ('Em học được gì ở rùa?', 'Kiên trì, không nản', ['Đi thật chậm', 'Hay khóc', 'Ngủ thật nhiều'])]),
];
Lesson _reading(int stage, String id, String title, String art, List<_Story> l) => _v(stage, id, title, art, [
  for (final (t, x, _) in l) Tip(StoryFig(t, x), 'Bé đọc hoặc nghe bài, rồi trả lời câu hỏi nhé', say: '$t. $x'),
], [
  for (var k = 0; k < 4; k++) (r) { final (t, x, qs) = one(r, l); final (q, a, w) = qs[k]; return Q.pick(r, q, a, w, fig: StoryFig(t, x), why: 'Đọc lại bài “$t” để tìm: $a.'); },
]);
int _syllables(String s) => s.trim().split(RegExp(r'\s+')).length;
const _upper = {'a': 'A', 'b': 'B', 'c': 'C', 'd': 'D', 'đ': 'Đ', 'e': 'E', 'ê': 'Ê', 'g': 'G', 'h': 'H', 'i': 'I', 'k': 'K', 'l': 'L', 'm': 'M', 'n': 'N', 'o': 'O', 'ô': 'Ô', 'ơ': 'Ơ', 'p': 'P', 'q': 'Q', 'r': 'R', 's': 'S', 't': 'T', 'u': 'U', 'ư': 'Ư', 'v': 'V', 'x': 'X', 'y': 'Y'};
const _pairs = {'c': 'k', 'k': 'c', 'g': 'gh', 'gh': 'g', 'ng': 'ngh', 'ngh': 'ng'};
final _rule = bank.where((s) => _pairs.containsKey(s.onset)).toList();
String _wrongSpell(Syl s) => _pairs[s.onset]! + s.word.substring(s.onset.length);

final vietLessons = <Lesson>[
  // Chặng 1
  _vowels(1, 'v-a', ['a', 'o', 'ô', 'ơ'], 'fish', {'a': 'cá', 'o': 'thỏ', 'ô': 'hổ', 'ơ': 'vở'}),
  _vowels(1, 'v-e', ['e', 'ê', 'i', 'u', 'ư'], 'goat', {'e': 'xe', 'ê': 'dê', 'i': 'khỉ', 'u': 'mũ', 'ư': 'thư'}),
  _onset(1, 'v-b', ['b', 'c', 'd', 'đ'], 'fish', {'b': 'bà', 'c': 'cá', 'd': 'dê', 'đ': 'đò'}),
  // Chặng 2
  _onset(2, 'v-h', ['h', 'l', 'm', 'n'], 'tiger', {'h': 'hổ', 'l': 'lá', 'm': 'mèo', 'n': 'nơ'}),
  _onset(2, 'v-g', ['g', 'r', 's', 't'], 'front_facing_baby_chick', {'g': 'gà', 'r': 'rùa', 's': 'sao', 't': 'táo'}),
  _onset(2, 'v-v', ['v', 'x', 'k'], 'blue_book', {'v': 'vở', 'x': 'xoài', 'k': 'kẹo'}),
  _v(2, 'v-thanh', 'Sáu dấu thanh', 'musical_notes', const [
    Tip(BigFig('ba'), 'Không dấu: ba'), Tip(BigFig('bà'), 'Dấu huyền: bà'), Tip(BigFig('bá'), 'Dấu sắc: bá'), Tip(BigFig('bả'), 'Dấu hỏi: bả'), Tip(BigFig('bã'), 'Dấu ngã: bã'), Tip(BigFig('bạ'), 'Dấu nặng: bạ'),
  ], [
    (r) { final t = r.nextInt(6), s = one(r, bank.where((s) => s.tone == t).toList()); return Q.pick(r, 'Tiếng “${s.word}” mang dấu gì?', cap(tones[t]), tones.map(cap), fig: BigFig(s.word), why: '“${s.word}”: ${tones[t]}.'); },
    (r) { final t = rnd(r, 1, 5), s = one(r, bank.where((s) => s.tone == t).toList()); return Q.pick(r, 'Tiếng nào có ${tones[t]}?', s.word, _wordsNot(r, (x) => x.tone == t), why: '“${s.word}” có ${tones[t]}.'); },
  ]),
  // Chặng 3
  _onset(3, 'v-ch', ['ch', 'kh', 'nh'], 'dog', {'ch': 'chó', 'kh': 'khỉ', 'nh': 'nhà'}),
  _onset(3, 'v-th', ['th', 'tr', 'ph'], 'rabbit_face', {'th': 'thỏ', 'tr': 'trăng', 'ph': 'phở'}),
  _onset(3, 'v-gi', ['gi', 'qu', 'ng'], 'horse', {'gi': 'giỏ', 'qu': 'quà', 'ng': 'ngựa'}),
  _v(3, 'v-quytac', 'Khi nào viết k, gh, ngh?', 'candy', const [
    Tip(BigFig('k gh ngh'), 'Đứng trước e, ê, i thì viết k, gh, ngh: kẹo, ghế, nghe', say: 'Đứng trước e, ê, i thì viết ca, gờ kép, ngờ kép. Ví dụ: kẹo, ghế, nghe'),
    Tip(BigFig('c g ng'), 'Đứng trước các chữ còn lại thì viết c, g, ng: cá, gà, ngủ', say: 'Đứng trước các chữ còn lại thì viết cờ, gờ, ngờ. Ví dụ: cá, gà, ngủ'),
  ], [
    (r) { final s = one(r, _rule); return Q.pick(r, 'Điền vào chỗ trống: “…${s.word.substring(s.onset.length)}”', s.onset, [_pairs[s.onset]!], say: 'Điền chữ còn thiếu của tiếng ${s.word}', fig: picFig(s.word), why: '${{'k', 'gh', 'ngh'}.contains(s.onset) ? 'Trước e, ê, i' : 'Không đứng trước e, ê, i nên'} viết “${s.onset}”: ${s.word}.'); },
    (r) { final s = one(r, _rule); return Q.pick(r, 'Tiếng nào viết đúng?', s.word, [_wrongSpell(s)], why: 'Viết đúng là “${s.word}”.'); },
    (r) { final l = [..._rule]..shuffle(r); final s = l.first; return Q.pick(r, 'Tiếng nào viết sai?', _wrongSpell(s), l.skip(1).take(2).map((e) => e.word), why: 'Phải viết là “${s.word}”.'); },
  ]),
  // Chặng 4
  _rhyme(4, 'v-an', ['an', 'ăn', 'ân'], 'foot', {'an': 'bàn', 'ăn': 'khăn', 'ân': 'chân'}),
  _rhyme(4, 'v-on', ['on', 'ôn', 'ơn', 'en', 'ên', 'in'], 'sunflower', {'on': 'nón', 'ôn': 'bốn', 'ơn': 'lợn', 'en': 'đèn', 'ên': 'tên', 'in': 'chín'}),
  _rhyme(4, 'v-am', ['am', 'ăm', 'âm', 'om', 'ôm', 'ơm'], 'teapot', {'am': 'cam', 'ăm': 'tắm', 'âm': 'ấm', 'om': 'xóm', 'ôm': 'tôm', 'ơm': 'cơm'}),
  _rhyme(4, 'v-ai', ['ai', 'ay', 'ây'], 'ear', {'ai': 'tai', 'ay': 'tay', 'ây': 'cây'}),
  _rhyme(4, 'v-oi', ['oi', 'ôi', 'ơi'], 'broom', {'oi': 'voi', 'ôi': 'chổi', 'ơi': 'bơi'}),
  // Chặng 5
  _rhyme(5, 'v-ao', ['ao', 'eo', 'au', 'âu'], 'cat', {'ao': 'táo', 'eo': 'mèo', 'au': 'rau', 'âu': 'dâu'}),
  _rhyme(5, 'v-ang', ['ang', 'ăng', 'âng', 'ong', 'ông'], 'crescent_moon', {'ang': 'vàng', 'ăng': 'trăng', 'âng': 'tầng', 'ong': 'ong', 'ông': 'công'}),
  _rhyme(5, 'v-anh', ['anh', 'ênh', 'inh', 'ach', 'êch', 'ich'], 'lemon', {'anh': 'chanh', 'ênh': 'kênh', 'inh': 'kính', 'ach': 'sách', 'êch': 'ếch', 'ich': 'lịch'}),
  _rhyme(5, 'v-at', ['at', 'ăt', 'ât', 'ot', 'ôt', 'ơt'], 'musical_notes', {'at': 'hát', 'ăt': 'mắt', 'ât': 'đất', 'ot': 'giọt', 'ôt': 'cột', 'ơt': 'vợt'}),
  _rhyme(5, 'v-et', ['et', 'êt', 'it', 'ut', 'ưt'], 'duck', {'et': 'vẹt', 'êt': 'tết', 'it': 'vịt', 'ut': 'bút', 'ưt': 'mứt'}),
  // Chặng 6
  _rhyme(6, 'v-ac', ['ac', 'ăc', 'âc', 'oc', 'ôc'], 'snail', {'ac': 'nhạc', 'ăc': 'bắc', 'âc': 'gấc', 'oc': 'sóc', 'ôc': 'ốc'}),
  _rhyme(6, 'v-ap', ['ap', 'ăp', 'âp', 'op', 'ôp', 'ơp'], 'backpack', {'ap': 'tháp', 'ăp': 'cặp', 'âp': 'tập', 'op': 'họp', 'ôp': 'hộp', 'ơp': 'lớp'}),
  _rhyme(6, 'v-ia', ['ia', 'ua', 'ưa'], 'turtle', {'ia': 'mía', 'ua': 'rùa', 'ưa': 'cửa'}),
  _rhyme(6, 'v-ien', ['iên', 'uôn', 'ươn', 'iêng', 'uông', 'ương'], 'bell', {'iên': 'kiến', 'uôn': 'buồn', 'ươn': 'vườn', 'iêng': 'tiếng', 'uông': 'chuông', 'ương': 'đường'}),
  _rhyme(6, 'v-uoi', ['uôi', 'ươi', 'iêu', 'ươu'], 'banana', {'uôi': 'chuối', 'ươi': 'bưởi', 'iêu': 'nhiều', 'ươu': 'hươu'}),
  _rhyme(6, 'v-oa', ['oa', 'oe', 'oai', 'uy'], 'rose', {'oa': 'hoa', 'oe': 'khoe', 'oai': 'xoài', 'uy': 'huy'}),
  // Chặng 7
  _v(7, 'v-tu', 'Từ chỉ người, con vật, đồ vật, cây cối', 'teddy_bear', const [
    Tip(ArtFig('girl'), 'Từ chỉ người: cô giáo, em bé, bác sĩ'), Tip(ArtFig('rabbit_face'), 'Từ chỉ con vật: con thỏ, con mèo'), Tip(ArtFig('backpack'), 'Từ chỉ đồ vật: cái cặp, cái bút'), Tip(ArtFig('sunflower'), 'Từ chỉ cây cối, hoa quả: cây tre, quả cam'),
  ], [
    (r) { final g = one(r, _groups.keys.toList()), a = one(r, _groups[g]!); return Q.pick(r, 'Từ nào chỉ $g?', a, [for (final o in _groups.keys) if (o != g) one(r, _groups[o]!)], why: '“$a” là từ chỉ $g.'); },
    (r) { final g = one(r, _groups.keys.toList()), a = one(r, _groups[g]!); return Q.pick(r, '“${cap(a)}” là từ chỉ gì?', cap(g), _groups.keys.map(cap), why: '“$a” là từ chỉ $g.'); },
    (r) { final k = [..._groups.keys]..shuffle(r), l = [..._groups[k[0]]!]..shuffle(r), a = one(r, _groups[k[1]]!); return Q.pick(r, 'Từ nào không cùng nhóm?', a, l.take(3), why: '“$a” chỉ ${k[1]}, các từ kia chỉ ${k[0]}.'); },
  ]),
  _v(7, 'v-hoatdong', 'Từ chỉ hoạt động', 'woman_running', const [
    Tip(ArtFig('woman_running'), 'Từ chỉ hoạt động cho biết ai đang làm gì: chạy'), Tip(ArtFig('woman_dancing'), 'Bạn đang múa. “Múa” là từ chỉ hoạt động'), Tip(ArtFig('cooking'), 'Mẹ nấu ăn. “Nấu” là từ chỉ hoạt động'),
  ], [
    (r) { final a = one(r, _acts); return Q.pick(r, 'Từ nào chỉ hoạt động?', a, [..._notActs]..shuffle(r), why: '“$a” là việc mình làm được.'); },
    (r) { final a = one(r, _notActs); return Q.pick(r, 'Từ nào không chỉ hoạt động?', a, [..._acts]..shuffle(r), why: '“$a” không phải là một việc làm.'); },
    (r) { const p = [('woman_running', 'chạy', ['ngủ', 'tắm', 'vẽ']), ('woman_dancing', 'múa', ['ngủ', 'đọc', 'tắm']), ('person_taking_bath', 'tắm', ['chạy', 'múa', 'vẽ']), ('woman_artist', 'vẽ', ['ngủ', 'tắm', 'bơi']), ('person_getting_haircut', 'cắt tóc', ['ngủ', 'nấu ăn', 'đọc sách'])]; final (a, w, o) = one(r, p); return Q.pick(r, 'Người trong hình đang làm gì?', w, o, fig: ArtFig(a), why: 'Người trong hình đang $w.'); },
  ]),
  _v(7, 'v-dacdiem', 'Từ chỉ màu sắc, đặc điểm', 'artist_palette', const [
    Tip(ArtFig('artist_palette'), 'Từ chỉ màu sắc: đỏ, vàng, xanh, tím'), Tip(ArtFig('lemon'), 'Từ chỉ mùi vị: chua, ngọt, cay, mặn'), Tip(ArtFig('teddy_bear'), 'Từ chỉ đặc điểm: to, nhỏ, mềm, cứng'),
  ], [_table(_features)]),
  _v(7, 'v-trainghia', 'Từ trái nghĩa', 'hot_beverage', const [
    Tip(BigFig('to – nhỏ'), 'Con voi to, con kiến nhỏ. To và nhỏ trái nghĩa nhau'), Tip(BigFig('nóng – lạnh'), 'Trà nóng, kem lạnh. Nóng và lạnh trái nghĩa nhau'),
  ], [(r) {
    final (x, y) = one(r, _opposites); final f = r.nextBool(), q = f ? x : y, a = f ? y : x;
    final w = [for (final (m, n) in _opposites) if (m != x) ...[m, n]].where((e) => !_sizes.contains(q) || !_sizes.contains(e)).toList()..shuffle(r);
    return Q.pick(r, 'Từ nào trái nghĩa với “$q”?', a, w, why: '“$q” trái nghĩa với “$a”.');
  }]),
  // Chặng 8
  _v(8, 'v-dientu', 'Chọn từ điền vào câu', 'pencil', const [Tip(ArtFig('pencil'), 'Đọc cả câu, thử từng từ vào chỗ trống, từ nào hợp nghĩa thì chọn'), Tip(BigFig('Cá … dưới nước'), 'Cá “bơi” dưới nước, không phải “bay”')],
      [_table(_fill, why: (q, a) => q.replaceFirst('…', a))]),
  _v(8, 'v-xepcau', 'Xếp từ thành câu', 'puzzle_piece', const [Tip(BigFig('Bé vẽ hoa.'), 'Từ có chữ viết hoa đứng đầu câu'), Tip(BigFig('.'), 'Từ có dấu chấm đứng cuối câu')],
      [for (final n in [3, 4, 5]) (r) { final s = one(r, _sentences.where((s) => n == 5 ? s.length >= 5 : s.length == n).toList()); return Q.order(r, 'Xếp các từ thành câu', s, why: s.join(' ')); }]),
  _v(8, 'v-hoathuong', 'Chữ hoa và chữ thường', 'blue_book', const [Tip(BigFig('A a'), 'Chữ A hoa và chữ a thường'), Tip(BigFig('B b'), 'Chữ B hoa và chữ b thường'), Tip(BigFig('G g'), 'Chữ G hoa và chữ g thường')], [
    (r) { final k = one(r, _upper.keys.toList()); return Q.pick(r, 'Chữ hoa của “$k” là chữ nào?', _upper[k]!, [..._upper.values]..shuffle(r), why: '$k thường, ${_upper[k]} hoa.'); },
    (r) { final k = one(r, _upper.keys.toList()); return Q.pick(r, 'Chữ thường của “${_upper[k]}” là chữ nào?', k, [..._upper.keys]..shuffle(r), why: '${_upper[k]} hoa, $k thường.'); },
  ]),
  _v(8, 'v-chinhta', 'Chính tả: tr/ch, s/x, l/n', 'pen', const [Tip(BigFig('tr – ch'), 'con trâu, cái trống; chơi bóng, chim hót'), Tip(BigFig('s – x'), 'hoa sen, quyển sách; xe đạp, màu xanh'), Tip(BigFig('l – n'), 'lá cây, lớp học; cái nón, trời nắng')],
      [(r) { final (p, a, w) = one(r, _spell); final full = p.replaceFirst('…', a); return Q.pick(r, 'Điền vào chỗ trống: “$p”', a, [w], say: 'Điền chữ còn thiếu: $full', why: 'Viết đúng: $full.'); },
       (r) { final (p, a, w) = one(r, _spell); final full = p.replaceFirst('…', a); return Q.pick(r, 'Cách viết nào đúng?', full, [p.replaceFirst('…', w)], why: 'Viết đúng: $full.'); }]),
  // Chặng 9
  _v(9, 'v-daucau', 'Dấu chấm, dấu chấm hỏi, viết hoa', 'speech_balloon', const [Tip(BigFig('Em đi học.'), 'Câu kể thì cuối câu đặt dấu chấm'), Tip(BigFig('Bạn tên là gì?'), 'Câu hỏi thì cuối câu đặt dấu chấm hỏi'), Tip(BigFig('Bạn Lan'), 'Đầu câu và tên người phải viết hoa')], [
    (r) { final (s, m) = one(r, _marks); return Q.fixed('Điền dấu cuối câu: “$s…”', m == '?' ? 'Dấu chấm hỏi ( ? )' : 'Dấu chấm ( . )', ['Dấu chấm ( . )', 'Dấu chấm hỏi ( ? )'], say: 'Cuối câu này đặt dấu gì? $s', why: m == '?' ? 'Đây là câu hỏi.' : 'Đây là câu kể.'); },
    (r) { final (s, m) = one(r, _marks); return Q.number('Câu “$s$m” có mấy tiếng?', _syllables(s), why: 'Đếm từng tiếng: ${_syllables(s)} tiếng.'); },
    (r) { final (n, v, c) = one(r, _capital); final l = n.toLowerCase(), d = c.toLowerCase(); return Q.pick(r, 'Câu nào viết hoa đúng?', '$c $n $v', ['$d $l $v', '$c $l $v', '$d $n $v'], why: 'Viết hoa đầu câu và tên riêng: $c $n $v'); },
  ]),
  _reading(9, 'v-doc1', 'Bé tập đọc: bài ngắn', 'dog', _stories1),
  _v(9, 'v-chaohoi', 'Nói lời hay', 'two_hearts', const [Tip(ArtFig('two_hearts'), 'Được giúp đỡ thì nói “cảm ơn”'), Tip(ArtFig('smiling_face_with_smiling_eyes'), 'Gặp người lớn thì chào, làm sai thì “xin lỗi”')], [_table(_polite)]),
  // Chặng 10
  _reading(10, 'v-doc2', 'Bé tập đọc: gia đình và bạn bè', 'house_with_garden', _stories2),
  _reading(10, 'v-doc3', 'Bé tập đọc: truyện kể', 'turtle', _stories3),
  _v(10, 'v-caudo', 'Câu đố vui', 'magic_wand', const [Tip(ArtFig('magic_wand'), 'Nghe kĩ câu đố, tìm đặc điểm nổi bật rồi đoán nhé')], [_table(_riddles)]),
  ..._more, ..._book,
];
