part of 'viet.dart';

/// Bài bổ sung theo các dạng trong tài liệu ôn hè và bài tập chính tả; câu chữ tự soạn, đồng dao ca dao là văn học dân gian.

Gen _gap(List<(String, String)> l, List<String> all) => (r) {
  final (p, a) = one(r, l); final full = p.replaceFirst('…', a);
  return Q.pick(r, 'Điền vào chỗ trống: “$p”', a, all, say: 'Điền chữ còn thiếu: $full', why: 'Viết đúng: $full.');
};
Gen _rightOf(List<(String, String)> l) => (r) { final (a, b) = one(r, l); return Q.pick(r, 'Cách viết nào đúng?', a, [b], say: 'Cách viết nào đúng? $a', why: 'Viết đúng: $a.'); };
Gen _wrongOf(List<(String, String)> l) => (r) { final x = [...l]..shuffle(r); return Q.pick(r, 'Từ nào viết sai?', x[0].$2, [x[1].$1, x[2].$1, x[3].$1], why: 'Phải viết là “${x[0].$1}”.'); };

const _rdgi = [('con …ùa', 'r'), ('cái …ổ', 'r'), ('cá …án', 'r'), ('…au cải', 'r'), ('…ừng cây', 'r'), ('con …ắn', 'r'), ('hàm …ăng', 'r'), ('con …ao', 'd'), ('quả …ưa', 'd'), ('cặp …a', 'd'), ('…òng sông', 'd'), ('con …ê', 'd'), ('cánh …iều', 'd'), ('…ọn nhà', 'd'), ('đôi …ày', 'gi'), ('cô …áo', 'gi'), ('…ó thổi', 'gi'), ('tờ …ấy', 'gi'), ('cái …ường', 'gi'), ('…úp đỡ', 'gi'), ('…ờ học', 'gi')];
const _ngngh = [('…ỉ hè', 'ngh'), ('cây …ô', 'ng'), ('con …é', 'ngh'), ('…ôi nhà', 'ng'), ('củ …ệ', 'ngh'), ('…e nhạc', 'ngh'), ('cá …ừ', 'ng'), ('suy …ĩ', 'ngh'), ('con …ựa', 'ng'), ('…ã ba', 'ng'), ('…ề nghiệp', 'ngh'), ('bé …ủ', 'ng')];
const _ggh = [('…ế gỗ', 'gh'), ('nhà …a', 'g'), ('…i bài', 'gh'), ('con …à', 'g'), ('…é thăm', 'gh'), ('quả …ấc', 'g'), ('…ửi thư', 'g'), ('bàn …ế', 'gh'), ('cái …ối', 'g')];
const _ck = [('cái …éo', 'k'), ('con …iến', 'k'), ('cái …ân', 'c'), ('bánh …uốn', 'c'), ('…ể chuyện', 'k'), ('con …ua', 'c'), ('que …em', 'k'), ('…ây cối', 'c'), ('đôi …ính', 'k')];
const _tail = [('cái bàn', 'cái bàng'), ('cây bàng', 'cây bàn'), ('hoa lan', 'hoa lang'), ('làng quê', 'làn quê'), ('mặt trăng', 'mặt trăn'), ('khăn mặt', 'khăng mặt'), ('cái cân', 'cái câng'), ('vâng lời', 'vân lời'), ('hoa sen', 'hoa seng'), ('cái xẻng', 'cái xẻn'), ('con lươn', 'con lương'), ('con đường', 'con đườn'), ('cái chuông', 'cái chuôn'), ('con kiến', 'con kiếng'), ('tiếng hát', 'tiến hát'), ('yên lặng', 'iên lặng')];
const _tailT = [('bát cơm', 'bác cơm'), ('bác sĩ', 'bát sĩ'), ('mặt trời', 'mặc trời'), ('màu sắc', 'màu sắt'), ('đôi mắt', 'đôi mắc'), ('con ốc', 'con ốt'), ('quả ớt', 'quả ớc'), ('rửa mặt', 'rửa mặc'), ('nước biển', 'nướt biển'), ('xanh biếc', 'xanh biết'), ('viết bài', 'viếc bài'), ('ca hát', 'ca hác')];
const _hoinga = [('vẽ tranh', 'vẻ tranh'), ('suy nghĩ', 'suy nghỉ'), ('nghỉ hè', 'nghĩ hè'), ('sạch sẽ', 'sạch sẻ'), ('vui vẻ', 'vui vẽ'), ('cửa sổ', 'cửa sỗ'), ('quyển vở', 'quyển vỡ'), ('bác sĩ', 'bác sỉ'), ('ngủ ngon', 'ngũ ngon'), ('kể chuyện', 'kễ chuyện'), ('giúp đỡ', 'giúp đở'), ('dũng cảm', 'dủng cảm'), ('cái mũ', 'cái mủ'), ('con hổ', 'con hỗ'), ('cẩn thận', 'cẫn thận'), ('lễ phép', 'lể phép'), ('khoẻ mạnh', 'khoẽ mạnh'), ('bữa cơm', 'bửa cơm'), ('đôi đũa', 'đôi đủa'), ('nhảy dây', 'nhãy dây'), ('bãi biển', 'bải biển')];

