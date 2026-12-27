# Prompt: App tối ưu nhận thông báo cho vivo nội địa (bản đã gộp đề xuất)

> Bản gốc: `prompt-app-notification.md` (Downloads). Bản này gộp thêm các đề xuất đã thống nhất ngày 2026-12-27
> (đánh dấu **[mới]**).

## Vai trò và mục tiêu
Viết app Android (Kotlin, Jetpack Compose) giúp các app được chọn nhận push notification nhanh và ổn định trên
**vivo X300 Pro ROM nội địa (OriginOS), không root**. Người dùng chỉ bật/tắt từng app.

**Mục tiêu thực tế:** nhanh gần mức tối đa, hao pin thêm ít nhất có thể. Không hứa đảm bảo 100%.

## Nguyên tắc
- Chỉ **một app**, không bắt cài Shizuku hay app phụ.
- Người dùng thao tác ít nhất có thể; bật một app là áp dụng ngay cấu hình tốt nhất.
- Chỉ nới giới hạn cho app được bật, chính app này và **bộ Google (Play services, Google Services Framework, Play Store)** **[mới]**.
- Không wake lock giữ máy thức liên tục. Không dùng quyền Trợ năng.
- Lệnh nào bị ROM chặn thì báo rõ, không hiển thị là thành công.

## Kết nối ADB ngay trong app
- Ghép nối qua gỡ lỗi không dây của chính máy, thư viện `libadb-android` (giấy phép kép GPL-3.0-or-later / **Apache-2.0**, dùng theo Apache-2.0).
- Tìm cổng bằng mDNS. Nhập mã 6 số qua ô trả lời trên thông báo của app.
- Lưu khoá ghép nối an toàn (khoá RSA mã hoá bằng khoá AES trong Android Keystore).
- Tự cấp `WRITE_SECURE_SETTINGS` (bật lại gỡ lỗi không dây sau reboot) và `DUMP`.
- **[mới] Tiến trình shell nền (cách của Shizuku, nhúng trong app):** dùng ADB để khởi động `app_process` với quyền
  `shell`. Tiến trình này sống tới khi reboot, kể cả khi rời Wi-Fi / tắt gỡ lỗi không dây, nên trên 4G vẫn chạy
  được lệnh. Chỉ nghe `127.0.0.1`, mỗi yêu cầu kèm token bí mật; tự thoát khi APK bị gỡ/cập nhật.
- Chỉ cần Wi-Fi: lần đầu, và sau mỗi lần reboot (hoặc khi tiến trình nền bị diệt).
- Thay đổi mới khi không có shell được xếp hàng, chạy khi có Wi-Fi.
- Kiểm tra tên gói trước khi ghép vào lệnh shell. Không nhận lệnh từ app khác.

## Thiết lập lần đầu
Mỗi bước một nút mở đúng màn hình, xong thì tự hiện ✓. Ghi rõ: máy có thể tốn pin hơn một chút.
1. Bật Google Play services.
2. Cho phép thông báo cho app này (đưa lên trước ghép nối vì cần ô trả lời trên thông báo).
3. Bật tuỳ chọn nhà phát triển và gỡ lỗi không dây — **[mới]** tích "Luôn cho phép trên mạng này".
4. Ghép nối bằng mã.
5. Bật tự khởi chạy và pin nền cho app này.

## Màn hình chính
- Đầu trang: trạng thái FCM, kết nối ADB / shell nền, chọn Cân bằng / Nhanh tối đa.
- Danh sách app có khai báo nhận FCM (`com.google.android.c2dm.intent.RECEIVE`), icon, tìm kiếm, "Hiện tất cả app".
- Mỗi app một công tắc và nhãn: "Đã tối ưu", "Đang chờ Wi-Fi", "Cần bật tự khởi chạy" (kèm nút mở), "Lỗi".
- Nút "Bị mất thông báo" và "Xuất log". Giao diện tiếng Việt.
- **[mới] Màn hình Chẩn đoán:** phiên bản GMS/GSF/Play Store, thiết bị đã đăng ký GSF chưa, quyền đặc quyền GMS bị
  thiếu, kết quả tối ưu bộ Google, kiểm tra mạng `mtalk.google.com` cổng 5228/443, xem dump GcmService,
  nút mở cài đặt thông báo của OriginOS, "Gỡ toàn bộ tối ưu".

