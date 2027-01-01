# Bản Desktop (Windows / macOS) — mô tả & hướng dẫn dựng macOS

Tài liệu này mô tả **bản desktop** của app Chấm Công (đã chạy được trên **Windows**)
và cách **dựng + chạy bản macOS** từ cùng source. Mang file này + source lên máy Mac,
làm theo phần "Chạy trên macOS" là build được.

> Nguyên tắc: **code / flow / API dùng CHUNG** với bản mobile. Chỉ **giao diện desktop
> khác hẳn** (cửa sổ nhỏ gọn + đổi view). Không sửa logic clock/auto/API khi làm macOS.

---

## 1. Yêu cầu giao diện desktop (đã chốt)

- **Mở app = một cửa sổ siêu nhỏ gọn**, hiển thị đúng **giao diện "widget nhỏ"**.
- Có **nút `[ ]`** (biểu tượng ô vuông, "option view") để chọn **4 giao diện**; mỗi lần
  đổi thì **cửa sổ tự đổi kích thước** cho khớp:

  | View | Nội dung | Cỡ cửa sổ |
  |------|----------|-----------|
  | **Widget nhỏ** | 1 nút Clock động + nhãn `In hh:mm`, `Out hh:mm`, nhãn **Tổng** | 300 × 230 |
  | **Widget vừa – tuần** | nút Clock + nhãn **Tổng** + lịch TUẦN (CN→T7) + chi tiết ngày chọn | 400 × 380 |
  | **Widget lớn – tháng** | nút Clock + nhãn **Tổng** + lịch THÁNG + chi tiết ngày chọn | 440 × 560 |
  | **Đầy đủ – mobile** | nguyên trang mobile (clock, params, lịch sử, Attendance, cài đặt…) | 460 × 700 |

- **Nhãn "Tổng"** (cả 3 view widget nhỏ/tuần/tháng): định dạng `Tổng: {local} - {API}`.
  - **local** (giờ máy): tính từ **giờ vào đầu tiên → giờ ra cuối** trong ngày (hoặc tới
    hiện tại nếu đang trong ca) — in **đậm + cỡ chữ to hơn**.
  - **API**: `today.workedMinutes` BE trả — font **thường**. Hai giá trị để **đối chiếu**
    (BE có thể lệch do lỗi phiên trùng — xem README/Attendance).

- **1 nút Clock động** (giống app mobile & widget Android):
  - chưa in → **Clock In** (xanh lá) · đang trong ca → **Clock Out** (cam)
  - hết lượt trong ngày (BE trả 400 "clocked in and out…") → nút xám **"Đã clock hôm nay"** (disable)
- **Lịch tuần/tháng**:
  - **Hôm nay** = vòng tròn **tô xanh lá nhẹ** (`#C8E6C9`), số ngày chữ xanh đậm (`#1B5E20`).
  - **Ngày đang chọn** (khác hôm nay) = vòng tròn **chỉ viền 2px** (`#0D47A1`), không tô.
  - Màu trạng thái ngày: đủ `#2E9E4F` (xanh) · thiếu out `#F57C00` (cam) · thiếu in
    `#F9A825` (vàng) · thiếu cả 2 `#E53935` (đỏ) · cuối tuần/tương lai xám.
  - Bấm một ngày → hiện **chi tiết** phía dưới: `dd/MM · In hh:mm · Out hh:mm`
    (đủ → chữ xanh, thiếu → chữ đỏ).
- **Tiêu đề** hiển thị ngày hôm nay: "Chấm công ngày dd/MM/yyyy" (theo đồng hồ máy).
- **Lấy mốc thời gian theo đồng hồ máy** → qua nửa đêm là tính ngày mới.

---

## 2. Auto chấm công (giống mobile, KHÔNG nền)

