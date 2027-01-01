part of 'viet.dart';

/// Bài bổ sung theo các dạng trong sách ôn hè lớp 1 lên 2 và lớp 2 lên 3; câu chữ, bài đọc tự soạn. Ca dao, đồng dao, tục ngữ là văn học dân gian.

const _tools = [
  ('Em dùng gì để viết chữ vào vở?', 'Bút', ['Thước', 'Tẩy', 'Kéo']), ('Em dùng gì để kẻ đường thẳng?', 'Thước kẻ', ['Bút màu', 'Tẩy', 'Hồ dán']), ('Em dùng gì để xoá nét bút chì viết sai?', 'Cục tẩy', ['Thước kẻ', 'Kéo', 'Cặp sách']),
  ('Em dùng gì để tô màu bức tranh?', 'Bút màu', ['Thước kẻ', 'Cục tẩy', 'Hộp bút']), ('Em dùng gì để cắt giấy thủ công?', 'Kéo', ['Bút chì', 'Cục tẩy', 'Thước kẻ']), ('Em đựng sách vở trong cái gì?', 'Cặp sách', ['Hộp bút', 'Cái bát', 'Cái giỏ cá']),
  ('Cô giáo viết phấn lên đâu?', 'Lên bảng', ['Lên bàn', 'Lên cửa', 'Lên ghế']), ('Cái gì báo giờ ra chơi bằng tiếng “tùng tùng”?', 'Cái trống', ['Cái bảng', 'Cái bàn', 'Cái quạt']), ('Nơi nào trong trường có nhiều sách để mượn?', 'Thư viện', ['Sân trường', 'Nhà xe', 'Nhà bếp']),
  ('Từ nào chỉ đồ dùng học tập?', 'quyển vở', ['cái nồi', 'cái gối', 'đôi đũa']), ('Từ nào không chỉ đồ dùng học tập?', 'cái chảo', ['bút chì', 'thước kẻ', 'quyển sách']), ('Muốn sách vở luôn đẹp, em nên làm gì?', 'Bọc sách và giữ sạch', ['Vẽ bậy lên sách', 'Gập góc trang', 'Để sách dưới đất']),
];
const _jobs = [
  ('Ai dạy học sinh?', 'Giáo viên', ['Bác sĩ', 'Đầu bếp', 'Thợ may']), ('Ai khám bệnh cho mọi người?', 'Bác sĩ', ['Ca sĩ', 'Hoạ sĩ', 'Phi công']), ('Ai lái máy bay?', 'Phi công', ['Thuỷ thủ', 'Tài xế', 'Thợ điện']), ('Ai chữa cháy, cứu người trong đám cháy?', 'Lính cứu hoả', ['Thợ xây', 'Nông dân', 'Hoạ sĩ']),
  ('Ai may quần áo?', 'Thợ may', ['Thợ xây', 'Thợ điện', 'Thợ mộc']), ('Ai làm bàn ghế, giường tủ bằng gỗ?', 'Thợ mộc', ['Thợ may', 'Ca sĩ', 'Ngư dân']), ('Ai cấy lúa, trồng rau?', 'Nông dân', ['Phi công', 'Diễn viên', 'Bác sĩ']), ('Ai đánh bắt cá ngoài biển?', 'Ngư dân', ['Nông dân', 'Giáo viên', 'Thợ mộc']),
  ('Ai vẽ nên những bức tranh đẹp?', 'Hoạ sĩ', ['Ca sĩ', 'Nha sĩ', 'Bác sĩ']), ('Ai chữa răng cho em?', 'Nha sĩ', ['Hoạ sĩ', 'Ca sĩ', 'Nhạc sĩ']), ('Ai quét dọn đường phố sạch đẹp?', 'Cô lao công', ['Cô ca sĩ', 'Cô thợ may', 'Cô giáo']), ('Ai đưa thư, đưa hàng đến từng nhà?', 'Người giao hàng', ['Người nông dân', 'Đầu bếp', 'Thợ xây']),
  ('Ai chỉ đường, giữ trật tự cho xe cộ?', 'Cảnh sát giao thông', ['Lính cứu hoả', 'Thợ điện', 'Phi công']), ('Ai nấu món ăn trong nhà hàng?', 'Đầu bếp', ['Thợ mộc', 'Nha sĩ', 'Tài xế']),
];
const _dos = ['Nhường ghế cho cụ già trên xe buýt', 'Bỏ rác vào thùng', 'Đánh răng mỗi tối', 'Đi bộ trên vỉa hè', 'Xếp hàng khi mua đồ', 'Giúp bạn bị ngã đứng dậy', 'Đội mũ bảo hiểm khi đi xe máy', 'Rửa tay trước khi ăn', 'Chia đồ chơi với em', 'Tắt đèn khi ra khỏi phòng', 'Tưới cây ở vườn trường', 'Ngồi học thẳng lưng', 'Khoá vòi nước khi dùng xong', 'Xin phép trước khi mượn đồ'];
const _donts = ['Vứt rác ra đường', 'Bẻ cành, hái hoa ở công viên', 'Chơi đùa dưới lòng đường', 'Trêu chọc bạn mới', 'Vẽ bậy lên tường lớp', 'Nghịch ổ cắm điện', 'Chen lấn khi lên xe', 'Nằm đọc sách trong bóng tối', 'Giành đồ chơi của em', 'Nói dối bố mẹ', 'Để nước chảy tràn bồn', 'Mở cửa cho người lạ', 'Ăn quà chưa rửa sạch', 'Ném đá vào chim'];
const _match = [
  ('Mặt trời', 'toả nắng.'), ('Gió', 'thổi vi vu.'), ('Mây', 'trôi trên trời.'), ('Mưa', 'rơi lộp độp.'), ('Chim', 'hót líu lo.'), ('Hoa', 'toả hương thơm.'), ('Suối', 'chảy róc rách.'), ('Sấm', 'nổ ầm ầm.'), ('Lúa', 'chín vàng ngoài đồng.'), ('Ve', 'kêu râm ran.'), ('Đồng hồ', 'chạy tích tắc.'), ('Sao', 'lấp lánh trong đêm.'), ('Tàu hoả', 'chạy xình xịch.'),
];
const _like = [
  ('Chậm như …', 'rùa', ['ngựa', 'gió', 'sóc']), ('Nhanh như …', 'sóc', ['rùa', 'ốc sên', 'đá']), ('Khoẻ như …', 'voi', ['kiến', 'muỗi', 'gà con']), ('Trắng như …', 'tuyết', ['than', 'mực', 'đất']), ('Đen như …', 'than', ['tuyết', 'sữa', 'bông']),
  ('Đỏ như …', 'son', ['than', 'tuyết', 'lá']), ('Ngọt như …', 'mật', ['ớt', 'muối', 'chanh']), ('Cay như …', 'ớt', ['kẹo', 'mật', 'cơm']), ('Hôi như …', 'cú', ['hoa', 'bánh', 'mật']), ('Cao như …', 'núi', ['cỏ', 'kiến', 'bàn']),
  ('Nhẹ như …', 'bông', ['đá', 'sắt', 'voi']), ('Nặng như …', 'chì', ['bông', 'lá', 'giấy']), ('Tròn như …', 'quả bóng', ['cái thước', 'viên gạch', 'cái bút']), ('Lạnh như …', 'băng', ['lửa', 'nắng', 'than hồng']),
];
const _reply = [
  ('Bạn nói: “Tớ xin lỗi, tớ lỡ làm đổ nước vào vở cậu.” Em đáp:', 'Không sao đâu, lần sau cậu cẩn thận nhé!', ['Tớ ghét cậu!', 'Cảm ơn cậu nhiều!', 'Tạm biệt cậu!']), ('Cô khen: “Em viết chữ đẹp quá!” Em đáp:', 'Em cảm ơn cô ạ!', ['Em xin lỗi cô ạ!', 'Em biết rồi!', 'Cô nói to lên!']),
  ('Bạn bảo: “Tớ không cho cậu mượn truyện được, tớ đang đọc dở.” Em đáp:', 'Ừ, khi nào cậu đọc xong cho tớ mượn nhé!', ['Cậu thật là xấu!', 'Đưa ngay cho tớ!', 'Tớ không chơi với cậu nữa!']), ('Mẹ nói: “Chúc con thi tốt nhé!” Em đáp:', 'Con cảm ơn mẹ, con sẽ cố gắng ạ!', ['Con xin lỗi mẹ!', 'Mẹ đi đi!', 'Con không thích!']),
  ('Có người gọi điện hỏi bố, nhưng bố đi vắng. Em nói:', 'Dạ, bố cháu đi vắng, bác nhắn gì không ạ?', ['Không có nhà!', 'Bác là ai, gọi làm gì?', 'Rồi cúp máy luôn.']), ('Bạn em bị lạc mất chú mèo. Em nói:', 'Cậu đừng buồn, tớ sẽ tìm giúp cậu!', ['Mất thì thôi!', 'Chúc mừng cậu!', 'Tại cậu cả đấy!']),
  ('Em muốn nhờ chị lấy giúp quyển sách trên cao. Em nói:', 'Chị ơi, chị lấy giúp em quyển sách với ạ!', ['Lấy sách ngay!', 'Sao chị không lấy?', 'Em không cần chị!']), ('Bà nói: “Bà cho cháu quả cam này.” Em đáp:', 'Cháu cảm ơn bà ạ!', ['Cháu không ăn cam!', 'Bà đưa quả to hơn đi!', 'Cháu xin lỗi bà!']),
  ('Bạn mới chuyển đến lớp. Em nói:', 'Chào bạn, mình làm quen nhé!', ['Bạn đi chỗ khác đi!', 'Mình không biết bạn!', 'Tạm biệt bạn!']), ('Em lỡ đến lớp muộn. Em nói:', 'Em xin lỗi cô, em đến muộn ạ!', ['Em vào đây!', 'Cô mở cửa đi!', 'Em cảm ơn cô ạ!']),
];
const _hard = [('ngoằn ngoèo', 'ngoằn nghoèo'), ('loay hoay', 'loai hoai'), ('tóc xoăn', 'tóc xoăng'), ('dấu ngoặc', 'dấu ngoặt'), ('thức khuya', 'thức khuia'), ('hoa huệ', 'hoa hệu'), ('khuây khoả', 'khây khoả'), ('ngoe nguẩy', 'ngoe ngẩy'), ('thoăn thoắt', 'thoăng thoắt'), ('ngọ nguậy', 'ngọ ngậy'), ('luýnh quýnh', 'lýnh quýnh'), ('chim khướu', 'chim khứu'), ('con hươu', 'con hưu'), ('điện thoại', 'điện thọi'), ('huýt sáo', 'hít sáo'), ('khoẻ khoắn', 'khẻ khoắn'), ('cái xoong', 'cái xong')];

