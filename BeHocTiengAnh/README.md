# Bé Học Tiếng Anh

Web app Flutter cho học sinh lớp 1, theo sách Tiếng Anh 1 Global Success (16 bài, 60 từ).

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
Đáp án in sai đã sửa trong `tool/build_tests.py`: đề 1 (a book), đề 3 (câu nghe 1).

Sao, điểm và nét vẽ lưu trong trình duyệt của từng máy, không đồng bộ giữa các máy.

Nguồn mở đi kèm: hình 3D Fluent Emoji (MIT), font Baloo 2 và Andika (OFL); giấy phép nằm trong `assets/fonts/`.