- **Không có timer nền / không đánh thức máy / không giữ app sống** (tránh tốn pin).
- Auto chỉ chạy **khi app đang mở**:
  - kiểm tra mỗi khi **sang phút mới** (bám đồng hồ hiển thị 1 giây, chỉ chạy khi cửa sổ mở),
  - và **bù ngay khi cửa sổ được focus lại** (`WindowListener.onWindowFocus` ở desktop /
    `AppLifecycleState.resumed` ở mobile).
- App tắt → auto không chạy (đã chấp nhận). Giờ clock in/out random trong khung cấu hình
  (mặc định IN 09:00–09:30, OUT 17:30–18:00), T2–T6.

---

## 3. Kiến trúc dùng chung

- Logic & API: `lib/core/` — `BlazeupApi` (login/OTP, `clock`, `todayStatusFull`, `history`),
  `AutoClock`, `AppSettings`, `widget_sync` (chỉ dùng cho widget Android).
- Mobile UI: `lib/ui/home_page.dart` (trang đầy đủ), `history_page.dart`, `settings_page.dart`,
  `login_page.dart`, `qr_scan_page.dart`, **`attendance_page.dart`** (đối chiếu BE ↔ Local).
- **Trang Attendance** (`attendance_page.dart`): lấy `historyRaw` + `todaySummaryRaw` của BE,
  so **giờ/tổng BE** với **giờ/tổng Local**, cảnh báo **ngày lỗi** (phiên mở trùng / chồng
  lấn / treo qua đêm). Có **bộ chọn 3 chế độ nút Clock** đặt **sau nhãn cảnh báo đỏ**:
  - `today` (mặc định) — chỉ tính phiên mở **bắt đầu hôm nay** (lọc phiên treo qua đêm).
  - `be` — theo nguyên trạng `currentSession` của BE.
  - `closeAll` — Clock Out lặp tới khi BE hết phiên mở (`clockOutAll`).
  - Kèm **1 nút riêng** "Chạy chế độ … ngay" (`_runMode`) chạy chế độ đang chọn tức thì —
    hàm độc lập với nút Clock ở home/widget.
  - **Widget ngoài (Android) LUÔN dùng `today`**; bộ chọn be/closeAll chỉ áp cho app/desktop.
  - **Bộ chọn 3 chế độ CHỈ hiện khi hôm nay thật sự có lỗi** (`dupOpen || carryOver ||
    mismatch`). Hôm nay bình thường → ẩn (đỡ rối).
  - **Lịch sử thô có collapse/expand theo NGÀY**: record gom theo ngày, mỗi ngày 1 header bấm
    được (chevron ▸/▾ + ngày + số bản ghi; ngày lỗi có ⚠ đỏ) để đóng/mở; thêm nút **thu gọn/
    mở tất cả** (`unfold_less/unfold_more`) ở góc tiêu đề. Mặc định mở hết.
- **Lịch tháng — ô của tháng khác để TRỐNG hẳn** (không nhầm dòng chung 2 tháng):
  - `history_page.dart` (TableCalendar): chặn ở **MỌI builder** (default/today/selected/outside)
    — ngày `day.month != focused.month` → `SizedBox.shrink()`. Lý do: TableCalendar gọi
    `todayBuilder`/`selectedBuilder` cho hôm nay/đang chọn **kể cả khi rơi vào tháng khác**
    (không qua `outsideBuilder`), nên "mùng 1 tháng sau" từng hiện kèm vòng "hôm nay".
  - `desktop_shell.dart` (`_dayCell`) + widget Android (`ClockWidgetProvider.paintCell`): ô
    `outside` cũng để trống hẳn.
- **Màn Lịch sử — chi tiết ngày gọn 1 dòng**: ngày `Tx, dd/MM/yyyy` cỡ nhỏ + ép 1 dòng, dòng
  `In · Out` 1 dòng, nhãn phải đổi **"Đã clock in & out" → "Đã clocked"** + ép 1 dòng.