## Khi bật một app
Lưu giá trị cũ, đặt, đọc lại xác nhận từng bước:
- `dumpsys deviceidle whitelist +<gói>`
- `cmd appops set <gói> RUN_IN_BACKGROUND allow`, `RUN_ANY_IN_BACKGROUND allow`
- `pm grant <gói> android.permission.POST_NOTIFICATIONS` (nếu app khai báo)
- `am set-standby-bucket <gói> active` — **[mới]** đặt lại định kỳ (6 giờ) vì hệ thống tự hạ.
- **[mới]** `cmd netpolicy add restrict-background-whitelist <uid>` (miễn Tiết kiệm dữ liệu)
- **[mới]** `cmd appops set <gói> AUTO_REVOKE_PERMISSIONS_IF_UNUSED ignore`
- **[mới]** `cmd app_hibernation set-state <gói> false`
- Không tắt cached-app freezer (ảnh hưởng toàn máy).

**Khi tắt:** trả đúng giá trị cũ.

Tự khởi chạy của vivo: dò content provider `com.vivo.permissionmanager` bằng `content query`. Chưa ghi bằng lệnh
cho tới khi xác minh được ý nghĩa giá trị (ghi ngược sẽ tắt tự khởi chạy); hiện chỉ đọc + ghi log, và mở đúng
màn hình cài đặt.

## Giữ kết nối FCM
- Sự kiện: đổi mạng, mở màn hình, thoát Doze, khởi động lại máy, cập nhật app.
- Kiểm tra: tiến trình `com.google.android.gms.persistent` và `dumpsys activity service com.google.android.gms/.gcm.GcmService`.
- Chỉ khi mất kết nối mới gửi `MCS_HEARTBEAT` và `GTALK_HEARTBEAT` (**[mới]** gửi từ shell nền, đáng tin hơn gửi từ app).
- Play services bị tắt thì bật lại (`pm enable`).
- Không đọc được trạng thái: thử bằng quyền `DUMP` của app; vẫn không được thì heartbeat theo sự kiện, tối đa 1 lần / 5 phút.
- **Cân bằng (mặc định):** theo sự kiện, kiểm tra dự phòng 30 phút. **Nhanh tối đa:** 15 phút.
- Foreground service (`specialUse`) + thông báo thường trực mức thấp.
- Sau reboot hoặc cập nhật hệ thống: kiểm tra và áp dụng lại; bước nào bị reset thì ghi log.

## Log
Phiên bản app, Android, OriginOS, Play services; FCM mất/nối lại, thời lượng, mạng, màn hình, Doze; heartbeat;
mỗi lệnh (thành công / bị chặn / bị reset); app hoặc shell nền bị tắt (kèm lý do thoát tiến trình), reboot, CPU của
app, pin; báo cáo "Bị mất thông báo". **Không ghi** nội dung thông báo, tên người gửi, khoá ghép nối, mã ghép nối.
Giữ 14 ngày, tối đa 5 MB, xuất thành một file.

## Đo hiệu quả [mới]
Dùng **ntfy** (mã nguồn mở, bản Play Store đi qua FCM): gửi tin bằng `curl` từ máy tính khi điện thoại tắt màn hình
30 phút, so giờ gửi / giờ nhận, trước và sau khi bật tối ưu. Pin: so `% pin` trong log theo thời gian.

## Tiêu chí đạt
- Sau thiết lập, bật/tắt app không cần vào Cài đặt (trừ tự khởi chạy nếu ROM bắt buộc).
- Tắt app thì cài đặt trở về như cũ.
- Sau reboot có Wi-Fi, app tự kết nối lại.
- So sánh trước/sau: độ trễ và pin.

Yêu cầu nào không làm được trên máy không root: nói rõ, đề xuất thay thế, không giả lập.