const _folk2 = <_Story>[
  ('Trâu ơi ta bảo trâu này', 'Trâu ơi ta bảo trâu này\nTrâu ra ngoài ruộng trâu cày với ta\nCấy cày vốn nghiệp nông gia\nTa đây trâu đấy ai mà quản công\nBao giờ cây lúa còn bông\nThì còn ngọn cỏ ngoài đồng trâu ăn.', [
    ('Người nông dân nói chuyện với ai?', 'Con trâu', ['Con bò', 'Cây lúa', 'Bạn bè']), ('Trâu ra ruộng để làm gì?', 'Để cày', ['Để ngủ', 'Để tắm', 'Để chơi']), ('Trâu ăn gì ngoài đồng?', 'Ngọn cỏ', ['Bông hoa', 'Hạt gạo', 'Quả cam']), ('Người nông dân coi trâu như thế nào?', 'Như người bạn', ['Như kẻ thù', 'Như đồ chơi', 'Như người lạ'])]),
  ('Chim ri là dì sáo sậu', 'Chim ri là dì sáo sậu\nSáo sậu là cậu sáo đen\nSáo đen là em tu hú\nTu hú là chú bồ các\nBồ các là bác chim ri.', [
    ('Chim ri là gì của sáo sậu?', 'Là dì', ['Là cậu', 'Là em', 'Là bác']), ('Sáo sậu là gì của sáo đen?', 'Là cậu', ['Là dì', 'Là chú', 'Là em']), ('Con chim nào là chú bồ các?', 'Tu hú', ['Sáo đen', 'Chim ri', 'Sáo sậu']), ('Bài đồng dao kể về gì?', 'Họ hàng nhà chim', ['Họ hàng nhà cá', 'Các loài hoa', 'Các món ăn'])]),
  ('Trong đầm gì đẹp bằng sen', 'Trong đầm gì đẹp bằng sen\nLá xanh bông trắng lại chen nhị vàng\nNhị vàng bông trắng lá xanh\nGần bùn mà chẳng hôi tanh mùi bùn.', [
    ('Bài ca dao tả hoa gì?', 'Hoa sen', ['Hoa hồng', 'Hoa cúc', 'Hoa đào']), ('Hoa sen mọc ở đâu?', 'Trong đầm', ['Trên núi', 'Trên cây cao', 'Trong chậu cát']), ('Nhị hoa sen màu gì?', 'Màu vàng', ['Màu xanh', 'Màu tím', 'Màu đen']), ('Hoa sen gần bùn nhưng thế nào?', 'Không hôi mùi bùn', ['Rất hôi', 'Bị héo', 'Không nở được'])]),
];
const _stories6 = <_Story>[
  ('Sóc nhỏ nhường quả', 'Sóc Nâu nhặt được một quả thông to. Nó định ăn ngay. Bỗng Sóc thấy bác Nhím già đang tìm thức ăn mà giỏ vẫn trống. Sóc liền đưa quả thông cho bác. Bác Nhím cảm động, tặng lại Sóc một chiếc khăn lá thật ấm.', [
    ('Sóc Nâu nhặt được gì?', 'Quả thông', ['Hạt dẻ', 'Cái khăn', 'Cái giỏ']), ('Vì sao Sóc đưa quả thông cho bác Nhím?', 'Vì giỏ của bác trống', ['Vì quả bị hỏng', 'Vì Sóc no rồi', 'Vì bác đòi']), ('Bác Nhím tặng Sóc cái gì?', 'Chiếc khăn lá', ['Quả thông', 'Chiếc giỏ', 'Cái mũ']), ('Sóc Nâu là bạn nhỏ thế nào?', 'Biết chia sẻ', ['Tham ăn', 'Hay quên', 'Nhút nhát'])]),
  ('Chữ của Hà', 'Chữ của Hà còn xiêu vẹo. Hà xin mẹ mua bút mới. Mẹ bảo bút đẹp chưa làm chữ đẹp được. Từ hôm đó, tối nào Hà cũng ngồi ngay ngắn và viết chậm từng nét. Một tháng sau, cô giáo khen vở của Hà sạch và đẹp.', [
    ('Lúc đầu chữ của Hà thế nào?', 'Xiêu vẹo', ['Rất đẹp', 'Rất to', 'Ngay ngắn']), ('Hà xin mẹ mua gì?', 'Bút mới', ['Vở mới', 'Cặp mới', 'Bàn mới']), ('Tối nào Hà cũng làm gì?', 'Viết chậm từng nét', ['Xem ti vi', 'Đi ngủ sớm', 'Gọt bút chì']), ('Nhờ đâu chữ Hà đẹp hơn?', 'Nhờ chăm luyện tập', ['Nhờ bút mới', 'Nhờ bạn viết hộ', 'Nhờ giấy đẹp'])]),
  ('Chú hươu cao cổ', 'Hươu cao cổ là con vật cao nhất trên cạn. Cổ dài giúp hươu ăn được lá trên ngọn cây. Lông hươu vàng có những đốm nâu. Hươu ngủ rất ít, có khi ngủ đứng. Hươu hiền lành và thích sống thành đàn.', [
    ('Cổ dài giúp hươu làm gì?', 'Ăn lá trên ngọn cây', ['Bơi thật nhanh', 'Bắt cá', 'Đào hang']), ('Lông hươu thế nào?', 'Vàng có đốm nâu', ['Đen trắng', 'Trắng muốt', 'Xanh biếc']), ('Hươu ngủ thế nào?', 'Ngủ rất ít', ['Ngủ cả ngày', 'Không bao giờ ngủ', 'Ngủ dưới nước']), ('Hươu thích sống thế nào?', 'Sống thành đàn', ['Sống một mình', 'Sống trên cây', 'Sống dưới biển'])]),
];