- **Đăng xuất**: `BlazeupApi.logout()` xoá token + email + mật khẩu + tenant + phiên đã lưu
  (secure storage). Nút **"Đăng xuất"** ở **cuối trang Cài đặt** (kèm mục Account hiển thị
  email/tenant đang đăng nhập). Trên **desktop**, sau khi logout cửa sổ **phóng lại cỡ login
  440×720 + center + title "Chấm Công"**, rồi về `LoginPage`. Logout **dọn sạch MỌI dữ liệu
  account-scoped** để **không dính state của tài khoản trước**:
  - **cờ local `clockLimitDate`** (hết lượt clock hôm nay)
  - **`imageFileKey` + `imageName`** (ảnh đã upload của account cũ — sai tenant)
  - **`AutoClock.instance.reset()`** (xoá `auto_clock_state`: cờ "đã auto-clock hôm nay" + log)
  - **`resetClockWidget()`** (xoá giờ/trạng thái/lịch của widget ngoài)
  > **Lưu ý dữ liệu theo máy**: phiên lưu ở **Keychain/Keystore/Credential Locker của từng
  > máy** → **không đồng bộ** giữa Windows/macOS/điện thoại. Nếu desktop hiện **sai tài khoản
  > / không có data**, dùng **Đăng xuất** rồi đăng nhập lại đúng tài khoản.
- **Giữ đăng nhập lâu dài (refresh token) — login 1 lần, không bị đá ra**:
  - BE trả cho mobile **ngay trong body đăng nhập** 2 giá trị app phải lưu: **`refreshToken`**
    (sống ~30 ngày, **tự xoay vòng** mỗi lần dùng) và **`sessionId`**. `BlazeupApi`:
    `login()` lưu cả 2; `_save()`/`restore()` đọc/ghi chúng cùng `blazeup_session`.
  - Thêm **`refreshAccessToken()`**: `POST /auth-api/refresh-access-token` với
    `{refreshToken, sessionId}` → access token mới **KHÔNG cần nhập lại mã 2FA**; lưu lại
    refresh token + sessionId **mới** (BE xoay vòng).
  - `restore()` (mở app + widget nền) và **mọi call gặp 401** → **ưu tiên gia hạn bằng refresh
    token** trước; chỉ khi refresh hỏng mới đăng nhập lại bằng mật khẩu (`quickLogin`).
  - Root cause cũ: chỉ lưu `accessToken` (sống 24h); hết hạn phải login lại → tài khoản bật
    **2FA Authenticator** luôn đòi mã → bị đá ra login. Refresh token đi vòng qua 2FA.
  - `logout()` xoá luôn `refreshToken` + `sessionId`. **Đổi máy/đổi account → vẫn cần login
    lại 1 lần** (refresh token lưu theo máy, không đồng bộ).
- **Ưu tiên data BE cho nút khóa "Đã clock hôm nay"**: khi ĐÃ tải được trạng thái hôm nay từ
  BE → **chỉ xét BE** (`completedToday >= kDailyClockLimit`), **bỏ qua cờ local**; chỉ khi
  **chưa có data BE** (offline/chưa tải) mới tạm dùng cờ `clockLimitDate`. Áp dụng **đồng
  nhất** cho home (`home_page.dart`), desktop (`desktop_shell.dart `_limitReached``), và
  widget (`widget_sync.dart`). → tránh kẹt trạng thái của **tài khoản/ngày trước**, luôn khớp
  web. **Lấy mốc ngày theo đồng hồ máy.**
