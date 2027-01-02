# Bé Học Toán và Tiếng Việt

Web app Flutter học Toán và Tiếng Việt (Ngữ văn) từ lớp 1 đến lớp 9. Lớp 1 và 2 có nhiều bài nhất.

Bản web: https://hungdaica02.github.io/vibe-claude/BeHocToanTiengViet/web_app/

## Cách app hoạt động

- **Bài học hôm nay**: mỗi môn một bài, bốc ngẫu nhiên trong chặng dễ nhất còn bài chưa học. Bấm "Đã học" mới sang bài khác; chưa bấm thì bài giữ nguyên qua nhiều ngày.
- **Ôn tập hôm nay**: nhập số câu (1–50), đề lấy ngẫu nhiên từ các bài đã học. Bài hay sai và bài mới học ra nhiều hơn, câu dễ trước câu khó sau.
- **Một buổi Tự dạy** dài khoảng 11–14 phút: giảng, 5 ví dụ giải mẫu, 20 bài tập, làm lại ví dụ, ôn lại. Luyện tập mỗi lượt 30 câu.
- **Các bài học**: bảng ô caro theo từng lớp, bài đã học tô đậm, chưa học để mờ. Chọn ô để mở bài; “Học lớp … từ hôm nay” để bài học hôm nay lấy từ lớp đó.

Tiến độ lưu trong trình duyệt của từng máy. Trang phụ huynh có mã và QR để chép sang máy khác.

- **Dành cho phụ huynh**: tốc độ giọng cô, thời gian chờ bé nghĩ, số bài đã học, bài hay sai, chép tiến độ.
- **Tiếng**: Tự dạy, Tự ôn tập dùng lời thu sẵn. Luyện tập, Ôn tập dùng lời thu sẵn nếu có, không thì dùng giọng của máy; máy không có giọng tiếng Việt thì chỉ ra những câu đã thu.

## Sửa và chạy

```
flutter pub get
flutter run -d chrome          # hoặc bấm đúp ChayApp.bat, mở http://localhost:8898
flutter test
python tool/build_github.py    # build ra web_app/, commit rồi push main là web tự cập nhật
```

Tự dạy có nút "Đã học" và "Chọn bài" ngay từ đầu (remote: bấm lên), mở bảng "Các bài học".

Tự dạy và Tự ôn tập (cho tivi): `lib/teach.dart` dựng kịch bản từ bài học, lời cô giảng ở `lib/data/teach_talk.dart`, màn hình ở `lib/screens/teach.dart`.
Tiếng là mp3 trong `web_app/voice/`. Đổi chữ trong bài, lời giảng hoặc câu hỏi thì thu lại phần thiếu: xem đầu file `tool/make_voice.py`.
`web_app/voice/times.json` là danh sách lời đã thu kèm mốc từng từ: app dựa vào đó để tô chữ, chỉ hình và chọn câu có tiếng. Kho câu (`bankQs`) chưa thu đủ thì app tự bỏ qua câu thiếu.

Giọng chính là HoaiMy (Edge), thu rất chậm. Lời chưa thu được thì dùng tiếng tạm tạo trên máy bằng `tool/make_standin.py` (Piper, giọng VAIS-1000, CC BY 4.0), danh sách ở `tool/standin.json`; `make_voice.py` thu tới đâu thay tới đó. Bài âm, vần lớp 1 không dùng tiếng tạm.

Câu hỏi, bài đọc thêm cho Tiếng Việt ở `lib/data/viet_extra.dart`. Ngân hàng bài ở `lib/data/`: `math.dart`, `math_more.dart`, `math_book.dart`, `viet.dart`, `viet_more.dart`, `viet_book.dart`; lớp 3–9 ở `upper_math.dart`, `upper_viet.dart`. Mỗi bài gồm thẻ giảng (`Tip`) và các hàm sinh câu hỏi (`Gen`) xếp từ dễ đến khó.
Đừng đổi `id` của bài đã phát hành: tiến độ của bé lưu theo `id`.

Câu hỏi và bài đọc tự soạn theo dạng bài phổ biến của lớp 1–2; đồng dao, ca dao là văn học dân gian.
Hình Fluent Emoji (MIT), font Baloo 2 và Andika (OFL); giấy phép nằm trong `assets/fonts/`.