/// Tên riêng: cách viết đúng và các cách viết sai.
const _proper = [('Hà Nội', ['hà nội', 'Hà nội', 'hà Nội']), ('Đà Nẵng', ['đà nẵng', 'Đà nẵng', 'đà Nẵng']), ('Hồ Gươm', ['hồ gươm', 'Hồ gươm', 'hồ Gươm']), ('Việt Nam', ['việt nam', 'Việt nam', 'việt Nam']), ('Sa Pa', ['sa pa', 'Sa pa', 'sa Pa']), ('Nguyễn Thị Lan', ['nguyễn thị lan', 'Nguyễn thị lan', 'Nguyễn Thị lan']), ('Trần Minh Quân', ['trần minh quân', 'Trần minh Quân', 'Trần Minh quân']), ('Cửu Long', ['cửu long', 'Cửu long', 'cửu Long']), ('Hạ Long', ['hạ long', 'Hạ long', 'hạ Long']), ('Phú Quốc', ['phú quốc', 'Phú quốc', 'phú Quốc'])];
const _things = ['bầu trời', 'dòng sông', 'cái tủ', 'bác sĩ', 'cây bàng', 'con trâu', 'ngôi nhà', 'quyển sách', 'cơn mưa', 'em bé'];
const _doing = ['leo trèo', 'phát biểu', 'gấp quần áo', 'chạy nhảy', 'nhặt rau', 'lau bàn', 'viết bài', 'kéo co', 'trồng cây', 'giảng bài'];
const _quality = ['xanh mát', 'dịu dàng', 'cao vút', 'chăm chỉ', 'thơm ngát', 'nhanh nhẹn', 'bé xíu', 'thông minh', 'quanh co', 'đỏ rực'];
const _kindsOfWord = {'sự vật': _things, 'hoạt động': _doing, 'đặc điểm': _quality};
const _parts = [
  ('“Vì trời mưa, em mang áo mưa.” Phần nào trả lời câu hỏi “Vì sao?”', 'Vì trời mưa', ['em', 'mang áo mưa', 'áo mưa']), ('“Lan nghỉ học vì bị sốt.” Phần nào trả lời câu hỏi “Vì sao?”', 'vì bị sốt', ['Lan', 'nghỉ học', 'học']), ('“Cây héo vì thiếu nước.” Phần nào trả lời câu hỏi “Vì sao?”', 'vì thiếu nước', ['Cây', 'héo', 'nước']),
  ('“Em tập thể dục để khoẻ mạnh.” Phần nào trả lời câu hỏi “Để làm gì?”', 'để khoẻ mạnh', ['Em', 'tập thể dục', 'thể dục']), ('“Mẹ trồng rau để nấu canh.” Phần nào trả lời câu hỏi “Để làm gì?”', 'để nấu canh', ['Mẹ', 'trồng rau', 'rau']), ('“Để cây lớn nhanh, ông tưới nước.” Phần nào trả lời câu hỏi “Để làm gì?”', 'Để cây lớn nhanh', ['ông', 'tưới nước', 'nước']),
  ('“Chú ngựa chạy rất nhanh.” Phần nào trả lời câu hỏi “Như thế nào?”', 'rất nhanh', ['Chú ngựa', 'chạy', 'ngựa']), ('“Mái tóc bà bạc trắng.” Phần nào trả lời câu hỏi “Như thế nào?”', 'bạc trắng', ['Mái tóc bà', 'bà', 'tóc']), ('“Bé ngủ say sưa.” Phần nào trả lời câu hỏi “Như thế nào?”', 'say sưa', ['Bé', 'ngủ', 'Bé ngủ']),
  ('“Chim én bay về khi xuân đến.” Phần nào trả lời câu hỏi “Khi nào?”', 'khi xuân đến', ['Chim én', 'bay về', 'bay']), ('“Trên sân, các bạn đá cầu.” Phần nào trả lời câu hỏi “Ở đâu?”', 'Trên sân', ['các bạn', 'đá cầu', 'cầu']), ('“Gấu ngủ đông trong hang.” Phần nào trả lời câu hỏi “Ở đâu?”', 'trong hang', ['Gấu', 'ngủ đông', 'mùa đông']),
];
const _marks3 = [
  ('Ôi, bông hoa đẹp quá', '!'), ('A, mẹ đã về', '!'), ('Trời ơi, nóng quá', '!'), ('Hoan hô, đội mình thắng rồi', '!'), ('Cái bánh ngon tuyệt', '!'), ('Bạn học lớp mấy', '?'), ('Con ăn cơm chưa', '?'), ('Nhà bạn ở đâu', '?'), ('Sao em lại khóc', '?'), ('Chú mèo đi đâu rồi nhỉ', '?'),
  ('Em là học sinh lớp 2', '.'), ('Cả lớp đang làm bài', '.'), ('Chiều nay, bà ra vườn hái rau', '.'), ('Bố em là thợ điện', '.'), ('Đàn cò bay về tổ', '.'),
];
const _kin = [
  ('Ai thuộc họ nội của em?', 'Bà nội', ['Bà ngoại', 'Cậu', 'Dì']), ('Ai thuộc họ ngoại của em?', 'Cậu', ['Cô', 'Chú', 'Ông nội']), ('Vợ của chú, em gọi là gì?', 'Thím', ['Mợ', 'Dì', 'Cô']), ('Vợ của cậu, em gọi là gì?', 'Mợ', ['Thím', 'Cô', 'Bác']), ('Anh trai của bố, em gọi là gì?', 'Bác', ['Chú', 'Cậu', 'Ông']),
  ('Con của cô, em gọi là anh em gì?', 'Anh em họ', ['Anh em ruột', 'Ông cháu', 'Bạn cùng lớp']), ('Bố mẹ và các con sống với nhau gọi là gì?', 'Gia đình', ['Lớp học', 'Đội bóng', 'Làng xóm']), ('Từ nào chỉ tình cảm của cháu với ông bà?', 'kính yêu', ['ganh tị', 'lười biếng', 'giận dỗi']), ('Từ nào chỉ tình cảm anh chị em?', 'đùm bọc', ['tranh giành', 'đố kị', 'cãi cọ']),
  ('Từ nào không chỉ người trong gia đình?', 'hàng xóm', ['ông nội', 'em gái', 'bố mẹ']), ('Việc nào thể hiện lòng hiếu thảo?', 'Đấm lưng cho bà', ['Cãi lời bà', 'Đòi bà mua quà', 'Bỏ đi chơi']),
];
const _months = [
  ('Các tháng 1, 2, 3 thường là mùa nào?', 'Mùa xuân', ['Mùa hè', 'Mùa thu', 'Mùa đông']), ('Các tháng 4, 5, 6 thường là mùa nào?', 'Mùa hè', ['Mùa xuân', 'Mùa thu', 'Mùa đông']), ('Các tháng 7, 8, 9 thường là mùa nào?', 'Mùa thu', ['Mùa xuân', 'Mùa hè', 'Mùa đông']), ('Các tháng 10, 11, 12 thường là mùa nào?', 'Mùa đông', ['Mùa xuân', 'Mùa hè', 'Mùa thu']),
  ('Từ nào tả thời tiết mùa xuân?', 'ấm áp', ['oi bức', 'giá rét', 'nóng nực']), ('Từ nào tả thời tiết mùa thu?', 'se lạnh', ['oi bức', 'rét buốt', 'nóng như lửa']), ('Từ nào tả thời tiết mùa đông?', 'rét buốt', ['nóng nực', 'oi bức', 'ấm áp']), ('Năm học mới khai giảng vào tháng mấy?', 'Tháng 9', ['Tháng 1', 'Tháng 6', 'Tháng 12']),
  ('Ngày Nhà giáo Việt Nam là ngày nào?', '20 tháng 11', ['1 tháng 6', '8 tháng 3', '2 tháng 9']), ('Ngày Quốc tế Thiếu nhi là ngày nào?', '1 tháng 6', ['20 tháng 11', '8 tháng 3', '1 tháng 1']), ('Ngày Quốc khánh nước ta là ngày nào?', '2 tháng 9', ['1 tháng 6', '20 tháng 11', '8 tháng 3']), ('Một năm có bao nhiêu tháng?', '12 tháng', ['7 tháng', '10 tháng', '30 tháng']),
];
const _plants = {'cây ăn quả': ['cây xoài', 'cây cam', 'cây ổi', 'cây mít', 'cây táo'], 'cây lương thực': ['cây lúa', 'cây ngô', 'cây khoai', 'cây sắn'], 'cây bóng mát': ['cây bàng', 'cây phượng', 'cây xà cừ', 'cây đa'], 'cây hoa': ['cây hoa hồng', 'cây hoa cúc', 'cây hoa lan', 'cây hoa đào']};
const _wild = [
  ('Con vật nào là thú dữ?', 'Con hổ', ['Con thỏ', 'Con hươu', 'Con sóc']), ('Con vật nào ăn cỏ, hiền lành?', 'Con hươu', ['Con sư tử', 'Con báo', 'Con cá sấu']), ('Con vật nào được gọi là chúa tể rừng xanh?', 'Con hổ', ['Con khỉ', 'Con nai', 'Con sóc']), ('Con vật nào sống ở biển?', 'Cá heo', ['Con nai', 'Con gà', 'Con trâu']),
  ('Con vật nào là vật nuôi trong nhà?', 'Con lợn', ['Con báo', 'Con cá mập', 'Con tê giác']), ('Chim nào bắt sâu giúp cây?', 'Chim sâu', ['Chim cánh cụt', 'Đà điểu', 'Con dơi']), ('Chim nào mổ vào thân cây để tìm kiến?', 'Chim gõ kiến', ['Chim bồ câu', 'Chim công', 'Chim én']), ('Chim nào báo hiệu mùa xuân về?', 'Chim én', ['Chim cú', 'Chim cánh cụt', 'Đà điểu']),
  ('Con vật nào có bướu trên lưng, sống ở sa mạc?', 'Lạc đà', ['Con voi', 'Con ngựa', 'Con bò']), ('Dòng nước nhỏ chảy từ trên núi xuống gọi là gì?', 'Suối', ['Biển', 'Ao', 'Giếng']), ('Nơi nước mặn, rộng mênh mông gọi là gì?', 'Biển', ['Suối', 'Ao', 'Hồ cá']), ('Từ nào ghép với “biển” thành từ có nghĩa?', 'sóng', ['đồi', 'bàn', 'suối']),
];
const _proverbs = [
  ('Có công mài sắt, có ngày nên …', 'kim', ['vàng', 'dao', 'nhà']), ('Uống nước nhớ …', 'nguồn', ['sông', 'cốc', 'mưa']), ('Ăn quả nhớ kẻ trồng …', 'cây', ['hoa', 'rau', 'lúa']), ('Lá lành đùm lá …', 'rách', ['xanh', 'non', 'khô']), ('Gần mực thì đen, gần đèn thì …', 'rạng', ['tối', 'nóng', 'đỏ']), ('Một con ngựa đau, cả tàu bỏ …', 'cỏ', ['ngủ', 'chạy', 'nước']),
  ('Chuồn chuồn bay thấp thì …', 'mưa', ['nắng', 'bão', 'gió']), ('Thương người như thể thương …', 'thân', ['cha', 'bạn', 'mình']), ('Đi một ngày đàng, học một sàng …', 'khôn', ['gạo', 'chữ', 'thóc']), ('Con có cha như nhà có …', 'nóc', ['cửa', 'vườn', 'sân']), ('Anh em như thể tay …', 'chân', ['áo', 'mắt', 'mặt']), ('Tốt gỗ hơn tốt nước …', 'sơn', ['mưa', 'mắm', 'suối']),
  ('Đói cho sạch, rách cho …', 'thơm', ['đẹp', 'lành', 'mới']), ('Chị ngã em …', 'nâng', ['khóc', 'chạy', 'cười']), ('Ếch ngồi đáy …', 'giếng', ['ao', 'nồi', 'sông']),
];
const _opp2 = [('chăm chỉ', 'lười biếng'), ('khoẻ mạnh', 'yếu ớt'), ('thông minh', 'ngốc nghếch'), ('hiền lành', 'hung dữ'), ('gọn gàng', 'bừa bộn'), ('dũng cảm', 'nhút nhát'), ('ồn ào', 'yên lặng'), ('rộng rãi', 'chật hẹp'), ('bắt đầu', 'kết thúc'), ('nhanh nhẹn', 'chậm chạp'), ('thật thà', 'dối trá'), ('sáng sủa', 'tối tăm')];
const _same2 = [('chăm chỉ', 'siêng năng'), ('to lớn', 'khổng lồ'), ('bé nhỏ', 'tí hon'), ('xinh', 'đẹp'), ('mẹ', 'má'), ('bố', 'ba'), ('quả', 'trái'), ('lợn', 'heo'), ('yên lặng', 'im lìm'), ('vui vẻ', 'phấn khởi'), ('bát', 'chén'), ('hổ', 'cọp')];
const _means = [
  ('Người làm việc rất giỏi bằng đôi tay gọi là gì?', 'Khéo tay', ['Nhanh chân', 'Tốt bụng', 'Sáng dạ']), ('Chăm làm, không ngại khó gọi là gì?', 'Cần cù', ['Lười biếng', 'Nóng tính', 'Kiêu căng']), ('Di chuyển bằng chân từ chỗ này sang chỗ khác gọi là gì?', 'Đi', ['Ngủ', 'Nói', 'Nhìn']), ('Nhắm mắt nghỉ ngơi vào ban đêm gọi là gì?', 'Ngủ', ['Chạy', 'Đọc', 'Bơi']),
  ('Biết nhường phần hơn cho người khác gọi là gì?', 'Nhường nhịn', ['Tranh giành', 'Kiêu căng', 'Nghịch ngợm']), ('Không sợ nguy hiểm gọi là gì?', 'Dũng cảm', ['Nhút nhát', 'Chậm chạp', 'Dịu dàng']), ('Luôn nói đúng sự thật gọi là gì?', 'Thật thà', ['Lém lỉnh', 'Ồn ào', 'Lười nhác']), ('Mầm cây nhú lên khỏi mặt đất gọi là gì?', 'Mọc', ['Rụng', 'Héo', 'Rơi']),
  ('Ngày đầu tiên của năm học mới gọi là ngày gì?', 'Khai giảng', ['Bế giảng', 'Sinh nhật', 'Trung thu']), ('Người học cùng lớp với em gọi là gì?', 'Bạn cùng lớp', ['Hàng xóm', 'Họ hàng', 'Thầy giáo']), ('Nơi bán nhiều hàng hoá, có nhiều người mua bán gọi là gì?', 'Chợ', ['Trường học', 'Bệnh viện', 'Công viên']), ('Dùng kéo làm tờ giấy rời ra gọi là gì?', 'Cắt', ['Dán', 'Gấp', 'Tô']),
];
/// Câu, phần được hỏi, câu hỏi đúng, câu hỏi sai.
const _askFor = [
  ('Mùa xuân, hoa đào nở.', 'Mùa xuân', 'Khi nào hoa đào nở?', ['Hoa đào nở ở đâu?', 'Vì sao hoa đào nở?', 'Ai trồng hoa đào?']), ('Chim làm tổ trên cây.', 'trên cây', 'Chim làm tổ ở đâu?', ['Khi nào chim làm tổ?', 'Con gì làm tổ?', 'Vì sao chim làm tổ?']), ('Nam nghỉ học vì bị ốm.', 'vì bị ốm', 'Vì sao Nam nghỉ học?', ['Nam nghỉ học khi nào?', 'Ai nghỉ học?', 'Nam học ở đâu?']),
  ('Mẹ nấu cơm.', 'Mẹ', 'Ai nấu cơm?', ['Mẹ nấu ở đâu?', 'Mẹ nấu khi nào?', 'Vì sao mẹ nấu cơm?']), ('Bé đang vẽ tranh.', 'vẽ tranh', 'Bé đang làm gì?', ['Bé vẽ ở đâu?', 'Ai đang vẽ tranh?', 'Bé vẽ khi nào?']), ('Em tưới cây để cây mau lớn.', 'để cây mau lớn', 'Em tưới cây để làm gì?', ['Em tưới cây ở đâu?', 'Ai tưới cây?', 'Khi nào em tưới cây?']),
  ('Chú thỏ chạy rất nhanh.', 'rất nhanh', 'Chú thỏ chạy như thế nào?', ['Chú thỏ chạy ở đâu?', 'Con gì chạy rất nhanh?', 'Vì sao chú thỏ chạy?']), ('Buổi tối, bà kể chuyện.', 'Buổi tối', 'Khi nào bà kể chuyện?', ['Ai kể chuyện?', 'Bà kể chuyện ở đâu?', 'Bà kể chuyện gì?']), ('Bố là bác sĩ.', 'bác sĩ', 'Bố làm nghề gì?', ['Bố ở đâu?', 'Ai là bác sĩ?', 'Khi nào bố đi làm?']),
  ('Đàn cá bơi dưới hồ.', 'dưới hồ', 'Đàn cá bơi ở đâu?', ['Con gì bơi dưới hồ?', 'Đàn cá bơi khi nào?', 'Vì sao đàn cá bơi?']),
];
const _stories7 = <_Story>[
  ('Bác đưa thư', 'Sáng nào bác đưa thư cũng đạp xe qua ngõ nhà Nam. Hôm ấy trời nắng gắt, áo bác ướt đẫm mồ hôi. Nam nhận thư của bà rồi chạy vào nhà. Lát sau, Nam quay ra, hai tay bưng cốc nước mát mời bác. Bác uống một hơi, xoa đầu Nam: “Cháu ngoan quá, bác hết mệt rồi!”.', [
    ('Bác đưa thư đi bằng gì?', 'Xe đạp', ['Xe máy', 'Ô tô', 'Đi bộ']), ('Thư của ai gửi cho nhà Nam?', 'Của bà', ['Của bố', 'Của cô giáo', 'Của bạn']), ('Vì sao Nam mời bác uống nước?', 'Vì thấy bác vất vả giữa trời nắng', ['Vì bác đòi uống', 'Vì mẹ bắt', 'Vì nhà thừa nước']), ('Em học được gì ở Nam?', 'Quan tâm đến người khác', ['Chạy thật nhanh', 'Viết thư cho bà', 'Uống nhiều nước'])]),
  ('Đom đóm nhỏ', 'Đêm xuống, đom đóm nhỏ thắp đèn đi chơi. Nó buồn vì đèn của mình bé xíu, không sáng như mặt trăng. Bỗng nó nghe tiếng kiến khóc vì lạc đường. Đom đóm bay trước soi lối, đưa kiến về tận nhà. Kiến nói: “Đèn của bạn là ánh sáng đẹp nhất đêm nay!”. Đom đóm vui lắm.', [
    ('Vì sao đom đóm buồn?', 'Vì đèn của mình bé xíu', ['Vì bị lạc', 'Vì trời mưa', 'Vì không có bạn']), ('Vì sao kiến khóc?', 'Vì lạc đường', ['Vì đói', 'Vì bị ngã', 'Vì sợ trăng']), ('Đom đóm giúp kiến thế nào?', 'Bay trước soi đường', ['Cõng kiến bay', 'Gọi mặt trăng', 'Cho kiến mượn đèn']), ('Câu chuyện muốn nói điều gì?', 'Dù nhỏ bé, ai cũng có thể giúp người khác', ['Phải to lớn mới giỏi', 'Không nên đi chơi', 'Trăng sáng hơn đèn'])]),
  ('Chiếc lá bàng', 'Mùa đông, cây bàng trước lớp chuyển màu đỏ. Lá rụng đầy sân. Bạn Mai nhặt những chiếc lá đẹp nhất, ép vào trang vở. Cuối năm, Mai dán lá thành một bức tranh tặng cô giáo. Cô treo bức tranh ở góc lớp. Ai nhìn cũng nhớ cây bàng thân quen.', [
    ('Mùa đông, lá bàng có màu gì?', 'Màu đỏ', ['Màu xanh', 'Màu trắng', 'Màu tím']), ('Mai làm gì với những chiếc lá đẹp?', 'Ép vào trang vở', ['Vứt vào thùng', 'Thả xuống ao', 'Đốt đi']), ('Mai tặng bức tranh cho ai?', 'Cô giáo', ['Mẹ', 'Bạn Lan', 'Bác bảo vệ']), ('Bức tranh được treo ở đâu?', 'Góc lớp', ['Ngoài sân', 'Trên cây', 'Ở nhà Mai'])]),
];
const _stories8 = <_Story>[
  ('Hai hạt mầm', 'Hai hạt mầm nằm cạnh nhau trong đất. Hạt thứ nhất nói: “Tớ muốn vươn lên đón nắng!”. Nó đâm rễ xuống sâu và nhú mầm lên cao. Hạt thứ hai thì sợ: đất tối, nắng gắt, gió mạnh. Nó nằm im chờ đợi. Ít lâu sau, hạt thứ nhất đã thành cây hoa rực rỡ. Còn hạt thứ hai vẫn nằm im trong đất, chẳng biết trời xanh ra sao.', [
    ('Hạt thứ nhất muốn gì?', 'Vươn lên đón nắng', ['Ngủ thật lâu', 'Nằm im', 'Trốn gió']), ('Vì sao hạt thứ hai không nảy mầm?', 'Vì sợ khó khăn', ['Vì bị chim ăn', 'Vì hết nước', 'Vì quá già']), ('Cuối cùng hạt thứ nhất thế nào?', 'Thành cây hoa rực rỡ', ['Bị khô héo', 'Nằm trong đất', 'Bị gió thổi bay']), ('Câu chuyện khuyên em điều gì?', 'Mạnh dạn cố gắng', ['Nằm yên chờ đợi', 'Sợ trời nắng', 'Không trồng hoa'])]),
  ('Bữa cơm của Tí', 'Tí hay bỏ dở bát cơm. Nghỉ hè, Tí về quê với ông. Sáng sớm, ông dẫn Tí ra đồng. Tí thử cấy một hàng lúa mà lưng mỏi nhừ, chân lấm bùn. Ông bảo phải mấy tháng nữa lúa mới chín. Trưa hôm ấy, Tí ăn sạch bát cơm, không để rơi một hạt nào.', [
    ('Trước khi về quê, Tí hay làm gì?', 'Bỏ dở bát cơm', ['Ăn rất nhiều', 'Nấu cơm', 'Ngủ trưa']), ('Ông dẫn Tí đi đâu?', 'Ra đồng', ['Ra chợ', 'Ra biển', 'Lên núi']), ('Cấy lúa xong, Tí thấy thế nào?', 'Lưng mỏi, chân lấm bùn', ['Rất khoẻ', 'Muốn cấy mãi', 'Buồn ngủ']), ('Vì sao Tí ăn sạch bát cơm?', 'Vì hiểu làm ra hạt gạo rất vất vả', ['Vì cơm có thịt', 'Vì ông doạ', 'Vì sắp đi chơi'])]),
  ('Cầu vồng đoàn kết', 'Bảy sắc màu cãi nhau xem ai đẹp nhất. Đỏ khoe mình là màu hoa. Vàng khoe mình là màu nắng. Xanh khoe mình là màu trời. Bỗng cơn mưa kéo đến, các màu sợ hãi nép vào nhau. Mưa tạnh, mặt trời ló ra. Bảy màu cùng toả sáng thành chiếc cầu vồng. Từ đó, không màu nào cãi nhau nữa.', [
    ('Các màu cãi nhau về điều gì?', 'Ai đẹp nhất', ['Ai cao nhất', 'Ai nhanh nhất', 'Ai già nhất']), ('Màu vàng khoe mình là màu của gì?', 'Màu nắng', ['Màu hoa', 'Màu trời', 'Màu lá']), ('Bảy màu cùng toả sáng thành gì?', 'Cầu vồng', ['Mặt trời', 'Đám mây', 'Bông hoa']), ('Câu chuyện muốn nói điều gì?', 'Đoàn kết thì đẹp hơn', ['Màu đỏ đẹp nhất', 'Mưa rất đáng sợ', 'Nên cãi nhau'])]),
];
const _paragraphs = [
  ['Sáng sớm, Lan thức dậy.', 'Sau đó, Lan ăn sáng.', 'Cuối cùng, Lan đến trường.'], ['Đầu tiên, em gieo hạt.', 'Rồi hạt nảy mầm.', 'Cuối cùng, cây nở hoa.'], ['Trời nổi gió, mây đen kéo đến.', 'Rồi mưa rơi ào ào.', 'Mưa tạnh, cầu vồng hiện ra.'],
  ['Đầu tiên, mẹ vo gạo.', 'Tiếp theo, mẹ nấu cơm.', 'Sau cùng, cả nhà ăn cơm.'], ['Gà mẹ đẻ trứng.', 'Gà mẹ ấp trứng.', 'Trứng nở thành gà con.'], ['Trước hết, em làm ướt tay.', 'Rồi em xoa xà phòng.', 'Cuối cùng, em rửa sạch và lau khô.'],
  ['Nam bị ngã, chân rất đau.', 'Minh chạy đến đỡ Nam dậy.', 'Nam cảm ơn Minh.'], ['Buổi sáng, mặt trời mọc.', 'Buổi trưa, nắng chói chang.', 'Buổi tối, trăng lên.'], ['Tối thứ Bảy, Hà xếp ba lô.', 'Sáng Chủ nhật, Hà ra biển.', 'Chiều Chủ nhật, Hà về nhà.'], ['Bé lấy giấy và bút màu.', 'Bé vẽ ngôi nhà.', 'Vẽ xong, bé tặng mẹ bức tranh.'],
];
Gen _pairsOf(List<(String, String)> l, String ask, String rel) => (r) {
  final x = [...l]..shuffle(r), f = r.nextBool(); final (a, b) = f ? x[0] : (x[0].$2, x[0].$1);
  return Q.pick(r, 'Từ nào $ask với “$a”?', b, [for (final p in x.skip(1)) if (p.$1 != a && p.$2 != a && p.$1 != b && p.$2 != b) r.nextBool() ? p.$1 : p.$2], why: '“$a” và “$b” $rel.');
};

