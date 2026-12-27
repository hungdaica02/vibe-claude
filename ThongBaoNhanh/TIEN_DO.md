# ThongBaoNhanh — Tiến độ và hướng dẫn

Cập nhật: 2026-12-27 · Phiên bản: **2026.12.27.28** (versionCode 28)

Đặc tả đầy đủ: [PROMPT.md](PROMPT.md).

## 1. Trạng thái
- Đã viết code cả 4 giai đoạn: ghép nối/ADB/shell nền, danh sách app bật/tắt/khôi phục, theo dõi FCM + log,
  màn hình thiết lập + chẩn đoán. Build debug và release đều thành công.
- **Chưa thử trên máy thật.** Các điểm cần xác minh khi cắm vivo X300 Pro: xem mục 4.

## 2. Build
```
cd ThongBaoNhanh
gradlew.bat :app:assembleRelease
```
- APK release: `app/build/outputs/apk/release/app-release.apk` (bản copy: `release/`, không commit).
- Ký bằng khoá riêng ở `../___Key/thongbaonhanh-release.jks`, mật khẩu trong `../___Key/thongbaonhanh-signing.properties`
  (thư mục `___Key/` đã bị `.gitignore`). **Mất khoá này thì bản sau không cài đè được, phải gỡ app cũ.**
- Không có file khoá thì tự ký bằng debug key.
- Chỉ đóng gói `arm64-v8a`. minSdk 30, targetSdk 36.

## 2a. Shell là gì, vì sao cần (ghi lại câu hỏi của chủ app)
**Shell có liên quan tới việc nhận push nhanh hơn không? — CÓ.** Shell (quyền hệ thống, uid 2000) là cốt lõi:
không có shell thì app không làm được gì để đẩy push đến nhanh hơn.

| Việc app làm | Tác dụng với thông báo | Cần shell? |
|---|---|---|
| Whitelist Doze | Tin đến ngay cả khi màn hình tắt lâu | Có |
| Cho chạy nền (appops) | OriginOS không chặn app xử lý tin | Có |
| Standby bucket = active | Hệ thống không hạn chế mạng/việc nền của app | Có |
| Tự khởi chạy + pin nền (vivo) | Tin đến khi app đang tắt hẳn vẫn đánh thức được app | Có (điều khiển màn hình cài đặt qua shell) |
| Theo dõi FCM + heartbeat khi mất kết nối | Nối lại đường nhận tin của Google sớm hơn | Có |
| Tối ưu bộ Google (GMS, GSF, Play Store) | Đường FCM ít bị đứt | Có |
| Dịch vụ nền giữ app sống | App tự kiểm tra định kỳ | Không |

Phần lớn cài đặt (Doze, appops, tự khởi chạy, pin nền) **vẫn giữ sau khi khởi động lại máy**; chỉ bucket,
theo dõi FCM, bật app mới và tự sửa khi bị reset là cần shell đang sống.

**Hai cách lấy shell (bản .18, app tự nhận):**
1. **Cắm cáp vào máy tính** (máy của chủ app): `tools\phone.ps1 shell` (hoặc `install`) chạy
   `files/tbn_start.sh` mà app ghi sẵn. Không cần thao tác trên điện thoại. Shell sống tới khi khởi động lại máy.
2. **Ghép nối gỡ lỗi không dây trong app** (để đưa APK cho máy khác, không cần máy tính): bước 3 trong Thiết lập,
   chỉ hiện khi chưa có shell và chưa ghép nối. Quyền "mạng cục bộ" chỉ xin khi bấm "Bắt đầu ghép nối".
   Đã ghép nối thì sau khi khởi động lại app tự bật gỡ lỗi không dây và tự lấy lại shell.

## 2b. Build, cài và lấy log (cắm cáp USB)
Cắm cáp USB (bật Gỡ lỗi USB). Chạy trong thư mục `ThongBaoNhanh`:
```
powershell -ExecutionPolicy Bypass -File tools\phone.ps1 install   # build release + cài đè + cấp quyền shell
powershell -ExecutionPolicy Bypass -File tools\phone.ps1 shell     # chỉ cấp quyền shell (vd. sau khi khởi động lại máy)
powershell -ExecutionPolicy Bypass -File tools\phone.ps1 logs      # kéo log về device-logs\<thời gian>\
powershell -ExecutionPolicy Bypass -File tools\phone.ps1 all       # install rồi logs
```
- vivo hỏi xác nhận khi cài qua USB: bấm "Cho phép" trên điện thoại (không bấm thì báo `INSTALL_FAILED_ABORTED`).
- `install` xoá APK cũ trong `release/`, chỉ giữ bản mới nhất.
- Script ghi nhớ serial máy vào `tools/.device` (không commit) và cảnh báo nếu lần sau là máy khác.
- Log của app nằm ở `/sdcard/Android/data/com.hung.thongbaonhanh/files/`:
  `logs/YYYY-MM-DD.jsonl` (sự kiện), `snapshot.json` (trạng thái từng app, kết quả từng bước, FCM, thiết bị),
  `gcm_dump.txt` (dump GcmService để chỉnh bộ phân tích FCM).