const _halves = [
  ('Con ong', 'chăm chỉ hút mật hoa.'), ('Mặt trời', 'toả nắng chói chang.'), ('Cô giáo', 'giảng bài cho cả lớp.'), ('Chú mèo mướp', 'rình bắt chuột.'), ('Cây bưởi', 'trĩu quả trong vườn.'), ('Bác nông dân', 'gặt lúa ngoài đồng.'), ('Đàn cá', 'tung tăng bơi dưới hồ.'),
  ('Những vì sao', 'lấp lánh trong đêm.'), ('Chiếc đồng hồ', 'kêu tích tắc.'), ('Bác sĩ', 'khám bệnh cho bé.'), ('Chú công an', 'chỉ đường cho xe cộ.'), ('Con thuyền', 'căng buồm ra khơi.'), ('Chú gà trống', 'gáy vang báo sáng.'), ('Bác thợ xây', 'xây ngôi nhà mới.'),
];
const _family = [
  ('Bố của bố em gọi là gì?', 'Ông nội', ['Ông ngoại', 'Chú', 'Cậu']), ('Mẹ của bố em gọi là gì?', 'Bà nội', ['Bà ngoại', 'Cô', 'Dì']), ('Bố của mẹ em gọi là gì?', 'Ông ngoại', ['Ông nội', 'Chú', 'Cậu']), ('Mẹ của mẹ em gọi là gì?', 'Bà ngoại', ['Bà nội', 'Cô', 'Dì']),
  ('Em trai của bố gọi là gì?', 'Chú', ['Cậu', 'Ông nội', 'Dì']), ('Em gái của bố gọi là gì?', 'Cô', ['Dì', 'Bà nội', 'Cậu']), ('Em trai của mẹ gọi là gì?', 'Cậu', ['Chú', 'Ông ngoại', 'Cô']), ('Em gái của mẹ gọi là gì?', 'Dì', ['Cô', 'Bà ngoại', 'Chú']),
  ('Bạn gái sinh trước em, cùng bố mẹ với em, em gọi là gì?', 'Chị', ['Em', 'Cô', 'Dì']), ('Bạn trai sinh trước em, cùng bố mẹ với em, em gọi là gì?', 'Anh', ['Em', 'Chú', 'Cậu']),
  ('Khi mẹ nấu cơm, em nên làm gì?', 'Giúp mẹ nhặt rau', ['Đòi mẹ bế', 'Bày đồ chơi ra bếp', 'Chê cơm']), ('Từ nào chỉ tình cảm trong gia đình?', 'yêu thương', ['chạy nhảy', 'xanh biếc', 'quyển vở']),
];
const _seasons = [
  ('Tết Nguyên đán vào mùa nào?', 'Mùa xuân', ['Mùa hè', 'Mùa thu', 'Mùa đông']), ('Mùa nào nóng nhất?', 'Mùa hè', ['Mùa xuân', 'Mùa thu', 'Mùa đông']), ('Mùa nào lạnh nhất?', 'Mùa đông', ['Mùa xuân', 'Mùa hè', 'Mùa thu']), ('Bé rước đèn Trung thu vào mùa nào?', 'Mùa thu', ['Mùa xuân', 'Mùa hè', 'Mùa đông']),
  ('Hoa phượng nở đỏ, ve kêu râm ran vào mùa nào?', 'Mùa hè', ['Mùa xuân', 'Mùa thu', 'Mùa đông']), ('Hoa đào, hoa mai nở vào mùa nào?', 'Mùa xuân', ['Mùa hè', 'Mùa thu', 'Mùa đông']), ('Sau mùa xuân là mùa nào?', 'Mùa hè', ['Mùa thu', 'Mùa đông']), ('Sau mùa hè là mùa nào?', 'Mùa thu', ['Mùa xuân', 'Mùa đông']), ('Sau mùa thu là mùa nào?', 'Mùa đông', ['Mùa xuân', 'Mùa hè']),
  ('Trời lạnh, em mặc gì?', 'Áo ấm', ['Áo cộc tay', 'Quần đùi', 'Áo mưa']), ('Đi dưới trời nắng, em nên làm gì?', 'Đội mũ', ['Mặc áo mưa', 'Quàng khăn len', 'Bật đèn']), ('Từ nào tả trời mùa hè?', 'nóng nực', ['lạnh giá', 'rét buốt', 'se lạnh']),
];
const _animals = [
  ('Con gì kêu “quạc quạc”?', 'Con vịt', ['Con mèo', 'Con lợn', 'Con ếch']), ('Con gì kêu “gâu gâu”?', 'Con chó', ['Con mèo', 'Con gà', 'Con bò']), ('Con gì kêu “ụt ịt”?', 'Con lợn', ['Con vịt', 'Con ong', 'Con chó']), ('Con gì kêu “ộp ộp”?', 'Con ếch', ['Con chim', 'Con dê', 'Con gà']), ('Con gì kêu “chiếp chiếp”?', 'Con gà con', ['Con trâu', 'Con chó', 'Con lợn']),
  ('Con gì cho em sữa để uống?', 'Con bò', ['Con gà', 'Con cá', 'Con thỏ']), ('Con gì giúp bác nông dân kéo cày?', 'Con trâu', ['Con mèo', 'Con vịt', 'Con khỉ']), ('Con gì đẻ trứng?', 'Con gà', ['Con chó', 'Con bò', 'Con mèo']), ('Con vật nào không có chân?', 'Con rắn', ['Con mèo', 'Con gà', 'Con kiến']), ('Con vật nào có 2 chân?', 'Con vịt', ['Con chó', 'Con rùa', 'Con cá']),
  ('Con gì hay leo trèo và thích ăn chuối?', 'Con khỉ', ['Con cá', 'Con vịt', 'Con rùa']), ('Con gì có cánh nhiều màu, bay quanh hoa?', 'Con bướm', ['Con rắn', 'Con chuột', 'Con thỏ']),
];
const _riddles2 = [
  ('Cái gì treo trên tường, bé soi để chải tóc?', 'Cái gương', ['Cái đồng hồ', 'Bức tranh', 'Cái quạt']), ('Cái gì mềm mại, giúp bé lau mặt mỗi sáng?', 'Cái khăn', ['Cái bàn chải', 'Cái thước', 'Cái bát']), ('Cái gì có lông nhỏ, giúp răng bé trắng sạch?', 'Bàn chải đánh răng', ['Cái lược', 'Cái chổi', 'Cái khăn']),
  ('Cái gì bật lên là sáng cả nhà?', 'Cái đèn', ['Cái quạt', 'Cái ghế', 'Cái tủ']), ('Cái gì thẳng băng, có vạch số, giúp bé kẻ đường thẳng?', 'Cái thước', ['Cái bút', 'Cục tẩy', 'Quyển vở']), ('Cái gì có cánh mà không bay, quay tít cho gió mát?', 'Cái quạt', ['Con chim', 'Cái đèn', 'Cái ô']),
  ('Cây gì thân chia đốt, ruột ngọt lịm, bé thích nhai?', 'Cây mía', ['Cây tre', 'Cây bàng', 'Cây cau']), ('Cây gì thân chia đốt, rỗng ruột, làm nên đôi đũa?', 'Cây tre', ['Cây mía', 'Cây chuối', 'Cây dừa']), ('Quả gì vỏ xanh ruột đỏ, hạt đen, ăn mát mùa hè?', 'Quả dưa hấu', ['Quả chuối', 'Quả chanh', 'Quả ổi']),
  ('Người nào dạy em đọc, dạy em viết ở trường?', 'Cô giáo', ['Bác sĩ', 'Chú công an', 'Bác thợ xây']), ('Người nào chữa bệnh cho mọi người?', 'Bác sĩ', ['Cô giáo', 'Ca sĩ', 'Bác nông dân']), ('Người nào trồng ra hạt gạo?', 'Bác nông dân', ['Bác sĩ', 'Phi công', 'Hoạ sĩ']),
];
const _abc = ['a', 'ă', 'â', 'b', 'c', 'd', 'đ', 'e', 'ê', 'g', 'h', 'i', 'k', 'l', 'm', 'n', 'o', 'ô', 'ơ', 'p', 'q', 'r', 's', 't', 'u', 'ư', 'v', 'x', 'y'];
const _kinds = ['Giới thiệu: Ai là gì?', 'Hoạt động: Ai làm gì?', 'Đặc điểm: Ai thế nào?'];
const _kindOf = [
  ('Mẹ em là bác sĩ.', 0), ('Lan là bạn thân của em.', 0), ('Bố em là thợ xây.', 0), ('Đây là trường của em.', 0), ('Hà Nội là thủ đô nước ta.', 0), ('Mèo mướp là bạn của bé.', 0),
  ('Bé đang vẽ tranh.', 1), ('Ông tưới cây trong vườn.', 1), ('Các bạn đá bóng ngoài sân.', 1), ('Chị quét nhà.', 1), ('Chú chó đuổi theo quả bóng.', 1), ('Mẹ đọc truyện cho em nghe.', 1),
  ('Tóc mẹ rất dài.', 2), ('Bông hoa hồng thơm ngát.', 2), ('Chú voi to lớn.', 2), ('Bầu trời trong xanh.', 2), ('Bạn Nam chăm chỉ.', 2), ('Cái bánh này ngọt lắm.', 2),
];
const _asks = [
  ('“Buổi sáng, Lan tưới hoa.” Lan tưới hoa khi nào?', 'Buổi sáng', ['Lan', 'Tưới hoa', 'Buổi tối']), ('“Các bạn chơi ở sân trường.” Các bạn chơi ở đâu?', 'Ở sân trường', ['Các bạn', 'Ở nhà', 'Buổi chiều']), ('“Bố đưa em đến lớp.” Ai đưa em đến lớp?', 'Bố', ['Em', 'Lớp', 'Mẹ']), ('“Mùa hè, cả nhà đi biển.” Cả nhà đi biển khi nào?', 'Mùa hè', ['Cả nhà', 'Đi biển', 'Mùa đông']),
  ('“Chim làm tổ trên cây.” Chim làm tổ ở đâu?', 'Trên cây', ['Chim', 'Làm tổ', 'Dưới đất']), ('“Cô giáo khen Minh.” Ai được khen?', 'Minh', ['Cô giáo', 'Lan', 'Mẹ']), ('“Bé rửa tay bằng xà phòng.” Bé rửa tay bằng gì?', 'Bằng xà phòng', ['Bé', 'Bằng khăn', 'Rửa tay']), ('“Nam nghỉ học vì bị ốm.” Vì sao Nam nghỉ học?', 'Vì bị ốm', ['Vì trời mưa', 'Nam', 'Nghỉ học']),
  ('“Tối nay, bà kể chuyện.” Bà làm gì?', 'Kể chuyện', ['Tối nay', 'Bà', 'Nấu cơm']), ('“Con cá vàng bơi trong bể.” Con cá ở đâu?', 'Trong bể', ['Con cá', 'Dưới sông', 'Bơi']),
];
const _comma = [
  ('Em thích táo, cam và xoài.', ['Em, thích táo cam và xoài.', 'Em thích, táo cam và xoài.']), ('Mẹ mua rau, thịt và trứng.', ['Mẹ, mua rau thịt và trứng.', 'Mẹ mua, rau thịt và trứng.']), ('Buổi sáng, em đi học.', ['Buổi, sáng em đi học.', 'Buổi sáng em, đi học.']), ('Lan, Hà và Mai chơi nhảy dây.', ['Lan Hà và Mai, chơi nhảy dây.', 'Lan Hà, và Mai chơi nhảy dây.']),
  ('Trong vườn, hoa nở rất đẹp.', ['Trong, vườn hoa nở rất đẹp.', 'Trong vườn hoa nở, rất đẹp.']), ('Bé quét nhà, rửa bát giúp mẹ.', ['Bé, quét nhà rửa bát giúp mẹ.', 'Bé quét, nhà rửa bát giúp mẹ.']), ('Bút, thước và vở ở trong cặp.', ['Bút thước và vở, ở trong cặp.', 'Bút thước, và vở ở trong cặp.']), ('Chủ nhật, cả nhà đi chơi.', ['Chủ, nhật cả nhà đi chơi.', 'Chủ nhật cả, nhà đi chơi.']),
];