final _book = <Lesson>[
  _v(7, 'v-dohoctap', 'Trường học và đồ dùng học tập', 'backpack', const [Tip(ArtFig('pencil'), 'Bút để viết, thước để kẻ, tẩy để xoá'), Tip(ArtFig('backpack'), 'Sách vở dùng xong thì cất gọn vào cặp')], [_table(_tools)]),
  _v(7, 'v-nghenghiep', 'Nghề nghiệp', 'woman_artist', const [Tip(ArtFig('woman_artist'), 'Hoạ sĩ vẽ tranh. Mỗi nghề có một việc riêng và đều có ích'), Tip(ArtFig('cooking'), 'Đầu bếp nấu ăn, thợ may may áo, nông dân trồng lúa')], [_table(_jobs)]),
  _v(8, 'v-nenkhong', 'Nên hay không nên', 'two_hearts', const [Tip(ArtFig('soap'), 'Việc nên làm: giữ sạch sẽ, giúp đỡ mọi người, giữ an toàn'), Tip(ArtFig('fox'), 'Việc không nên làm: gây nguy hiểm, làm bẩn, làm người khác buồn')], [
    (r) { final ok = r.nextBool(), s = one(r, ok ? _dos : _donts); return Q.fixed('“$s.” Việc này nên hay không nên?', ok ? 'Nên' : 'Không nên', const ['Nên', 'Không nên'], why: '$s là việc ${ok ? 'nên' : 'không nên'} làm.'); },
    (r) { final ok = r.nextBool(), s = one(r, ok ? _dos : _donts), w = [...(ok ? _donts : _dos)]..shuffle(r); return Q.pick(r, 'Việc nào ${ok ? 'nên' : 'không nên'} làm?', s, w, max: 2, why: '$s là việc ${ok ? 'nên' : 'không nên'} làm.'); },
  ]),
  _v(8, 'v-ghepcau', 'Cái gì làm sao?', 'sun_behind_cloud', const [Tip(ArtFig('sun'), 'Mặt trời – toả nắng. Ghép đúng thì câu mới có nghĩa'), Tip(ArtFig('cloud'), 'Mây – trôi trên trời')], [
    (r) { final l = [..._match]..shuffle(r); return Q.pick(r, '${l[0].$1} …', l[0].$2, [for (final x in l.skip(1)) x.$2], say: 'Chọn phần sau cho đúng: ${l[0].$1}', why: '${l[0].$1} ${l[0].$2}'); },
    (r) { final l = [..._match]..shuffle(r); return Q.pick(r, '… ${l[0].$2}', l[0].$1, [for (final x in l.skip(1)) x.$1], say: 'Chọn phần đầu cho đúng: ${l[0].$2}', why: '${l[0].$1} ${l[0].$2}'); },
  ]),
  _v(8, 'v-nhu', 'Nhanh như sóc, chậm như rùa', 'turtle', const [Tip(ArtFig('turtle'), 'Chậm như rùa. Ta so sánh với con vật, đồ vật có đặc điểm giống thế')], [_table(_like, why: (q, a) => q.replaceFirst('…', a))]),
  _v(9, 'v-loidap', 'Em đáp thế nào?', 'speech_balloon', const [Tip(ArtFig('speech_balloon'), 'Được khen thì cảm ơn. Bạn xin lỗi thì vui vẻ bỏ qua'), Tip(ArtFig('smiling_face_with_smiling_eyes'), 'Nói với người lớn nhớ có “dạ”, “ạ”')], [_table(_reply)]),
  _v(9, 'v-vankho', 'Chính tả: các vần khó', 'snail', const [Tip(BigFig('oay – uây'), 'loay hoay, khuây khoả'), Tip(BigFig('oăn – oăt'), 'tóc xoăn, thoăn thoắt'), Tip(BigFig('uê – uya'), 'hoa huệ, thức khuya')], [_rightOf(_hard), _wrongOf(_hard)]),
  _reading(10, 'v-dongdao2', 'Đồng dao, ca dao (phần 2)', 'hibiscus', _folk2),
  _reading(10, 'v-doc6', 'Bé tập đọc: bạn tốt quanh em', 'hamster', _stories6),
  // Chặng 11 trở đi: lớp 2
  _v(11, 'v-tenrieng', 'Viết hoa tên riêng', 'national_park', const [Tip(BigFig('Hà Nội'), 'Tên người, tên sông núi, thành phố phải viết hoa chữ cái đầu mỗi tiếng')], [
    (r) { final (a, w) = one(r, _proper); return Q.pick(r, 'Cách viết tên riêng nào đúng?', a, w, say: 'Cách viết nào đúng? $a', why: 'Viết hoa chữ cái đầu mỗi tiếng: $a.'); },
    (r) { final a = one(r, _proper).$1, w = one(r, const ['con mèo', 'quyển vở', 'dòng sông', 'bông hoa', 'ngôi nhà']); return Q.fixed('Từ nào phải viết hoa?', a, r.nextBool() ? [a, w] : [w, a], say: 'Từ nào là tên riêng?', why: '$a là tên riêng.'); },
  ]),
  _v(11, 'v-baloaitu', 'Sự vật, hoạt động, đặc điểm', 'rainbow', const [Tip(BigFig('cái tủ, con trâu'), 'Từ chỉ sự vật: người, con vật, đồ vật, cây cối, hiện tượng'), Tip(BigFig('chạy, viết'), 'Từ chỉ hoạt động: việc người và vật làm'), Tip(BigFig('xanh, cao'), 'Từ chỉ đặc điểm: màu sắc, hình dáng, tính nết')], [
    (r) { final k = one(r, _kindsOfWord.keys.toList()), a = one(r, _kindsOfWord[k]!); return Q.fixed('“${cap(a)}” là từ chỉ gì?', cap(k), [for (final x in _kindsOfWord.keys) cap(x)], why: '“$a” là từ chỉ $k.'); },
    (r) { final k = one(r, _kindsOfWord.keys.toList()), a = one(r, _kindsOfWord[k]!); return Q.pick(r, 'Từ nào chỉ $k?', a, [for (final x in _kindsOfWord.keys) if (x != k) one(r, _kindsOfWord[x]!)], why: '“$a” là từ chỉ $k.'); },
    (r) { final k = [..._kindsOfWord.keys]..shuffle(r), l = [..._kindsOfWord[k[0]]!]..shuffle(r), a = one(r, _kindsOfWord[k[1]]!); return Q.pick(r, 'Từ nào không cùng nhóm?', a, l.take(3), why: '“$a” chỉ ${k[1]}, các từ kia chỉ ${k[0]}.'); },
  ]),
  _v(12, 'v-bophan', 'Vì sao? Để làm gì? Như thế nào?', 'ear', const [Tip(BigFig('Vì sao?'), 'Hỏi “vì sao” thì tìm lí do, thường có chữ “vì”'), Tip(BigFig('Để làm gì?'), 'Hỏi “để làm gì” thì tìm mục đích, thường có chữ “để”'), Tip(BigFig('Như thế nào?'), 'Hỏi “như thế nào” thì tìm đặc điểm')], [_table(_parts)]),
  _v(12, 'v-chamthan', 'Dấu chấm, chấm hỏi, chấm than', 'party_popper', const [Tip(BigFig('A, mẹ về!'), 'Dấu chấm than: câu vui mừng, ngạc nhiên'), Tip(BigFig('Bạn ở đâu?'), 'Dấu chấm hỏi: câu để hỏi'), Tip(BigFig('Em đi học.'), 'Dấu chấm: câu kể')], [(r) { final (s, m) = one(r, _marks3); return Q.fixed('Điền dấu gì vào cuối câu? “$s …”', m, const ['.', '?', '!'], say: 'Điền dấu gì vào cuối câu? $s', why: '$s$m'); }]),
  _v(12, 'v-hohang', 'Họ nội, họ ngoại', 'house_with_garden', const [Tip(ArtFig('man'), 'Họ nội là họ hàng bên bố: ông bà nội, chú, cô, bác'), Tip(ArtFig('woman'), 'Họ ngoại là họ hàng bên mẹ: ông bà ngoại, cậu, dì, bác')], [_table(_kin)]),
  _v(12, 'v-thangmua', 'Tháng, mùa và ngày lễ', 'moon_cake', const [Tip(BigFig('12 tháng'), 'Một năm có 12 tháng, chia thành 4 mùa: xuân, hè, thu, đông'), Tip(ArtFig('moon_cake'), 'Mùa thu có Tết Trung thu và ngày khai giảng')], [_table(_months)]),
  _v(13, 'v-caycoi', 'Các loại cây', 'potted_plant', const [Tip(ArtFig('mango'), 'Cây ăn quả: xoài, cam, ổi'), Tip(ArtFig('potted_plant'), 'Cây lương thực: lúa, ngô, khoai. Cây bóng mát: bàng, phượng, đa')], [
    (r) { final k = one(r, _plants.keys.toList()), a = one(r, _plants[k]!); return Q.pick(r, '${cap(a)} thuộc loại nào?', cap(k), [for (final x in _plants.keys) cap(x)], why: '${cap(a)} là $k.'); },
    (r) { final k = one(r, _plants.keys.toList()), a = one(r, _plants[k]!); return Q.pick(r, 'Cây nào là $k?', a, [for (final x in _plants.keys) if (x != k) one(r, _plants[x]!)], why: '${cap(a)} là $k.'); },
  ]),
  _v(13, 'v-muongthu', 'Muông thú, chim chóc, sông biển', 'lion', const [Tip(ArtFig('lion'), 'Thú dữ: hổ, sư tử, báo'), Tip(ArtFig('dolphin'), 'Cá heo sống ở biển'), Tip(ArtFig('peacock'), 'Chim có nhiều loài: chim én, chim sâu, chim công')], [_table(_wild)]),
  _v(13, 'v-tucngu', 'Thành ngữ, tục ngữ', 'books', const [Tip(BigFig('Uống nước nhớ nguồn'), 'Được hưởng điều tốt thì nhớ ơn người làm ra'), Tip(BigFig('Lá lành đùm lá rách'), 'Người đủ đầy giúp đỡ người khó khăn')], [_table(_proverbs, why: (q, a) => q.replaceFirst('…', a))]),
  _v(13, 'v-tunghia', 'Từ cùng nghĩa, trái nghĩa', 'clinking_glasses', const [Tip(BigFig('lợn = heo'), 'Cùng nghĩa: lợn và heo là một con vật', say: 'Cùng nghĩa: lợn và heo là một con vật'), Tip(BigFig('chăm chỉ – lười biếng'), 'Trái nghĩa: chăm chỉ và lười biếng ngược nhau')], [_pairsOf(_same2, 'cùng nghĩa', 'có nghĩa giống nhau'), _pairsOf(_opp2, 'trái nghĩa', 'có nghĩa trái ngược nhau')]),
  _reading(14, 'v-doc7', 'Bé tập đọc: những việc tốt', 'honeybee', _stories7),
  _v(14, 'v-nghiatu', 'Đoán nghĩa của từ', 'magic_wand', const [Tip(ArtFig('magic_wand'), 'Đọc lời giải nghĩa, nghĩ xem đó là từ nào')], [_table(_means)]),
  _v(14, 'v-datcauhoi', 'Đặt câu hỏi', 'microphone', const [Tip(BigFig('Chim làm tổ trên cây.'), '“Trên cây” chỉ nơi chốn, nên hỏi: Chim làm tổ ở đâu?')], [(r) { final (s, p, a, w) = one(r, _askFor); return Q.pick(r, '“$s” Câu hỏi nào để hỏi về “$p”?', a, w, why: '“$p” trả lời cho câu: $a'); }]),
  _reading(15, 'v-doc8', 'Bé tập đọc: truyện có bài học', 'rainbow', _stories8),
  _v(15, 'v-xepdoan', 'Xếp câu thành đoạn', 'puzzle_piece', const [Tip(BigFig('Đầu tiên → Sau đó'), 'Việc nào xảy ra trước thì xếp trước. Chú ý các từ: đầu tiên, sau đó, cuối cùng', say: 'Việc nào xảy ra trước thì xếp trước. Chú ý các từ: đầu tiên, sau đó, cuối cùng')], [(r) { final l = one(r, _paragraphs); return Q.order(r, 'Xếp các câu theo đúng thứ tự', l, why: l.join(' ')); }]),
];