- `logs` còn lấy thêm: `deviceidle.txt`, `gcm_from_pc.txt`, `processes.txt` (có `tbn_shell` = shell nền đang sống),
  `batterystats.txt`, `logcat.txt`.
- **Phiên sau (Claude):** chạy `logs`, đọc `device-logs/<mới nhất>/`, đối chiếu mục 4, sửa code, tăng
  `versionCode` + `versionName` (`YYYY.MM.DD.N`), chạy `install`.

## 3. Cấu trúc code (`app/src/main/java/com/hung/thongbaonhanh/`)
| File | Việc |
|---|---|
| `adb/AdbKeys.kt` | Khoá RSA + chứng chỉ ADB, mã hoá bằng Android Keystore |
| `adb/AdbMgr.kt` | Kết nối ADB TLS (libadb-android), chạy lệnh qua `shell:` |
| `adb/PairingService.kt` | Tìm cổng ghép nối bằng mDNS, nhập mã trên thông báo |
| `shell/ShellServer.kt` | Tiến trình nền quyền shell (`app_process`), nghe 127.0.0.1, token |
| `shell/Shell.kt` | Chạy lệnh: shell nền → ADB trực tiếp → xếp hàng; khởi động lại shell nền khi có Wi-Fi |
| `opt/Optimizer.kt` | Áp dụng / đọc lại / khôi phục từng bước cho từng app và bộ Google |
| `opt/Vivo.kt` | Dò tự khởi chạy vivo (chỉ đọc), mở màn hình cài đặt vivo |
| `fcm/FcmMonitor.kt` | Đọc trạng thái FCM, heartbeat khi mất kết nối, kiểm tra cổng 5228/443 |
| `service/KeeperService.kt` | Foreground service theo sự kiện + alarm 30/15 phút |
| `core/LogBook.kt` | Log JSONL, 14 ngày / 5 MB, xuất file |
| `ui/*` | Thiết lập, màn hình chính, chẩn đoán |

## 4. Cần xác minh trên máy thật (thứ tự thử)
1. **Ghép nối** qua ô trả lời trên thông báo, rồi app tự kết nối ADB và khởi động shell nền (Chẩn đoán → "Shell nền: đang chạy").
2. **Shell nền sống trên 4G:** tắt Wi-Fi, bật/tắt một app, nhãn phải là "Đã tối ưu" chứ không phải "Đang chờ Wi-Fi".
3. **Sau reboot:** có Wi-Fi thì app tự bật lại gỡ lỗi không dây và kết nối (cần đã tích "Luôn cho phép trên mạng này").
4. **Định dạng dump GcmService:** Chẩn đoán → "Xem dump FCM" → sao chép gửi lại. Bộ phân tích trạng thái FCM đang viết theo
   kiểu chịu lỗi; nếu trạng thái luôn "Chưa rõ" thì cần chỉnh theo dump thật.
5. **Tự khởi chạy vivo:** log có dòng `vivo_autostart_probe`. Gửi log để xác minh ý nghĩa `currentstate`, sau đó mới
   bật ghi bằng lệnh.
6. Lệnh nào bị OriginOS chặn sẽ hiện "Bị chặn" trong chi tiết app (bấm vào app).

## 5. Đo trước / sau (ntfy)
1. Cài **ntfy** từ Play Store, đăng ký một topic ngẫu nhiên (vd. `tbn-test-<chuỗi ngẫu nhiên>`).
2. Tắt màn hình điện thoại, chờ 30 phút.
3. Từ máy tính: `curl -d "gui luc $(date +%H:%M:%S)" ntfy.sh/<topic>`
4. Ghi giờ thông báo hiện trên điện thoại. Làm vài lần, trước và sau khi bật tối ưu cho ntfy.
5. Tin bị trễ/mất: bấm "Bị mất thông báo" trong app để ghi vào log, rồi "Xuất log".