const _folk = <_Story>[
  ('Bà còng đi chợ', 'Bà còng đi chợ trời mưa\nCái tôm cái tép đi đưa bà còng\nĐưa bà qua quãng đường cong\nĐưa bà về tận ngõ trong nhà bà\nTiền bà trong túi rơi ra\nTép tôm nhặt được trả bà mua rau.', [
    ('Bà còng đi chợ khi nào?', 'Khi trời mưa', ['Khi trời nắng', 'Khi trời tối', 'Khi có bão']), ('Ai đưa bà còng đi chợ?', 'Tôm và tép', ['Cua và cá', 'Mèo và chó', 'Các bạn nhỏ']), ('Cái gì rơi ra từ túi của bà?', 'Tiền', ['Kẹo', 'Khăn', 'Rau']), ('Nhặt được tiền, tép tôm làm gì?', 'Trả lại cho bà', ['Giấu đi', 'Mua kẹo', 'Vứt đi'])]),
  ('Con mèo mà trèo cây cau', 'Con mèo mà trèo cây cau\nHỏi thăm chú chuột đi đâu vắng nhà\nChú chuột đi chợ đường xa\nMua mắm mua muối giỗ cha con mèo.', [
    ('Con mèo trèo cây gì?', 'Cây cau', ['Cây dừa', 'Cây bàng', 'Cây tre']), ('Mèo hỏi thăm ai?', 'Chú chuột', ['Chú chó', 'Chú gà', 'Chú vịt']), ('Chú chuột đi đâu?', 'Đi chợ', ['Đi học', 'Đi chơi', 'Đi ngủ']), ('Chuột mua gì?', 'Mắm và muối', ['Cá và thịt', 'Bánh và kẹo', 'Rau và quả'])]),
  ('Công cha nghĩa mẹ', 'Công cha như núi Thái Sơn\nNghĩa mẹ như nước trong nguồn chảy ra\nMột lòng thờ mẹ kính cha\nCho tròn chữ hiếu mới là đạo con.', [
    ('Công cha được ví với gì?', 'Núi Thái Sơn', ['Nước trong nguồn', 'Biển rộng', 'Mặt trời']), ('Nghĩa mẹ được ví với gì?', 'Nước trong nguồn', ['Núi Thái Sơn', 'Ngọn gió', 'Đám mây']), ('Bài ca dao nói về ai?', 'Cha mẹ', ['Thầy cô', 'Bạn bè', 'Ông bà']), ('Bài ca dao khuyên em điều gì?', 'Hiếu thảo với cha mẹ', ['Chăm tập thể dục', 'Đi ngủ sớm', 'Giữ vở sạch'])]),
  ('Cày đồng', 'Cày đồng đang buổi ban trưa\nMồ hôi thánh thót như mưa ruộng cày\nAi ơi bưng bát cơm đầy\nDẻo thơm một hạt, đắng cay muôn phần.', [
    ('Bác nông dân cày đồng vào lúc nào?', 'Buổi trưa', ['Buổi sáng', 'Buổi tối', 'Ban đêm']), ('Mồ hôi rơi được ví với gì?', 'Như mưa', ['Như suối', 'Như sương', 'Như sao']), ('Công việc của bác nông dân thế nào?', 'Rất vất vả', ['Rất nhàn', 'Rất dễ', 'Rất nhanh']), ('Khi ăn cơm, em nhớ điều gì?', 'Biết ơn người làm ra hạt gạo', ['Để thừa cơm', 'Ăn thật nhanh', 'Vừa ăn vừa chơi'])]),
];
const _stories4 = <_Story>[
  ('Chiếc răng lung lay', 'Răng của Bi lung lay. Bi sợ đau nên không dám kể với ai. Mẹ thấy Bi không ăn táo liền hỏi. Mẹ bảo răng sữa rụng thì răng mới sẽ mọc, chắc và khoẻ hơn. Sáng hôm sau, răng rụng thật. Bi soi gương và cười tươi.', [
    ('Vì sao Bi không dám kể?', 'Vì sợ đau', ['Vì quên mất', 'Vì giận mẹ', 'Vì đang chơi']), ('Mẹ thấy Bi không ăn gì?', 'Táo', ['Cơm', 'Kem', 'Cháo']), ('Răng sữa rụng thì điều gì xảy ra?', 'Răng mới sẽ mọc', ['Không có răng nữa', 'Phải nghỉ học', 'Bị ốm']), ('Cuối truyện, Bi thế nào?', 'Cười tươi', ['Khóc to', 'Giận dỗi', 'Buồn ngủ'])]),
  ('Hai chú dê con', 'Dê trắng và dê đen cùng qua một cây cầu hẹp. Dê trắng nói: “Bạn cứ đi trước nhé!”. Dê đen cảm ơn rồi đi qua. Sau đó dê trắng cũng đi qua an toàn. Hai bạn cùng ra đồng ăn cỏ non.', [
    ('Hai chú dê đi qua đâu?', 'Cây cầu hẹp', ['Con đường rộng', 'Dòng suối', 'Khu rừng']), ('Ai nhường đường?', 'Dê trắng', ['Dê đen', 'Bác trâu', 'Chú chó']), ('Dê đen làm gì trước khi đi qua?', 'Cảm ơn', ['Cãi nhau', 'Bỏ chạy', 'Ăn cỏ']), ('Câu chuyện khuyên em điều gì?', 'Biết nhường nhịn', ['Chạy thật nhanh', 'Không qua cầu', 'Ăn nhiều cỏ'])]),
  ('Giờ ra chơi', 'Trống trường vang lên. Các bạn ùa ra sân. Nhóm Lan nhảy dây dưới gốc bàng. Nhóm Nam đá cầu gần cột cờ. Hà ngồi đọc truyện trên ghế đá. Trống lại vang, cả lớp xếp hàng vào học.', [
    ('Nhóm Lan chơi gì?', 'Nhảy dây', ['Đá cầu', 'Đọc truyện', 'Trốn tìm']), ('Nhóm Nam đá cầu ở đâu?', 'Gần cột cờ', ['Dưới gốc bàng', 'Trong lớp', 'Trên ghế đá']), ('Ai đọc truyện?', 'Hà', ['Lan', 'Nam', 'Cô giáo']), ('Trống vang lần sau, cả lớp làm gì?', 'Xếp hàng vào học', ['Ra về', 'Ăn trưa', 'Nhảy dây'])]),
];
const _stories5 = <_Story>[
  ('Ngôi nhà của ốc sên', 'Ốc sên con hỏi mẹ: “Vì sao con phải cõng cái vỏ nặng thế này?”. Mẹ đáp: “Vì mình không bò nhanh để chạy trốn được”. Trời bỗng đổ mưa. Bướm ướt cánh, kiến vội tìm chỗ nấp. Ốc sên con chui vào vỏ, khô ráo và ấm áp. Từ đó, ốc sên con rất yêu ngôi nhà của mình.', [
    ('Ốc sên con hỏi mẹ về điều gì?', 'Cái vỏ nặng', ['Cơn mưa', 'Con bướm', 'Bữa ăn']), ('Trời mưa, bướm bị làm sao?', 'Ướt cánh', ['Gãy chân', 'Ngủ quên', 'Bị lạc']), ('Trời mưa, ốc sên con làm gì?', 'Chui vào vỏ', ['Bay lên cây', 'Chạy về tổ', 'Tìm chiếc lá']), ('Vì sao ốc sên con yêu cái vỏ?', 'Vì vỏ che chở cho mình', ['Vì vỏ rất nhẹ', 'Vì vỏ nhiều màu', 'Vì bướm khen đẹp'])]),
  ('Cây bút chì và cục tẩy', 'Bút chì khoe: “Tôi vẽ được mọi thứ!”. Cục tẩy im lặng. Một hôm, bút chì vẽ sai mặt trời thành hình vuông. Nó lo lắng. Cục tẩy nhẹ nhàng xoá đi để bút chì vẽ lại. Bút chì hiểu rằng ai cũng có ích. Hai bạn cùng nhau làm nên bức tranh đẹp.', [
    ('Bút chì khoe điều gì?', 'Vẽ được mọi thứ', ['Viết rất nhanh', 'Có nhiều màu', 'Dài nhất hộp']), ('Bút chì vẽ sai cái gì?', 'Mặt trời', ['Ngôi nhà', 'Con cá', 'Bông hoa']), ('Ai giúp bút chì sửa lỗi?', 'Cục tẩy', ['Cái thước', 'Quyển vở', 'Hộp màu']), ('Bút chì hiểu ra điều gì?', 'Ai cũng có ích', ['Mình giỏi nhất', 'Không nên vẽ', 'Cục tẩy lười'])]),
  ('Mưa đầu hạ', 'Chiều nay, trời oi bức. Mây đen kéo đến che kín bầu trời. Gió thổi mạnh, lá khô bay xào xạc. Rồi mưa rơi lộp độp trên mái tôn. Mưa tạnh, cầu vồng hiện ra rực rỡ. Cây cối trong vườn xanh tươi hơn hẳn.', [
    ('Trước khi mưa, trời thế nào?', 'Oi bức', ['Rét buốt', 'Mát mẻ', 'Có tuyết']), ('Từ nào tả tiếng mưa rơi?', 'lộp độp', ['xào xạc', 'rực rỡ', 'oi bức']), ('Mưa tạnh, cái gì hiện ra?', 'Cầu vồng', ['Mặt trăng', 'Mây đen', 'Ngôi sao']), ('Sau cơn mưa, cây cối thế nào?', 'Xanh tươi hơn', ['Khô héo', 'Rụng hết lá', 'Bị đổ'])]),
];