- **Widget ngoài (Android) — tiết kiệm pin, KHÔNG listening định kỳ**:
  - **Không có timer/poll cả ngày**: `updatePeriodMillis = 0` (tắt nhịp cập nhật 30' của OS).
  - **Tự lật ngày**: 1 alarm **00:00** (`setAndAllowWhileIdle`, chỉ vẽ lại, không gọi mạng,
    không giữ app sống) + **self-heal**: `render()` đóng mốc `clock_data_day`; nếu dữ liệu thuộc
    ngày cũ → vẽ trạng thái **ngày mới** (Clock In, giờ trống) ngay khi widget được vẽ lại
    (mở khoá/chạm/refresh). Máy chặn nền gắt (vivo): alarm có thể không nổ → ngày lật khi
    có 1 lần vẽ lại (mở khoá/chạm/refresh/mở app).
  - **Nút ↻ Refresh** (góc phải-trên header): gọi BE lấy trạng thái + lịch mới nhất **không
    mở app** (`ACTION_REFRESH` → Dart `chamcong://refresh`). Dùng cờ RIÊNG `refresh_busy`
    (↻→"…" khi đang tải, có timeout) — **không đụng** trạng thái nút Clock. Khi bấm, nếu nút
    Clock đang kẹt `clock_busy` cũ (> `BUSY_TIMEOUT_MS`) thì gỡ kẹt luôn.
  - **Chống kẹt "Đang gửi..." khi clock từ widget** (vivo kill isolate nền sau HTTP):
    `clockWidgetBackground` nhả busy + ghi trạng thái **optimistic** (IN→`in`, OUT→`none`) +
    `updateWidget()` **ngay khi HTTP trả về**, đưa `_setWidgetBusy(false)` vào **`finally`**
    (luôn chạy), và đẩy `bgLog` (path_provider — chậm trên isolate nền) xuống **sau** đường
    critical. Trần `BUSY_TIMEOUT_MS = 30s` → nút tự nhả khi được vẽ lại; backup bằng nút ↻.
  - Header: **phần ngày `dd/MM/yyyy` in đậm** (spannable), lấy theo đồng hồ máy.
  - *(Desktop Windows/macOS không có widget OS — dùng các view trong app; refresh bằng mở lại
    view / đăng nhập, dữ liệu lấy trực tiếp từ BE.)*
- **Desktop UI: `lib/ui/desktop_shell.dart`** — `DesktopShell` + enum `DeskView`
  (small/week/month/full), dùng `window_manager` để đổi cỡ cửa sổ. View "full" nhúng lại
  `HomePage` và truyền nút `[ ]` qua tham số `HomePage(extraActions: [...])` để nút nằm
  **trong AppBar** (không nổi đè).
- `lib/main.dart`:
  - `registerInteractivityCallback` cho widget **chỉ khi** `Platform.isAndroid || isIOS`.
  - Nếu là desktop (`Windows/macOS/Linux`): `windowManager.ensureInitialized()` + mở cửa sổ
    cỡ login (440×720), rồi sau khi đăng nhập hiện `DesktopShell`; mobile hiện `HomePage`.

---

## 4. Chạy trên macOS

### 4.1. Thêm nền tảng macOS (nếu thư mục `macos/` chưa có)
```bash
flutter create --platforms=macos .
flutter pub get
```

### 4.2. Entitlements & Info.plist (QUAN TRỌNG — app macOS chạy sandbox)
Sửa 2 file `macos/Runner/DebugProfile.entitlements` và `macos/Runner/Release.entitlements`,
thêm:
```xml
<key>com.apple.security.network.client</key>
<true/>                      <!-- BẮT BUỘC: không có thì KHÔNG gọi được API -->
<key>com.apple.security.files.user-selected.read-only</key>
<true/>                      <!-- chọn ảnh chân dung (image_picker) -->
<key>com.apple.security.device.camera</key>
<true/>                      <!-- quét QR (mobile_scanner), nếu dùng -->
<key>com.apple.security.personal-information.location</key>
<true/>                      <!-- lấy GPS hiện tại (geolocator), nếu dùng -->
```
Thêm vào `macos/Runner/Info.plist` các mô tả quyền:
```xml
<key>NSLocationWhenInUseUsageDescription</key>
<string>Lấy vị trí để chấm công</string>
<key>NSCameraUsageDescription</key>
<string>Quét mã QR để chấm công</string>
```
> Nếu không dùng camera/GPS trên macOS thì bỏ các entitlement/khoá tương ứng.
> **Riêng `network.client` là bắt buộc** cho mọi lời gọi API.

### 4.3. Build & chạy
```bash
flutter run -d macos          # chạy thử
# hoặc
flutter build macos           # ra app trong build/macos/Build/Products/Release/
```

### 4.4. Hỗ trợ plugin trên macOS
| Plugin | macOS | Ghi chú |
|--------|:---:|---|
| http, path_provider, flutter_secure_storage | ✅ | storage dùng Keychain |
| window_manager | ✅ | đổi cỡ/di chuyển cửa sổ |
| flutter_local_notifications | ✅ | cần quyền thông báo |
| geolocator | ✅ | cần entitlement location + Info.plist |
| image_picker | ✅ | mở hộp chọn file |
| mobile_scanner | ⚠️ | cần camera + entitlement; kiểm tra lại |
| geocoding | ⚠️ | kiểm tra: nếu không có, `_updateAddress` tự bỏ qua (đã try/catch) |
| table_calendar | ✅ | thuần Dart |
| home_widget | — | **không dùng trên desktop** (đã guard `isAndroid/isIOS`) |

> Mọi chỗ gọi plugin không hỗ trợ đều đã bọc `try/catch` (địa chỉ reverse-geocode, widget sync)
> nên thiếu plugin chỉ mất tính năng phụ, **không crash**.

### 4.5. (Tuỳ chọn) Cửa sổ nổi trên cùng như widget
Nếu muốn cửa sổ nhỏ "nổi" như widget thật: trong `DesktopShell._applyView` thêm
`await windowManager.setAlwaysOnTop(true)` cho view small/week/month (hiện đang **tắt**).

---

## 5. Cần kiểm tra khi chạy macOS (checklist)
- [ ] Đăng nhập (email + mật khẩu + **OTP Authenticator**) được không.
- [ ] Mở app ra **widget nhỏ**, nút `[ ]` đổi đủ 4 view, cửa sổ đổi cỡ đúng.
- [ ] Nút Clock gọi API thật (IN/OUT), trạng thái + nhãn giờ cập nhật.
- [ ] Hết lượt trong ngày → nút xám "Đã clock hôm nay".
- [ ] Nhãn **Tổng** hiện đủ ở cả 3 view (nhỏ/tuần/tháng), local đậm+to, API thường.
- [ ] Lịch tuần/tháng: hôm nay tròn xanh, ngày chọn tròn viền, màu trạng thái, chi tiết In/Out.
- [ ] Trang **Attendance** mở được, đối chiếu BE ↔ Local, bộ chọn 3 chế độ + nút "Chạy … ngay".
- [ ] **Giữ đăng nhập**: login 1 lần (có 2FA) → đóng/mở lại app nhiều lần, để qua hạn token →
      **vẫn vào thẳng**, không hỏi đăng nhập lại (refresh token gia hạn im lặng).
- [ ] **Lịch tháng**: lùi về tháng trước/sau → ô của tháng khác (dòng chung) **để trống hẳn**,
      không hiện số (kể cả "mùng 1 hôm nay").
- [ ] **Đăng xuất** ở cuối Cài đặt: về LoginPage, cửa sổ phóng lại cỡ login; đăng nhập lại OK.
- [ ] **Đổi tài khoản**: logout tài khoản A (đã clock đủ) → login tài khoản B (chưa clock) →
      nút phải là **Clock In**, data/giờ đúng của B (không kẹt "Đã clock hôm nay" của A).
- [ ] Kéo/thu nhỏ/đóng cửa sổ bình thường (title bar không bị mất).
- [ ] Auto: bật switch, tới khung giờ + app đang mở → tự clock; app tắt thì không.

---

## 6. Ghi chú môi trường Windows (đã làm)
- Cần **Developer Mode** (symlink plugin) + Visual Studio Build Tools 2022 với workload
  **Desktop development with C++** (MSVC, CMake, Windows SDK) và component **C++ ATL/MFC**
  (cho `flutter_secure_storage_windows`, cần `atlstr.h`).
- Build: `flutter build windows` → `build/windows/x64/runner/.../chamcong_test.exe`.