## 5b. Phát hiện trên máy thật (vivo X300 Pro V2502A, Android 17, OriginOS 7)
- **Không bật được Gỡ lỗi không dây** khi `development_settings_enabled = 0`, dù Gỡ lỗi USB (`adb_enabled`) vẫn bật.
  Hệ thống mở cổng TLS rồi tắt sau khoảng 30 ms. Sửa bằng `settings put global development_settings_enabled 1`;
  từ bản .3 app tự đặt cờ này trước khi bật lại gỡ lỗi không dây.
- Máy tính đã được cấp quyền qua USB thì `adb connect <ip>:<port>` qua Wi-Fi được luôn, không cần `pair`.
- `ACCESS_LOCAL_NETWORK` là quyền runtime trên Android 17; thiếu nó thì NsdManager (mDNS) lỗi mã 7. App tự xin và tự cấp.
- Khởi động shell nền: phải dùng dịch vụ `shell:` (pty), `trap '' HUP; nohup setsid app_process ...`, giữ luồng 3 giây.
  Token truyền qua file trong `Android/data/<pkg>/files` (adbd ghi câu lệnh vào logcat).
- Tự khởi chạy / pin nền của vivo: provider đọc được nhưng không ghi được và không phản ánh trạng thái thật;
  app điều khiển màn hình cài đặt bằng `uiautomator dump` + `input tap` (`VivoAuto.kt`).
- Trạng thái FCM: đọc dòng `connected=` ở đầu dump GcmService; không có tiến trình `gms.persistent` riêng.
- **Gỡ app tự trả cài đặt (bản .14):** app gửi kịch bản khôi phục cho shell nền (`/data/local/tmp/tbn_restore.sh`).
  Khi APK biến mất, shell nền kiểm tra `pm path`: còn gói (cập nhật) thì chỉ thoát; hết gói (gỡ) thì chạy kịch bản,
  xoá `/data/local/tmp/tbn_*` rồi thoát. Đã thử: cập nhật giữ nguyên cài đặt; gỡ mô phỏng (gói giả) chạy kịch bản.
  Không trả lại được tự khởi chạy / pin nền của vivo (cần màn hình). Nút "Gỡ bỏ" trong Chẩn đoán đã bỏ.

## 5c. Vấn đề còn mở (dừng ở bản .28, 2026-12-27)
- **Tự động hoá màn hình vivo (tự khởi chạy, pin nền) chậm và chưa ổn định:** `uiautomator dump` mất 2–40 giây
  (chờ màn hình đứng yên). Đã bỏ Toast lặp lại (.27) vì làm dump treo. Vivo chặn quyền cửa sổ nổi qua shell.
- **Bản .28 chuyển xử lý sang luồng nền** (`Dispatchers.IO`): trước đó chạy trên luồng giao diện, OriginOS hoãn
  khi app ở dưới nền nên đứng yên tới khi người dùng bấm Back. Đã thấy chạy không cần Back, chưa kiểm chứng đủ.
- Người dùng chạm màn hình lúc đang tự động hoá làm đọc nhầm trang; trang pin nền giờ bắt buộc đúng tên app mới chọn.
- appops RUN_IN_BACKGROUND/RUN_ANY_IN_BACKGROUND: vivo giữ "default" với một số app (1.1.1.1) — coi là không hạn chế.
  AUTO_REVOKE không nhận với một số app — đánh dấu "bỏ qua".
- Chưa thử trọn: xoá app để kiểm tra kịch bản khôi phục (đã mô phỏng được; có một lần thật ở bản .16 chạy đúng).
- Hàng đợi xử lý một app một lúc; tắt nhiều app liền nhau phải chờ (mỗi app cần mở màn hình vivo để trả tự khởi chạy).

## 6. Những gì không làm được khi không root (đã ghi rõ trong app)
- Không biến GMS thành ứng dụng đặc quyền (priv-app): các quyền đặc quyền GMS bị thiếu chỉ hiển thị, không cấp được.
- Không "khởi động lại" tiến trình `gms.persistent` an toàn bằng quyền shell (shell không kill được tiến trình
  của uid khác; `force-stop` GMS quá rộng). Khi mất kết nối chỉ gửi heartbeat.
- Tự khởi chạy vivo: chưa đặt bằng lệnh (xem 4.5).

## 7. Chưa làm / ý tưởng sau
- Nếu xác minh được bảng tự khởi chạy vivo: bật ghi bằng lệnh (đọc lại + trả về khi tắt).
- Chỉnh bộ phân tích dump FCM theo máy thật.