final _more = <Lesson>[
  _rhyme(6, 'v-oan', ['oan', 'oang', 'oanh'], 'boy', {'oan': 'ngoan', 'oang': 'hoàng', 'oanh': 'khoanh'}),
  _rhyme(6, 'v-uan', ['uân', 'uyên', 'uyêt'], 'cherry_blossom', {'uân': 'xuân', 'uyên': 'thuyền', 'uyêt': 'tuyết'}),
  _v(7, 'v-giadinh', 'Gia đình em', 'house_with_garden', const [Tip(ArtFig('man'), 'Bố mẹ của bố là ông nội, bà nội. Em trai của bố là chú, em gái của bố là cô'), Tip(ArtFig('woman'), 'Bố mẹ của mẹ là ông ngoại, bà ngoại. Em trai của mẹ là cậu, em gái của mẹ là dì')], [_table(_family)]),
  _v(7, 'v-loaivat', 'Thế giới loài vật', 'tiger', const [Tip(ArtFig('duck'), 'Vịt kêu quạc quạc, có 2 chân, đẻ trứng'), Tip(ArtFig('dog'), 'Chó kêu gâu gâu, có 4 chân, giữ nhà')], [_table(_animals)]),
  _v(7, 'v-bonmua', 'Bốn mùa', 'sun_behind_cloud', const [Tip(ArtFig('cherry_blossom'), 'Mùa xuân ấm áp, hoa đào nở, có Tết'), Tip(ArtFig('sun'), 'Mùa hè nóng nực, hoa phượng đỏ, em được nghỉ hè'), Tip(ArtFig('moon_cake'), 'Mùa thu mát mẻ, có Tết Trung thu'), Tip(BigFig('mùa đông'), 'Mùa đông lạnh, em mặc áo ấm')], [_table(_seasons)]),
  _v(8, 'v-ngngh', 'Chính tả: ng/ngh, g/gh, c/k', 'horse', const [Tip(BigFig('nghỉ – ngủ'), 'Trước e, ê, i viết ngh, gh, k. Các chữ còn lại viết ng, g, c', say: 'Trước e, ê, i viết ngờ kép, gờ kép và ca')], [_gap(_ngngh, ['ng', 'ngh']), _gap(_ggh, ['g', 'gh']), _gap(_ck, ['c', 'k'])]),
  _v(8, 'v-rdgi', 'Chính tả: r, d, gi', 'turtle', const [Tip(BigFig('r'), 'con rùa, rau cải, hàm răng'), Tip(BigFig('d'), 'con dê, quả dưa, dòng sông'), Tip(BigFig('gi'), 'cô giáo, đôi giày, gió thổi')], [_gap(_rdgi, ['r', 'd', 'gi'])]),
  _v(8, 'v-noicau', 'Nối hai phần thành câu', 'two_hearts', const [Tip(ArtFig('honeybee'), 'Con ong – chăm chỉ hút mật hoa. Ghép lại thành câu đúng nghĩa')], [
    (r) { final l = [..._halves]..shuffle(r); final (a, b) = l[0]; return Q.pick(r, '$a …', b, [for (final x in l.skip(1)) x.$2], say: 'Chọn phần sau cho đúng: $a', why: '$a $b'); },
    (r) { final l = [..._halves]..shuffle(r); final (a, b) = l[0]; return Q.pick(r, '… $b', a, [for (final x in l.skip(1)) x.$1], say: 'Chọn phần đầu cho đúng: $b', why: '$a $b'); },
  ]),
  _v(9, 'v-cuoivan', 'Chính tả: n/ng, t/c cuối vần', 'bell', const [Tip(BigFig('bàn – bàng'), 'Cái bàn có n. Cây bàng có ng'), Tip(BigFig('bát – bác'), 'Bát cơm có t. Bác sĩ có c')], [_rightOf(_tail), _rightOf(_tailT), _wrongOf([..._tail, ..._tailT])]),
  _v(9, 'v-hoinga', 'Chính tả: dấu hỏi, dấu ngã', 'artist', const [Tip(BigFig('vẽ – vẻ'), 'Vẽ tranh có dấu ngã. Vui vẻ có dấu hỏi'), Tip(BigFig('nghỉ – nghĩ'), 'Nghỉ hè có dấu hỏi. Suy nghĩ có dấu ngã')], [_rightOf(_hoinga), _wrongOf(_hoinga)]),
  _v(9, 'v-hoidap', 'Ai? Ở đâu? Khi nào?', 'ear', const [Tip(BigFig('Ai?'), 'Hỏi “ai” thì tìm người hoặc con vật'), Tip(BigFig('Ở đâu?'), 'Hỏi “ở đâu” thì tìm nơi chốn'), Tip(BigFig('Khi nào?'), 'Hỏi “khi nào” thì tìm thời gian')], [_table(_asks)]),
  _reading(10, 'v-dongdao', 'Đồng dao, ca dao', 'musical_notes', _folk),
  _reading(10, 'v-doc4', 'Bé tập đọc: chuyện ở nhà, ở trường', 'books', _stories4),
  _v(10, 'v-caudo2', 'Câu đố đồ vật, cây quả, nghề nghiệp', 'wrapped_gift', const [Tip(ArtFig('wrapped_gift'), 'Tìm từ quan trọng trong câu đố: nó dùng để làm gì, hình dáng ra sao')], [_table(_riddles2)]),
  // Chặng 11: làm quen lớp 2
  _v(11, 'v-bangchu', 'Thứ tự bảng chữ cái', 'crayon', const [Tip(BigFig('a ă â b c d đ e ê'), 'a, ă, â, b, c, d, đ, e, ê'), Tip(BigFig('g h i k l m n'), 'g, h, i, k, l, m, n'), Tip(BigFig('o ô ơ p q r s t'), 'o, ô, ơ, p, q, r, s, t'), Tip(BigFig('u ư v x y'), 'u, ư, v, x, y')], [
    (r) { final i = r.nextInt(_abc.length - 1); return Q.pick(r, 'Chữ nào đứng ngay sau chữ “${_abc[i]}”?', _abc[i + 1], [for (var k = 0; k < _abc.length; k++) if ((k - i).abs() < 5 && k != i && k != i + 1) _abc[k]], fig: BigFig('${_abc[i]}  …'), why: '…${_abc[i]}, ${_abc[i + 1]}…'); },
    (r) { final i = rnd(r, 1, _abc.length - 2); return Q.pick(r, 'Chữ nào ở giữa “${_abc[i - 1]}” và “${_abc[i + 1]}”?', _abc[i], [for (var k = 0; k < _abc.length; k++) if ((k - i).abs() > 1 && (k - i).abs() < 6) _abc[k]], why: '${_abc[i - 1]}, ${_abc[i]}, ${_abc[i + 1]}.'); },
    (r) { const n = ['An', 'Bình', 'Cúc', 'Dũng', 'Giang', 'Hoa', 'Khánh', 'Lan', 'Mai', 'Nam', 'Phúc', 'Quân', 'Sơn', 'Tú', 'Vân']; final s = <int>{}; while (s.length < 3) { s.add(r.nextInt(n.length)); } final o = s.toList()..sort(); return Q.order(r, 'Xếp tên theo thứ tự bảng chữ cái', [for (final i in o) n[i]], join: ', ', why: 'Nhìn chữ cái đầu: ${[for (final i in o) n[i][0]].join(', ')}.'); },
  ]),
  _v(11, 'v-suvat', 'Từ chỉ sự vật', 'backpack', const [Tip(ArtFig('backpack'), 'Từ chỉ sự vật gồm từ chỉ người, con vật, đồ vật, cây cối'), Tip(BigFig('chạy, xanh'), 'Chạy chỉ hoạt động, xanh chỉ đặc điểm. Đó không phải từ chỉ sự vật')], [
    (r) { final a = one(r, one(r, _groups.values.toList())); return Q.pick(r, 'Từ nào chỉ sự vật?', a, [one(r, _acts), one(r, const ['xinh đẹp', 'xanh biếc', 'cao lớn', 'ngọt lịm']), one(r, const ['lắng nghe', 'vui vẻ', 'nhanh nhẹn'])], why: '“$a” là từ chỉ sự vật.'); },
    (r) { final a = one(r, [..._acts, 'xinh đẹp', 'xanh biếc', 'cao lớn', 'ngọt lịm']); return Q.pick(r, 'Từ nào không chỉ sự vật?', a, [for (final g in _groups.values) one(r, g)], why: '“$a” chỉ hoạt động hoặc đặc điểm.'); },
  ]),
  _v(11, 'v-kieucau', 'Ba kiểu câu', 'speech_balloon', const [Tip(BigFig('Mẹ em là bác sĩ.'), 'Câu giới thiệu: Ai là gì?'), Tip(BigFig('Bé đang vẽ.'), 'Câu nêu hoạt động: Ai làm gì?'), Tip(BigFig('Hoa rất thơm.'), 'Câu nêu đặc điểm: Ai thế nào?')],
      [(r) { final (s, k) = one(r, _kindOf); return Q.fixed('“$s” là kiểu câu nào?', _kinds[k], _kinds, why: _kinds[k]); }, (r) { final k = r.nextInt(3); String of(int k) => one(r, _kindOf.where((x) => x.$2 == k).toList()).$1; return Q.pick(r, 'Câu nào thuộc kiểu “${_kinds[k]}”', of(k), [for (var i = 0; i < 3; i++) if (i != k) of(i)], why: _kinds[k]); }]),
  _v(12, 'v-dauphay', 'Dấu phẩy', 'pencil', const [Tip(BigFig('táo, cam và xoài'), 'Dấu phẩy ngăn cách các từ cùng loại'), Tip(BigFig('Buổi sáng, em đi học.'), 'Dấu phẩy đứng sau phần chỉ thời gian, nơi chốn ở đầu câu')], [(r) { final (a, w) = one(r, _comma); return Q.pick(r, 'Câu nào đặt dấu phẩy đúng?', a, w, why: a); }]),
  _reading(12, 'v-doc5', 'Bé tập đọc: truyện dài hơn', 'snail', _stories5),
];
