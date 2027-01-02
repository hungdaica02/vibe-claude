# Bé Học Tiếng Anh

Web app Flutter học tiếng Anh lớp 1 đến lớp 9 theo sách Global Success. Mỗi lớp có Bài Học Hôm Nay,
Ôn Tập Hôm Nay, trò chơi từ vựng, luyện nghe, nói, đọc, viết, cùng sách, phiếu và băng nghe.
**Tự dạy** (cho tivi): bấm một lần, app tự giảng hết Bài Học Hôm Nay có tiếng; **Tự ôn tập** tự hỏi rồi đọc đáp án từ các bài đã học; cả app dùng được bằng mũi tên, OK, Back của remote.
Mỗi bài có 5 từ mới và 10 mẫu câu (2 câu mỗi từ), dài khoảng 9-15 phút. **Thanh bài học** ở dưới màn Tự dạy: chạm hoặc kéo tới đoạn muốn học, trên remote thì đi lên thanh rồi bấm trái phải.
**Học hôm nay** chạy cả buổi 20, 30 hoặc 40 phút: ôn bài cũ, dạy bài mới, đố lại. Lớp 1-2 có **Bài hát tự phát**. **Danh sách bài học** là bảng ô caro: bài đã học tô đậm, chưa học để mờ, bấm ô nào học bài đó. **Bố mẹ xem** ghi số bài, số từ, ngày học.
Lớp 3-9 có thêm kho đề và phiếu: bấm chọn, gõ vào chỗ trống, chấm điểm câu có đáp án.

Bản web: https://hungdaica02.github.io/vibe-claude/BeHocTiengAnh/web_app/ (không cần mã)

## Làm việc trên máy mới

Cần Flutter và Python. Sau khi clone repo:

```
cd BeHocTiengAnh
flutter pub get
dart run tool/book.dart unlock <mã>     # giải mã book_enc/ ra assets/book/
flutter run -d chrome
```

Hoặc trên Windows: bấm đúp `ChayApp.bat`, nó tự hỏi mã, build rồi mở http://localhost:8899.
Cửa sổ đen in thêm địa chỉ cho máy tính bảng cùng Wi-Fi (chỉ máy này: `python tool/serve.py --chi-may-nay`).
Sửa code xong thì build lại: `flutter build web --release --no-web-resources-cdn`. Test: `flutter test`.

## Cập nhật bản web

```
dart run tool/book.dart lock <mã>       # chỉ khi có sửa assets/book/
python tool/build_github.py <mã>        # build ra web_app/ (bỏ <mã> nếu có file trong ___Key/)
```

Commit `book_enc/` và `web_app/`, push `main` là GitHub Pages tự cập nhật.

## Nội dung sách

Hình, trang sách, audio có bản quyền NXB Giáo dục Việt Nam / Macmillan. Repo này công khai, nên
bản gốc `assets/book/` bị gitignore, chỉ bản mã hoá `book_enc/` được commit.
App web có gắn sẵn khoá giải mã, nên ai có link đều xem được nội dung.

`tool/build_assets.py` và `tool/build_tests.py` tạo `assets/book/` từ tài liệu gốc (bình thường không cần chạy lại).
Lớp 2-9: `tool/build_media.py` nén trang và băng nghe, `tool/build_grades.py` gộp từ vựng trong tài liệu với
nội dung tự soạn ở `tool/content/` (mẫu câu, câu hỏi, bài đọc, phiên âm; cú pháp trong `tool/content/README.txt`).
Muốn thêm câu hỏi thì sửa `tool/content/gN.txt` rồi chạy lại `build_grades.py`, sau đó luôn chạy `tool/build_hints.py`, `tool/build_examples.py` (hai câu mẫu cho mỗi từ, soạn trong `tool/content/examples*.txt`)
(gắn hình minh hoạ cho từ theo `tool/content/hints.txt`, cách dùng ở đầu file).

Kho đề và phiếu lớp 3-9: `tool/build_exams.py` chạy lần lượt `parse`, `write`, `pages` (`write` xoá ảnh trang cũ nên luôn chạy
`pages` ngay sau). `tool/docx_text.py` đọc file Word, `tool/exam.py` tách câu và dò đáp án. Đổi dữ liệu thì chạy thêm
`sh tool/exams_all.sh` để vẽ thử mọi đề ở màn hẹp. Băng nghe và ảnh trang của kho đề (`book_enc/gN/a/`, `book_enc/gN/p/x*`)
không nằm trên GitHub Pages vì giới hạn 1 GB; app tải thẳng từ repo (`lib/book_bundle.dart`), nên repo phải để công khai.

## Tự dạy và giọng giảng

`lib/teach.dart` soạn lời giảng, `lib/screens/teach.dart` là màn hình, `lib/remote.dart` xử lý phím remote. Giọng thu sẵn vì trình duyệt
tivi thường không có giọng đọc. Đổi lời giảng hoặc từ, câu, câu hỏi thì thu lại (chỉ thu phần mới):

```
flutter test --no-pub tool/voice_list.dart        # danh sách lời -> build/voice/list.json
python tool/build_voice.py <thư mục giọng>        # -> assets/book/v/*.bin, cách lấy giọng ghi ở đầu file
```

Sau đó khoá `book_enc/`. Test `test/teach_test.dart` báo nếu có lời thiếu bản thu. `book_enc/v/` cũng được tải thẳng từ repo.
Giọng: Piper, [VAIS1000](https://huggingface.co/rhasspy/piper-voices/tree/main/vi/vi_VN/vais1000/medium) (CC BY 4.0) và LJ Speech (phạm vi công cộng).

Luật soạn bài hằng ngày và lịch ôn (1, 3, 7, 14, 30, 60 ngày) ở `lib/daily.dart`, ngân hàng câu hỏi ở `lib/tasks.dart`.
Mọi chỗ bấm nghe đều phát bản thu sẵn trước, thiếu mới nhờ giọng của trình duyệt (nhiều tivi báo có giọng mà đọc không ra tiếng).
Phát tiếng bằng thẻ audio thường trong `web/index.html`, không dùng Web Audio. Chấm phát âm dùng tính năng của trình duyệt.

Đáp án in sai đã sửa trong `tool/build_tests.py`: đề 1 (a book), đề 3 (câu nghe 1).

Sao, điểm và nét vẽ lưu trong trình duyệt của từng máy, không đồng bộ giữa các máy.

Nguồn mở đi kèm: hình 3D Fluent Emoji (MIT), font Baloo 2 và Andika (OFL); giấy phép nằm trong `assets/fonts/`.
