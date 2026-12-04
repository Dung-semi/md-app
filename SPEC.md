# MD — Đặc tả dự án (SPEC.md)

> Tên app: **MD** (người dùng đã chốt). Logo: xem Mục 18.
> Ngày chốt đặc tả: 2026-12-03. Người dùng: sinh viên, làm một mình, dùng Claude Code để vibe coding.
> Sửa 2026-12-03 (người dùng đồng ý): dùng publishable/secret key thay anon/service_role; xóa file Storage qua Storage API; xác minh nhà phát triển Android khi phát hành APK; package name riêng; thư mục dự án ở `C:\dev\md-app` (ngoài OneDrive); cập nhật hạn mức Supabase; PostGIS bật bằng migration.

---

## 0. Đọc trước — dành cho Claude Code

- Tài liệu này là **nguồn sự thật duy nhất**. Khi code và SPEC mâu thuẫn, SPEC đúng; nếu bạn thấy SPEC sai hoặc thiếu, **hỏi người dùng** rồi sửa SPEC trước khi sửa code.
- Làm **từng giai đoạn một** (Mục 13). Không nhảy giai đoạn. Cuối mỗi giai đoạn: chạy kiểm tra, cập nhật `PROGRESS.md`, commit git, rồi liệt kê cho người dùng những gì cần thử trên điện thoại.
- Người dùng dùng gói Claude Pro nên có thể hết lượt giữa chừng. Vì vậy **commit nhỏ và thường xuyên**, ghi rõ trong `PROGRESS.md` đang dở ở đâu để phiên sau làm tiếp.
- Giao tiếp với người dùng bằng **tiếng Việt**, ngắn gọn. Code, tên biến, commit message bằng tiếng Anh. Mọi chữ hiện trên giao diện app bằng **tiếng Việt**.
- Những bước **chỉ người dùng làm được** (tạo tài khoản Supabase/Firebase, bấm cho phép trên điện thoại, cắm cáp…) thì dừng lại, hướng dẫn từng bước rõ ràng, chờ người dùng báo xong.
- Các mục đánh dấu **[BẮT BUỘC]** là yêu cầu cứng. Các mục đánh dấu **[GỢI Ý]** bạn được chọn cách khác nếu có lý do, nhưng ghi lý do vào `PROGRESS.md`.

---

## 1. Mục đích và bối cảnh

**Ý tưởng:** một mạng xã hội ảnh công khai, chụp nhanh và tự nhiên như Locket, nhưng mỗi ảnh được **ghim đúng vị trí chụp trên bản đồ**. Người khác mở bản đồ, bấm vào một chỗ là xem được ảnh những người đã tới trước (phong cảnh, quán ăn, đông hay vắng…) để tham khảo trước khi đi.

**Vì sao làm:**
- Hướng tới cộng đồng người thích đi dạo, đi du lịch.
- Đăng ảnh lên Google Maps chậm, gò bó, ảnh thường cũ và được chọn lọc. App này phải **chụp xong là lên bản đồ**, ảnh thật, mới, có giờ chụp.
- Đây là **dự án cá nhân đưa lên GitHub** để người dùng thử vibe coding và tập làm việc với AI. **Chưa cần người dùng thật.** Chỉ cần chạy trên điện thoại Android của người dùng và một người bạn, và demo được cho ai muốn xem.

**Thành công nghĩa là:** hai người, hai điện thoại Android, mỗi người chụp vài ảnh ở các chỗ khác nhau; người kia thấy ảnh hiện trên bản đồ, bấm vào xem được, bình luận, kết bạn, nhắn tin, nhận thông báo; widget trên màn hình chính hiện ảnh. Tất cả **không tốn đồng nào**.

---

## 2. Mục tiêu, không làm, tuyệt đối tránh

### 2.1 Mục tiêu (phải có)
1. Chụp ảnh **trong app** (không chọn từ thư viện), tự gắn vị trí GPS và giờ chụp, thêm chú thích, bật/tắt ẩn danh, đăng.
2. Bản đồ hiện ghim ảnh; bấm ghim xem ảnh ở chỗ đó, lướt qua lại; có giờ chụp, chú thích, bình luận.
3. Thanh tìm kiếm địa điểm trên bản đồ.
4. Trang chính: ảnh mình vừa chụp (trong 24 giờ) hoặc lướt ảnh gần chỗ mình đứng.
5. Trang "Ảnh của tôi": xem lại mọi ảnh mình đã chụp, kể cả ảnh ẩn danh.
6. Kết bạn: gửi/nhận/chấp nhận lời mời; lọc bản đồ "Bạn bè"; xem bản đồ những nơi bạn bè đã đi.
7. Nhắn tin chữ 1–1 giữa bạn bè, theo thời gian thực.
8. Bình luận trên mọi ảnh.
9. Lọc ảnh nhạy cảm trên máy trước khi đăng; nút báo cáo ảnh/bình luận.
10. Thông báo đẩy: tin nhắn mới, bình luận mới trên ảnh của mình, lời mời kết bạn, được chấp nhận kết bạn.
11. Widget Android trên màn hình chính.
12. Build ra file APK để gửi cho bạn bè cài (lưu ý xác minh nhà phát triển Android, xem Giai đoạn 9).

### 2.2 Không làm (ngoài phạm vi bản này)
- Bản iPhone, bản web, đưa lên CH Play / App Store.
- Đăng ảnh từ thư viện; video; bộ lọc/chỉnh ảnh; nhiều ảnh trong một bài.
- Sửa chú thích sau khi đăng (muốn sửa thì xóa và đăng lại).
- Chat nhóm; gửi ảnh, sticker, ghi âm trong chat; nhắn tin với người không phải bạn bè.
- Ảnh đại diện tải lên (dùng chữ cái đầu tên làm avatar).
- Chặn người dùng, xóa tài khoản, trang quản trị (người dùng tự quản lý qua dashboard Supabase).
- Đăng ảnh khi không có mạng (offline).
- Google Maps, Google Places, bất kỳ API nào cần gắn thẻ ngân hàng.

### 2.3 Tuyệt đối tránh (làm thì coi như hỏng, dù app vẫn chạy)
- **Lộ danh tính người đăng ảnh ẩn danh**, dù qua giao diện, qua API, qua đường dẫn file, qua realtime, qua thông báo, hay qua bình luận. (Chi tiết Mục 9.)
- **Tốn tiền hoặc bắt gắn thẻ ngân hàng** ở bất kỳ dịch vụ nào.
- **Commit khóa bí mật lên GitHub** (repo sẽ để công khai).
- Widget hoặc app **theo dõi vị trí ngầm** (xin quyền "Luôn cho phép").
- Gọi Nominatim kiểu tự động gợi ý theo từng chữ gõ (vi phạm chính sách, bị chặn IP).
- Dùng máy chủ ảnh bản đồ `tile.openstreetmap.org` (chính sách cấm app dùng nhiều).

---

## 3. Ràng buộc

| Ràng buộc | Chi tiết |
|---|---|
| Chi phí | **0 đồng.** Chỉ dùng gói miễn phí, không gắn thẻ. |
| Điện thoại | Android (của người dùng và một người bạn). Không cần iPhone. |
| Máy tính | Laptop **Windows**. Phải cài Flutter + Android Studio. Thư mục dự án đặt ở `C:\dev\md-app`, Flutter SDK ở `C:\dev\flutter`, **không** đặt trong OneDrive (đồng bộ OneDrive gây lỗi khóa file khi build). |
| Môi trường chạy Claude Code | **[GỢI Ý]** Chạy Claude Code trực tiếp trên Windows (PowerShell / Git Bash), **không dùng WSL**, vì WSL2 không thấy điện thoại cắm USB nếu không cài thêm `usbipd`. |
| Lượt dùng Claude | Gói Pro, giới hạn theo phiên. Chia việc nhỏ, commit thường xuyên. |
| Supabase gói miễn phí | 500 MB cơ sở dữ liệu, **1 GB lưu file** (≤ 50 MB/file), **5 GB băng thông + 5 GB băng thông qua CDN mỗi tháng** (ảnh đọc bằng URL public đi qua CDN), 500.000 lượt gọi Edge Function/tháng, 2 triệu tin Realtime/tháng, tối đa 2 dự án, **dự án tự tạm dừng sau 1 tuần không ai dùng** (vào dashboard bấm bật lại). |
| Firebase | Chỉ dùng **Cloud Messaging (FCM)**, thuộc nhóm sản phẩm miễn phí, gói Spark không cần thẻ. **Không dùng Cloud Storage của Firebase** (bắt buộc gói Blaze có thẻ). |
| Bản đồ | OpenFreeMap: miễn phí, không giới hạn lượt xem, không cần khóa API, không cần đăng ký. Là vector tiles. |
| Tìm địa điểm | Nominatim (OpenStreetMap): chỉ cho phép tìm khi người dùng chủ động bấm tìm, số người dùng vừa phải, tối đa 1 request/giây, bắt buộc có User-Agent riêng, **cấm tự động gợi ý phía client**, app phải đổi được địa chỉ dịch vụ mà không cần cập nhật app. |

**Hệ quả về dung lượng:** ảnh phải nén nhỏ (Mục 7.2). Mỗi ảnh ~150–200 KB + ảnh thu nhỏ ~20 KB → khoảng 5.000 ảnh trong 1 GB. Bản đồ, lưới ảnh, widget **luôn dùng ảnh thu nhỏ**, chỉ tải ảnh lớn khi người dùng mở xem một ảnh, để tiết kiệm băng thông.

---

## 4. Các phương án đã cân nhắc

| | Phương án | Ưu | Nhược | Kết luận |
|---|---|---|---|---|
| **A** | **Flutter (Dart) + Supabase** | Một bộ code cho cả Android và iPhone sau này; `flutter doctor` giúp cài đặt trên Windows rõ ràng; đủ thư viện cho camera, bản đồ, widget | Widget vẫn phải viết thêm ít code Kotlin | **ĐÃ CHỌN** (người dùng chọn) |
| B | React Native + Expo + Supabase | TypeScript; viết widget bằng TS được | Widget + bản đồ cần bản build riêng nên mất lợi thế Expo Go; nhiều thư viện npm dễ lệch phiên bản | Loại |
| C | Kotlin thuần | Ổn định nhất cho widget, camera, vị trí | Chỉ Android, muốn có iPhone phải viết lại | Loại |

**Máy chủ:** chọn **Supabase** thay vì Firebase vì: lưu ảnh không cần thẻ; có PostGIS để truy vấn "ảnh trong bán kính X km"; có Realtime cho chat. Firebase chỉ dùng phần FCM để gửi thông báo.

---

## 5. Công nghệ đã chốt

| Phần | Lựa chọn | Ghi chú |
|---|---|---|
| App | Flutter bản stable mới nhất, Dart | `minSdkVersion` **26** (Android 8). |
| Quản lý trạng thái | **[GỢI Ý]** Riverpod | Dùng một kiểu thống nhất cho toàn app. |
| Điều hướng | **[GỢI Ý]** go_router | Hỗ trợ deep link `mdapp://post/<id>`. |
| Máy chủ | Supabase (Postgres + PostGIS, Auth, Storage, Realtime, Edge Functions) | Gói miễn phí. |
| Đăng nhập | Supabase Auth, **email + mật khẩu**, **tắt xác nhận email** | Hệ thống gửi email mặc định của Supabase giới hạn số email rất thấp; demo không cần xác nhận. |
| Bản đồ | **MapLibre** cho Flutter + style OpenFreeMap (`https://tiles.openfreemap.org/styles/liberty`) | **[GỢI Ý]** gói `maplibre` (mới, có sẵn gom cụm và đặt widget Flutter tại tọa độ, hợp với ghim tròn chứa ảnh) hoặc `maplibre_gl` (lâu đời hơn); cả hai đều của tổ chức MapLibre. Chọn ở Giai đoạn 3 sau khi kiểm tra pub.dev. Phải hiện dòng ghi công © OpenStreetMap / OpenFreeMap. Phương án dự phòng: `flutter_map` + vector tiles plugin. **Không** dùng `tile.openstreetmap.org`. |
| Tìm địa điểm | Nominatim `/search` và `/reverse` | Địa chỉ dịch vụ lấy từ bảng `app_config` (đổi không cần cập nhật app). |
| Camera | gói `camera` | Không dùng `image_picker` (để không chọn được ảnh thư viện). |
| Vị trí | gói `geolocator` | Dùng `Position.isMocked` để chặn vị trí giả. |
| Nén ảnh | **[GỢI Ý]** `flutter_image_compress` | Xuất WebP. |
| Lọc ảnh nhạy cảm | **[GỢI Ý]** `nsfw_detector_flutter` | Chạy hoàn toàn trên máy, mô hình có sẵn trong gói (~22 MB, APK to thêm tương ứng; cần Android 8+). Nếu gói lỗi, chọn gói on-device khác. |
| Thông báo | `firebase_messaging` + Supabase Edge Function gọi FCM HTTP v1 | Android 13+ phải xin quyền thông báo. |
| Widget | `home_widget` + `workmanager` + code Kotlin cho phần hiển thị | Xem Mục 10. |
| Ảnh mạng | `cached_network_image` | Cache để tiết kiệm băng thông. |
| Icon app + màn hình chờ | `flutter_launcher_icons` + `flutter_native_splash` | Dùng file trong `assets/logo/` (Mục 18). |

---

## 6. Trải nghiệm người dùng — từng màn hình

Thanh điều hướng dưới cùng có 4 tab: **Trang chính · Bản đồ · Tin nhắn · Tôi**. Giao diện **luôn dùng phong cách "biển đêm"** (Mục 18), không đổi theo chế độ sáng/tối của hệ thống (người dùng chọn 2026-12-04).

### 6.1 Đăng ký / Đăng nhập
- **Đăng ký:** email, mật khẩu (≥ 8 ký tự), tên người dùng (`username`: 3–20 ký tự, chỉ `a-z 0-9 _`, không trùng, kiểm tra trùng ngay khi gõ xong), tên hiển thị (tùy chọn).
- **Đăng nhập:** email + mật khẩu. Giữ đăng nhập sau khi tắt app.
- Lỗi hiển thị bằng tiếng Việt dễ hiểu ("Email đã được dùng", "Sai mật khẩu"…).
- **Dùng thử (khách):** nút "Dùng thử, không cần đăng ký" trên màn hình đăng nhập → đăng nhập ẩn danh của Supabase (Anonymous Sign-Ins, miễn phí), mỗi lần bấm tạo một tài khoản khách riêng với username tự sinh `khach_` + 6 chữ số (trùng thì thử lại), tên hiển thị "Khách". Khách dùng **đầy đủ** tính năng như người thật (đăng ảnh, bình luận, kết bạn, nhắn tin) và chịu mọi giới hạn chung. Tab Tôi hiện dải "Bạn đang dùng thử" + nút "Tạo tài khoản thật". Khách đăng xuất (hoặc bấm "Tạo tài khoản thật") thì hỏi xác nhận vì **không đăng nhập lại được tài khoản khách**; dữ liệu khách không chuyển sang tài khoản thật. Username người thật không được bắt đầu bằng `khach_`. Không dùng tài khoản demo chung (mật khẩu nằm trong APK, mọi người thấy tin nhắn của nhau).

### 6.2 Tab Trang chính
```
┌─ TRANG CHÍNH ──────────────┐
│ MD                    🔔   │
│ Ảnh của bạn · 2 giờ trước  │  ← chỉ khi có ảnh mình chụp trong 24h
│ [ ảnh vuông lớn ]          │  ← không có thì khung vuông trống + lời nhắc
│          ( ◉ )             │  ← nút chụp tròn kiểu Locket, dưới ảnh
│                            │     (vòng viền + hình tròn cam có icon máy ảnh)
│ ── Gần bạn ──              │
│ [ ảnh ] Quán X · 1,2 km    │  ← lướt dọc, mỗi ảnh 1 trang
│ [ ảnh ] ...                │
└────────────────────────────┘
```
- Nếu mình có ảnh chụp trong **24 giờ** gần nhất → hiện ảnh đó trên cùng, sau đó là "Gần bạn".
- Nếu không → vào thẳng phần "Gần bạn".
- "Gần bạn": ảnh gần vị trí hiện tại, lướt dọc từng ảnh một (kiểu PageView), mỗi ảnh có: ảnh, tên địa điểm, khoảng cách, giờ chụp ("5 phút trước"), chú thích, số bình luận, nút tim + số tim, tên người đăng hoặc "Ẩn danh". Bấm vào ảnh → Chi tiết ảnh (6.5).
- Thuật toán "Gần bạn": tìm trong bán kính 1 km; nếu < 10 ảnh thì mở rộng 3 → 10 → 30 → 100 km; trong bán kính tìm được, xếp **mới nhất trước**; tải thêm khi lướt gần cuối (20 ảnh/lần). Không hiện ảnh của chính mình trong "Gần bạn".
- Chưa cấp quyền vị trí → hiện lời giải thích ngắn và nút "Cho phép vị trí". Mỗi lần lấy được vị trí, **lưu vị trí cuối cùng vào máy** (cho widget dùng).
- Kéo xuống để làm mới.

### 6.3 Màn hình chụp ảnh
```
┌─ CHỤP ─────────────────────┐   ┌─ TRƯỚC KHI ĐĂNG ───────────┐
│ ✕                    ⚡    │   │ ←                          │
│ ┌────────────────────────┐ │   │ [ ảnh vừa chụp ]           │
│ │   khung ngắm vuông     │ │   │ Chú thích… (0/200)         │
│ └────────────────────────┘ │   │ 📍 Quán X, Q.1  ✏️          │
│ 📍 ±12 m                   │   │ [ ] Đăng ẩn danh           │
│      [ ◉ ]        🔄       │   │ [      ĐĂNG      ]         │
└────────────────────────────┘   └────────────────────────────┘
```
- Khung ngắm **vuông 1:1**, nút chụp, đổi camera trước/sau, bật/tắt flash.
- Hiện độ chính xác GPS. **Không cho chụp** khi: chưa bật vị trí; độ chính xác > ngưỡng (`app_config.max_gps_accuracy_m`, mặc định 100 m); vị trí bị đánh dấu là giả (`isMocked`) → báo "Không thể dùng vị trí giả".
- Sau khi chụp, chạy song song:
  1. Kiểm tra ảnh nhạy cảm (Mục 7.6). Nếu bị chặn → báo lỗi, quay lại khung chụp.
  2. Lấy tên địa điểm bằng Nominatim `/reverse` (1 request, `accept-language=vi`). Lỗi → dùng tên dạng "Phường X, Quận Y" hoặc tọa độ.
- Màn hình "Trước khi đăng": chú thích (tối đa 200 ký tự), **tên địa điểm sửa được** (tối đa 80 ký tự; vì OpenStreetMap hay thiếu tên quán nhỏ, người dùng tự gõ "Phở Lệ" được), công tắc "Đăng ẩn danh" (mặc định tắt), nút Đăng.
- Đăng: hiện tiến trình; xong thì về Trang chính, ảnh mới nằm trên cùng.
- Giờ chụp là lúc bấm nút chụp. Nếu bấm Đăng sau hơn 15 phút kể từ lúc chụp → không cho đăng, yêu cầu chụp lại (ảnh phải mới).

### 6.4 Tab Bản đồ
```
┌─ BẢN ĐỒ ───────────────────┐
│ 🔍 Tìm địa điểm…    [Tìm]  │
│ ( Tất cả | Bạn bè )        │
│     📍      (12)           │  ← (12) = cụm nhiều ghim
│  📍     📍                 │
│        📍       ◎ ← mình   │
│ © OpenStreetMap…    [◎]    │
└────────────────────────────┘
```
- Mở lần đầu: căn giữa vị trí của mình; không có vị trí thì căn giữa TP.HCM (10.7769, 106.7009), zoom 12.
- Mỗi lần dừng kéo/zoom bản đồ: tải ghim trong khung đang nhìn (tối đa 300 ghim mới nhất), dùng ảnh thu nhỏ. **Gom cụm** ghim gần nhau; bấm cụm → zoom vào.
- Ghim hiển thị là hình tròn nhỏ chứa ảnh thu nhỏ (nếu thư viện bản đồ hỗ trợ tốt), hoặc chấm màu nếu không.
- Công tắc **Tất cả / Bạn bè**: "Bạn bè" chỉ hiện ảnh **không ẩn danh** của bạn bè.
- Bấm một ghim → **Xem vị trí** (6.6).
- **Thanh tìm kiếm:** người dùng gõ rồi bấm "Tìm" (hoặc Enter). **Không gợi ý theo từng chữ.** Kết quả gồm 2 nhóm:
  1. "Trong MD": tên địa điểm khớp trong các ảnh đã đăng (tìm trong `place_label`), để tìm được quán nhỏ mà người dùng đã tự đặt tên.
  2. "Địa điểm": kết quả Nominatim `/search`, ưu tiên Việt Nam (`countrycodes=vn`, `accept-language=vi`, tối đa 10 kết quả).
  - Bấm một kết quả → bay bản đồ tới đó.
  - Nút ◎ đưa bản đồ về vị trí của mình.

### 6.5 Chi tiết ảnh
- Ảnh lớn, tên địa điểm, giờ chụp (tương đối + đầy đủ, ví dụ "2 giờ trước · 14:32 03/12/2026"), chú thích, tên người đăng (bấm vào → Trang cá nhân người đó) hoặc "Ẩn danh" (không bấm được).
- Danh sách bình luận (cũ → mới), ô viết bình luận (tối đa 500 ký tự).
- **Tim** (như Instagram): nút ♡ bên dưới ảnh, chạm 2 lần vào ảnh cũng tim (hiện trái tim lớn). Chỉ hiện **số tim** và mình đã tim chưa; **không** có danh sách ai đã tim (để không lộ người đăng ẩn danh).
- **Tải ảnh về máy**: nút ⬇ lưu ảnh lớn vào thư viện ảnh của điện thoại (thư mục "MD"). Chỉ lưu ra, không có đường chọn ảnh từ thư viện để đăng.
- Menu "⋯": **Báo cáo** (người khác); **Xóa ảnh** (ảnh của mình, có hỏi xác nhận).
- Nút "Xem trên bản đồ" → mở tab Bản đồ tại vị trí đó.

### 6.6 Xem vị trí (bấm vào ghim)
- Hiện mọi ảnh trong bán kính **50 m** quanh ghim đó, **mới nhất trước**, lướt ngang từng ảnh. Mỗi ảnh hiện như 6.5 nhưng gọn; bấm vào → Chi tiết ảnh.
- Tiêu đề là tên địa điểm của ảnh mới nhất.

### 6.7 Tab Tin nhắn
- Danh sách cuộc trò chuyện với bạn bè: tên, tin nhắn cuối, giờ, số tin chưa đọc.
- Màn hình chat: chỉ chữ, tin mới ở dưới, kéo lên tải tin cũ (30 tin/lần), cập nhật theo thời gian thực, đánh dấu đã đọc khi mở.
- Chỉ nhắn được với bạn bè. Nếu hủy kết bạn thì không gửi được nữa (vẫn xem lại tin cũ).

### 6.8 Tab Tôi
- Đầu trang: avatar chữ cái, tên hiển thị, `@username`.
- **Ảnh của tôi:** lưới ảnh thu nhỏ, nhóm theo tháng ("Tháng 12/2026"), mới nhất trên cùng, ảnh ẩn danh có biểu tượng 🔒 (chỉ mình thấy). Bấm → Chi tiết ảnh (có nút xóa).
- **Bạn bè:** danh sách bạn; mục "Lời mời" có số đếm (chấp nhận / từ chối); ô tìm theo username để gửi lời mời; trạng thái nút: "Kết bạn" / "Đã gửi" / "Chấp nhận" / "Bạn bè".
- **Cài đặt:** đổi tên hiển thị, đăng xuất, thông tin phiên bản, dòng ghi công bản đồ.

### 6.9 Trang cá nhân người khác
- **Nếu là bạn bè:** bản đồ nhỏ ghim những nơi người đó đã chụp (chỉ ảnh **không ẩn danh**), bên dưới là lưới ảnh; nút "Nhắn tin", "Hủy kết bạn".
- **Nếu chưa là bạn:** chỉ hiện avatar, tên, `@username`, nút kết bạn. **Không** hiện bản đồ/lưới ảnh. (Từng ảnh vẫn công khai trên bản đồ chung; trang tổng hợp "những nơi đã đi" là quyền của bạn bè.)

### 6.10 Biểu tượng 🔔 (Thông báo trong app)
- Danh sách: bình luận mới trên ảnh của mình, lời mời kết bạn, được chấp nhận kết bạn. Bấm → mở đúng chỗ.
- **[GỢI Ý]** Lưu trong bảng `notifications`; đánh dấu đã đọc.

---

## 7. Quy tắc nghiệp vụ

### 7.1 Ảnh
- Chỉ chụp trong app. Không có đường nào để chọn ảnh từ thư viện.
- Ảnh luôn **công khai**. Không có chế độ riêng tư.
- Mỗi ảnh lưu: tọa độ chính xác, độ chính xác GPS, giờ chụp, tên địa điểm, chú thích, cờ ẩn danh.
- Xóa ảnh: xóa bản ghi và xóa cả file ảnh lớn lẫn ảnh thu nhỏ trong Storage; bình luận của ảnh bị xóa theo.
- Giới hạn chống spam: tối đa **30 ảnh/ngày/người**, **100 bình luận/ngày/người** (kiểm tra ở máy chủ).

### 7.2 Xử lý ảnh trước khi tải lên
- Cắt vuông, ảnh lớn **1080×1080**, WebP chất lượng ~75, mục tiêu ≤ 200 KB (vượt thì giảm chất lượng tiếp).
- Ảnh thu nhỏ **360×360**, WebP chất lượng ~70 (~20 KB).
- Mã hóa lại ảnh để **xóa toàn bộ EXIF** (thông tin máy, ngày giờ gốc…). Vị trí đã lưu riêng trong cơ sở dữ liệu.

### 7.3 Vị trí
- Chỉ xin quyền **"Khi đang dùng ứng dụng"**. Không bao giờ xin quyền nền.
- Tọa độ hiển thị trên bản đồ là tọa độ thật lúc chụp (đây là bản chất của app). Lần đầu chụp, hiện một thông báo một lần: "Ảnh của bạn sẽ hiện công khai đúng vị trí chụp. Cân nhắc trước khi chụp ở nhà mình."

### 7.4 Ẩn danh
- Ảnh ẩn danh **không ai biết của ai**, kể cả bạn bè. Không hiện trên trang cá nhân, không có trong bộ lọc "Bạn bè".
- Chỉ người đăng thấy ảnh đó là của mình (trong "Ảnh của tôi", có 🔒) và xóa được.
- Bình luận **luôn có tên** người bình luận (không ẩn danh). Nếu người đăng ảnh ẩn danh tự bình luận vào ảnh đó, bình luận hiện tên họ như mọi bình luận khác, **không** có nhãn "tác giả" (nhãn đó sẽ làm lộ danh tính).
- Yêu cầu kỹ thuật: xem Mục 9.

### 7.5 Bạn bè
- Gửi lời mời theo username. Người nhận chấp nhận hoặc từ chối. Một trong hai hủy kết bạn được bất cứ lúc nào.
- Không thể tự kết bạn với mình; mỗi cặp người chỉ có một quan hệ.
- Bạn bè được: xem trang cá nhân (bản đồ + lưới ảnh không ẩn danh), lọc bản đồ "Bạn bè", nhắn tin.

### 7.6 Kiểm duyệt
- **Lọc trên máy trước khi đăng:** chạy mô hình phát hiện ảnh nhạy cảm; điểm ≥ ngưỡng (`app_config.nsfw_threshold`, mặc định 0.6) → chặn, báo: "Ảnh có thể chứa nội dung nhạy cảm nên không thể đăng."
- Lọc trên máy có thể bị vượt qua và có thể nhầm. Vì vậy có thêm **báo cáo**: mỗi người báo cáo một ảnh/bình luận một lần; đủ **3 báo cáo từ 3 người khác nhau** → tự ẩn (trigger ở máy chủ). Chủ dự án xem bảng `reports` trên dashboard Supabase và có thể đặt `profiles.is_banned = true` để khóa tài khoản. Ảnh của tài khoản bị khóa không hiện nữa và tài khoản đó không đăng được nữa.

### 7.7 Thời gian
- Múi giờ hiển thị: `Asia/Ho_Chi_Minh`. Giờ tương đối tiếng Việt: "vừa xong", "5 phút trước", "2 giờ trước", "hôm qua", rồi tới ngày/tháng.

---

## 8. Dữ liệu và máy chủ (Supabase)

> Viết toàn bộ thay đổi cơ sở dữ liệu thành **file migration SQL** trong `supabase/migrations/`, để chạy lại được từ đầu. **[GỢI Ý]** Dùng Supabase CLI (`supabase link` + `supabase db push`) nếu chạy được trên Windows mà không cần Docker; nếu không, hướng dẫn người dùng dán file SQL vào SQL Editor trên dashboard.

### 8.1 Bảng
Bật extension `postgis`. Tên bảng/cột dưới đây là gợi ý; giữ đúng ý nghĩa.

- **profiles**: `id uuid PK = auth.users.id`, `username text unique` (ràng buộc định dạng), `display_name text`, `is_banned bool default false`, `created_at`. Tự tạo khi đăng ký (trigger hoặc RPC).
- **posts**: `id uuid PK`, `user_id uuid FK profiles`, `image_path text`, `thumb_path text`, `caption text (≤200)`, `place_label text (≤80)`, `is_anonymous bool`, `location geography(Point,4326)` + index GIST, `accuracy_m real`, `taken_at timestamptz`, `created_at timestamptz default now()`, `report_count int default 0`, `is_hidden bool default false`.
- **comments**: `id`, `post_id FK posts ON DELETE CASCADE`, `user_id`, `body text (1–500)`, `created_at`, `report_count`, `is_hidden`.
- **friendships**: `requester_id`, `addressee_id`, `status ('pending'|'accepted')`, `created_at`; ràng buộc không tự kết bạn; một cặp chỉ một dòng bất kể chiều (unique trên `least(a,b), greatest(a,b)`).
- **likes**: `post_id FK posts ON DELETE CASCADE`, `user_id`, `created_at`, PK `(post_id, user_id)`. Không cấp quyền bảng; chỉ đọc số tim qua RPC.
- **messages**: `id`, `sender_id`, `recipient_id`, `body text (1–1000)`, `created_at`, `read_at timestamptz null`. Index trên cặp người + thời gian.
- **reports**: `id`, `reporter_id`, `target_type ('post'|'comment')`, `target_id`, `reason text`, `created_at`, unique `(reporter_id, target_type, target_id)`.
- **notifications**: `id`, `user_id` (người nhận), `type`, `ref_id`, `actor_id null`, `created_at`, `read_at`. **Với bình luận trên ảnh ẩn danh**, chỉ chủ ảnh nhận; dữ liệu không chứa gì làm lộ chủ ảnh với người khác.
- **device_tokens**: `token text PK`, `user_id`, `updated_at`.
- **app_config**: `key text PK`, `value jsonb`. Ai cũng đọc được, chỉ dashboard sửa. Giá trị ban đầu: `geocoder_base_url` = `https://nominatim.openstreetmap.org`, `map_style_url`, `nsfw_threshold` = 0.6, `max_gps_accuracy_m` = 100, `nearby_radii_m` = [1000,3000,10000,30000,100000].

### 8.2 Quyền truy cập [BẮT BUỘC]
- Bật **RLS trên mọi bảng**.
- **Bảng `posts`: người dùng không được SELECT trực tiếp** (thu hồi quyền select của `anon` và `authenticated`). Mọi lệnh đọc ảnh đi qua **hàm RPC `SECURITY DEFINER`** (đặt `search_path` cố định), các hàm này tự lọc `is_hidden`, tài khoản bị khóa, và **trả `author_id`/`author_username` = NULL khi ảnh ẩn danh** (trừ khi người gọi chính là chủ ảnh, khi đó trả thêm `is_mine = true`).
- Hàm RPC cần có (tên gợi ý):
  - `get_posts_in_bbox(min_lat, min_lng, max_lat, max_lng, friends_only bool, max_count int)`: cho bản đồ; trả id, thumb_path, lat, lng, taken_at.
  - `get_nearby_posts(lat, lng, radius_m, before timestamptz, max_count)`: cho "Gần bạn"; trả cả khoảng cách; loại ảnh của chính mình.
  - `get_posts_at(lat, lng, radius_m default 50, before, max_count)`: cho "Xem vị trí".
  - `get_post(post_id)`: chi tiết.
  - `get_my_posts(before, max_count)`: "Ảnh của tôi", có cả ảnh ẩn danh và cờ `is_anonymous`.
  - `get_user_posts(user_id, ...)`: trang cá nhân; **chỉ trả khi người gọi là bạn bè đã chấp nhận**, và chỉ ảnh không ẩn danh.
  - `create_post(...)`: kiểm tra độ dài, giới hạn 30 ảnh/ngày, `taken_at` không quá 15 phút trước `now()` và không ở tương lai, tài khoản không bị khóa; `user_id = auth.uid()`.
  - `delete_post(post_id)`: chỉ chủ ảnh; xóa bản ghi và trả về đường dẫn 2 file để app xóa qua Storage API (`storage.from('photos').remove([...])`). Không xóa file bằng SQL (Supabase chặn `DELETE` trực tiếp trên `storage.objects`).
  - `get_comments(post_id, ...)`: trả tên người bình luận; **không** trả bất kỳ cờ nào cho biết người bình luận có phải chủ ảnh hay không.
  - `search_place_labels(q)`: tìm `place_label` (không phân biệt hoa thường, bỏ dấu nếu làm được), trả nhãn + tọa độ đại diện, tối đa 10.
  - `search_users(q)`: tìm theo tiền tố username, trả id, username, display_name, trạng thái quan hệ với mình.
  - Các hàm kết bạn: gửi, chấp nhận, từ chối, hủy.
  - `report(target_type, target_id, reason)`.
  - `get_like_state(post_ids[])` (số tim + mình đã tim chưa), `set_like(post_id, liked)`. Không có hàm liệt kê người đã tim.
- **comments**: insert khi `user_id = auth.uid()` (+ giới hạn 100/ngày); xóa khi là người viết **hoặc** là chủ ảnh.
- **messages**: select khi `auth.uid()` là người gửi hoặc nhận; insert khi `sender_id = auth.uid()` và hai người là bạn bè đã chấp nhận; update chỉ cột `read_at` bởi người nhận.
- **friendships, notifications, device_tokens**: mỗi người chỉ thấy/sửa dòng của mình.

### 8.3 Storage [BẮT BUỘC]
- Một bucket **public** `photos`. Đường dẫn: `full/<uuid ngẫu nhiên>.webp` và `thumb/<uuid ngẫu nhiên>.webp`. **Không được có user id trong đường dẫn** (cách đặt mặc định `userId/file` của nhiều ví dụ Supabase sẽ làm lộ người đăng ảnh ẩn danh).
- Policy: người đã đăng nhập được upload (`INSERT`) vào bucket này (giới hạn đuôi `.webp`, kích thước ≤ 500 KB, không upsert); **không** cấp quyền `select` trên `storage.objects` cho người khác (để không liệt kê được file và không xem được cột `owner`/`owner_id`). Đọc ảnh bằng URL public (không cần policy select).
- Xóa file: Storage API cần cả quyền `SELECT` và `DELETE`. Cấp hai quyền này **chỉ cho chủ file**: `bucket_id = 'photos' and owner_id = (select auth.uid()::text)`. Người khác vẫn không thấy được dòng nào.

### 8.4 Realtime [BẮT BUỘC]
- **Chỉ bật Realtime cho bảng `messages`** (và `notifications` nếu cần). **Tuyệt đối không bật Realtime cho `posts` hay `comments`**: bản tin thay đổi chứa cả dòng dữ liệu, có `user_id`, sẽ làm lộ người đăng ảnh ẩn danh.

### 8.5 Edge Function `push`
- Kích hoạt bằng Database Webhook khi có dòng mới trong `messages`, `comments`, `friendships` (cả lúc chuyển sang `accepted`). Webhook xác thực bằng **secret key** đặt trong header `apikey` (không dùng `service_role` cũ).
- Lấy token của người nhận trong `device_tokens`, gửi qua **FCM HTTP v1** bằng service account của Firebase (lưu trong **secret của Edge Function**, không bao giờ nằm trong app hay git).
- Nội dung:
  - Tin nhắn: tiêu đề = tên người gửi, nội dung = 80 ký tự đầu.
  - Bình luận: "**<tên>** đã bình luận ảnh của bạn ở <địa điểm>". Chỉ gửi cho chủ ảnh, không gửi cho chính người bình luận.
  - Lời mời / chấp nhận kết bạn.
- Dữ liệu kèm theo để mở đúng màn hình (`type`, `ref_id`). Token hỏng (FCM trả lỗi không hợp lệ) → xóa khỏi `device_tokens`.

---

## 9. Ẩn danh và bảo mật — danh sách kiểm tra [BẮT BUỘC]

Ẩn danh thường bị lộ ở **máy chủ**, không phải ở giao diện. Phải bịt **mọi** đường sau:

1. RPC trả ảnh ẩn danh → `author_id`, `author_username` là NULL với người khác.
2. Không SELECT trực tiếp được bảng `posts` (thử bằng REST API `/rest/v1/posts` với publishable key + JWT của người khác → phải bị từ chối).
3. Đường dẫn file ảnh không chứa user id; không liệt kê được bucket; không đọc được `storage.objects.owner`.
4. Không bật Realtime trên `posts`, `comments`.
5. Bình luận không có cờ "là tác giả".
6. Thông báo về ảnh ẩn danh chỉ đến chủ ảnh.
7. `get_user_posts` và bộ lọc "Bạn bè" loại ảnh ẩn danh.
8. Lỗi trả về (error message) không chứa user id của người khác.

**Phải có kiểm thử tự động** cho danh sách trên (**[GỢI Ý]** một script SQL chạy trong SQL Editor, giả lập vai `authenticated` với JWT claims của người B, gọi từng RPC trên ảnh ẩn danh của người A và xác nhận id của A không xuất hiện; cộng với vài lệnh gọi REST bằng `curl` hoặc bài test Dart). Chạy lại kiểm thử này mỗi khi sửa migration.

**Khóa bí mật và git:**
- `SUPABASE_URL` và `SUPABASE_PUBLISHABLE_KEY` (`sb_publishable_...`; khóa `anon` cũ đang bị Supabase ngừng hỗ trợ) truyền vào app bằng `--dart-define-from-file=env.json`, khởi tạo bằng tham số `publishableKey` của `supabase_flutter`. `env.json` nằm trong `.gitignore`; commit `env.example.json` với giá trị giả.
- `android/app/google-services.json` nằm trong `.gitignore`; README hướng dẫn tự tải từ Firebase.
- **Secret key** (`sb_secret_...`, thay cho service role key cũ) của Supabase và **service account** của Firebase chỉ nằm trong secret của Edge Function. Không bao giờ có trong code app.
- Trước mỗi commit, kiểm tra không có khóa nào bị đưa vào.

**Nominatim:** gửi header `User-Agent: MDApp/<version> (https://github.com/<username>/md-app)`; chỉ gọi khi người dùng bấm Tìm hoặc lúc đăng ảnh; tối đa 1 request/giây (có khóa chờ trong app); cache kết quả trong phiên.

---

## 10. Widget Android

- Kích thước tối thiểu 2×2, cho phép kéo giãn. Hiện: ảnh thu nhỏ (bo góc), dòng nhỏ đè lên "Quán X · 2 giờ trước".
- **Chọn ảnh hiển thị:**
  1. Nếu mình có ảnh chụp trong **24 giờ** gần nhất → hiện ảnh mới nhất của mình.
  2. Ngược lại → hiện **ảnh gần đó** (ảnh của người khác, không ẩn danh hay ẩn danh đều được vì đều công khai, nhưng **không hiện tên người đăng**), mỗi lần làm mới đổi sang ảnh tiếp theo trong danh sách tối đa 20 ảnh gần nhất.
  3. Không có gì → "Mở MD để xem ảnh gần bạn".
- "Gần đó" tính theo **vị trí cuối cùng lưu trong máy** (mỗi lần mở app lấy được vị trí thì lưu lại). **Không lấy vị trí ngầm.**
- Làm mới định kỳ bằng `workmanager` khoảng **30 phút** (Android không cho dưới 15 phút), chỉ khi có mạng. Ngoài ra cập nhật ngay khi: vừa đăng ảnh; mở app.
- Bấm widget → mở app ở Chi tiết ảnh qua deep link `mdapp://post/<id>`.
- Ảnh cho widget tải về máy và hiển thị từ file cục bộ (widget Android không tự tải ảnh mạng).
- Tác vụ nền cần gọi Supabase: dùng phiên đăng nhập đã lưu (tự làm mới token). Nếu phiên hết hạn → widget hiện "Mở MD để đăng nhập lại".

---

## 11. Thông báo đẩy

- App đăng ký FCM khi đăng nhập, lưu token vào `device_tokens`; xóa token khi đăng xuất.
- Android 13+: xin quyền thông báo vào lúc hợp lý (sau khi đăng nhập lần đầu, kèm lời giải thích), không xin ngay lúc mở app.
- Bấm thông báo → mở đúng màn hình (chat, chi tiết ảnh, tab bạn bè).
- Đang mở đúng cuộc trò chuyện thì không hiện thông báo của cuộc đó.

---

## 12. Cấu trúc dự án và quy ước

```
md-app/
├── CLAUDE.md            # luật làm việc cho Claude Code
├── SPEC.md              # tài liệu này
├── PROGRESS.md          # tiến độ, cập nhật mỗi giai đoạn
├── README.md            # giới thiệu + hướng dẫn cài đặt cho người khác
├── env.example.json     # (repo nằm ở C:\dev\md-app, không trong OneDrive)
├── app/                 # dự án Flutter  (hoặc đặt Flutter ở gốc — tự chọn, ghi vào PROGRESS)
│   ├── lib/
│   │   ├── main.dart
│   │   ├── core/        # config, theme, router, tiện ích (giờ tương đối…)
│   │   ├── data/        # gọi Supabase, Nominatim, model
│   │   └── features/    # auth, home, camera, map, post, friends, chat, profile, notifications
│   ├── android/         # gồm code Kotlin cho widget
│   └── test/
└── supabase/
    ├── migrations/      # *.sql
    ├── functions/push/  # Edge Function
    └── tests/           # kiểm thử ẩn danh/RLS
```
- `flutter analyze` không còn lỗi/cảnh báo trước khi kết thúc một giai đoạn.
- Code tách lớp: giao diện không gọi Supabase trực tiếp mà qua lớp `data/`.
- Mọi chuỗi giao diện tiếng Việt đặt tập trung một chỗ (không cần đa ngôn ngữ, nhưng không rải rác).
- Commit message tiếng Anh, ngắn, mỗi commit một việc.

---

## 13. Lộ trình theo giai đoạn

Mỗi giai đoạn kết thúc khi **đạt hết tiêu chí "Xong khi"**, đã chạy thử trên điện thoại thật của người dùng, đã cập nhật `PROGRESS.md` và commit.

### Giai đoạn 0 — Chuẩn bị môi trường (người dùng làm, Claude Code hướng dẫn)
1. Chuyển thư mục dự án ra `C:\dev\md-app`. Cài Git for Windows, Flutter SDK (`C:\dev\flutter`), Android Studio (Android SDK, platform-tools, Command-line Tools); chạy `flutter doctor` tới khi phần Android hết lỗi.
2. Điện thoại: bật Tùy chọn nhà phát triển (bấm 7 lần vào "Số hiệu bản tạo"), bật **Gỡ lỗi USB**, cắm cáp, bấm "Cho phép"; `flutter devices` thấy máy.
3. Tạo dự án Supabase (gói Free, vùng Singapore cho gần Việt Nam): **Auth → tắt "Confirm email"**; lấy Project URL + **publishable key** (`sb_publishable_...`) cho `env.json`. (PostGIS không cần bật tay: migration ở Giai đoạn 1–2 tự `create extension if not exists postgis`.)
4. Tạo repo GitHub `md-app` (công khai).
5. (Firebase để tới Giai đoạn 7 mới tạo, cho đỡ việc lúc đầu.)
- **Xong khi:** `flutter doctor` ổn; app Flutter mẫu chạy được trên điện thoại qua cáp; có `env.json` hợp lệ (không commit).

### Giai đoạn 1 — Khung app + đăng nhập
- Tạo dự án Flutter với package name **riêng, khó trùng** (**đã chốt `com.dungsemi.md`**; package name sẽ phải đăng ký với Google ở Giai đoạn 9 nên không đổi về sau), cấu trúc thư mục, theme, router, 4 tab trống.
- Migration: `profiles`, `app_config`. Màn hình đăng ký/đăng nhập/đăng xuất; kiểm tra username trùng.
- `.gitignore` đúng; README sơ bộ.
- Icon app và màn hình chờ theo Mục 18 (để thấy ngay app tên MD với logo thật trên điện thoại).
- **Xong khi:** đăng ký → đóng app → mở lại vẫn đăng nhập; đăng xuất được; username trùng bị báo lỗi.

### Giai đoạn 2 — Chụp và đăng ảnh, "Ảnh của tôi"
- Migration `posts` + RPC `create_post`, `get_my_posts`, `get_post`, `delete_post`; bucket `photos` + policy.
- Màn hình chụp (vuông, flash, đổi camera, kiểm tra GPS/vị trí giả), lọc ảnh nhạy cảm, reverse geocoding, màn hình trước khi đăng, nén ảnh + thumbnail, upload, ẩn danh.
- Tab Tôi → lưới "Ảnh của tôi" theo tháng, 🔒, xóa ảnh.
- **Kiểm thử ẩn danh phần đầu** (mục 9: 1, 2, 3).
- **Xong khi:** chụp → đăng → thấy trong "Ảnh của tôi" với đúng giờ và tên địa điểm; ảnh ≤ 200 KB; bật GPS giả thì bị chặn; xóa ảnh thì file trong Storage cũng mất; kiểm thử ẩn danh qua.

### Giai đoạn 3 — Bản đồ + tìm kiếm
- MapLibre + OpenFreeMap, ghi công bản quyền, vị trí của mình, nút ◎.
- RPC `get_posts_in_bbox`, `get_posts_at`, `search_place_labels`; gom cụm ghim; màn hình Xem vị trí; Chi tiết ảnh (chưa cần bình luận).
- Thanh tìm kiếm 2 nhóm kết quả (MD + Nominatim), tuân thủ chính sách Nominatim.
- **Xong khi:** ảnh đã đăng hiện đúng chỗ trên bản đồ; bấm ghim xem được; tìm "Hồ Gươm" bay tới đúng chỗ; tìm một tên quán đã tự gõ khi đăng ra kết quả "Trong MD".

### Giai đoạn 4 — Trang chính, bình luận, báo cáo
- RPC `get_nearby_posts` + thuật toán mở rộng bán kính; Trang chính theo 6.2 (ảnh 24 giờ của mình + "Gần bạn").
- Bảng `comments` + `get_comments`; viết/xóa bình luận; giới hạn/ngày.
- Bảng `reports`, trigger tự ẩn khi đủ 3 báo cáo; xử lý `is_banned`.
- **Xong khi:** hai tài khoản (có thể cùng một máy, đăng nhập lần lượt) thấy ảnh của nhau trong "Gần bạn"; bình luận qua lại được; 3 tài khoản báo cáo thì ảnh biến mất; kiểm thử ẩn danh mục 5 qua.

### Giai đoạn 5 — Bạn bè
- Bảng `friendships` + RPC; tìm username, gửi/chấp nhận/từ chối/hủy; lời mời có số đếm.
- Bộ lọc bản đồ "Bạn bè"; Trang cá nhân người khác theo 6.9 với `get_user_posts`.
- **Xong khi:** A kết bạn B; B thấy bản đồ những nơi A đi (không có ảnh ẩn danh của A); người lạ C chỉ thấy tên A; kiểm thử ẩn danh mục 7 qua.

### Giai đoạn 6 — Nhắn tin
- Bảng `messages`, RLS, Realtime; danh sách trò chuyện, chưa đọc, màn hình chat, tải tin cũ.
- **Xong khi:** hai điện thoại nhắn qua lại, tin hiện ngay không cần làm mới; hủy kết bạn thì không gửi được; kiểm thử mục 4 qua (Realtime chỉ trên `messages`).

### Giai đoạn 7 — Thông báo
- Người dùng tạo dự án Firebase (gói Spark, **không** nâng cấp Blaze), thêm app Android đúng package name, tải `google-services.json` (không commit), tạo service account key cho FCM và đưa vào secret của Edge Function (Claude Code hướng dẫn từng bước).
- `firebase_messaging`, lưu token, Edge Function `push`, Database Webhooks, bảng `notifications` + màn hình 🔔.
- **Xong khi:** tắt app trên máy B, máy A nhắn tin/bình luận/gửi lời mời → máy B nhận thông báo, bấm vào mở đúng chỗ; kiểm thử mục 6 qua.

### Giai đoạn 8 — Widget
- Theo Mục 10.
- **Xong khi:** thêm widget ra màn hình chính; vừa đăng ảnh thì widget hiện ảnh đó; đổi giờ hệ thống/chờ hơn 24 giờ (hoặc giả lập) thì widget chuyển sang ảnh gần đó; bấm widget mở đúng ảnh.

### Giai đoạn 8.5 — Dùng thử + làm mượt giao diện (người dùng thêm 2026-12-04)
- Đăng nhập khách theo Mục 6.1 (người dùng bật "Allow anonymous sign-ins" trên dashboard).
- Claude rà từng màn hình trên điện thoại, gửi danh sách đề xuất cải thiện giao diện/thao tác cho người dùng duyệt, rồi mới sửa. Không thêm tính năng ngoài SPEC, không đổi luật cứng.
- Đã duyệt (2026-12-04):
  - **Bản đồ:** dải mờ dưới thanh trạng thái; lúc tải hiện "Đang tải bản đồ…"; nút "Tất cả | Bạn bè" tô rõ lựa chọn + dấu ✓.
  - **Trang chính:** dòng "Vuốt lên để xem ảnh gần bạn" chạm vào cũng mở; khi chưa có ảnh gần thì có nút "Chụp ngay" và "Mở bản đồ".
  - **Cảm giác bấm:** rung nhẹ khi chụp, thả tim, gửi tin/bình luận; nút chụp thu nhỏ khi nhấn; tim nảy khi thả.
  - **Hướng dẫn lần đầu:** 3 trang vuốt (Chụp → Ảnh lên bản đồ → Xem ảnh gần bạn, ẩn danh khi muốn), nút "Bỏ qua"/"Bắt đầu"; hiện một lần trước màn hình đăng nhập, nhớ trên máy.
- Kiểm thử ẩn danh thêm: tài khoản khách cũng không SELECT trực tiếp được `posts` và không thấy tác giả ảnh ẩn danh.
- **Xong khi:** bấm "Dùng thử" là vào app ngay, đăng được ảnh; đăng xuất khách có cảnh báo; các thay đổi giao diện đã duyệt được làm và người dùng thử thấy ổn.

### Giai đoạn 9 — Hoàn thiện và phát hành APK
- Xử lý trạng thái trống/lỗi/mất mạng ở mọi màn hình; kiểm tra lại icon app và màn hình chờ.
- Build `flutter build apk --release` (ký bằng keystore riêng; keystore và mật khẩu **không** commit, ghi hướng dẫn trong README).
- README hoàn chỉnh: ảnh chụp màn hình, tính năng, cách tự dựng Supabase/Firebase, cách build, giới hạn gói miễn phí.
- **Xác minh nhà phát triển Android** (Google áp dụng toàn cầu dần từ 01/2027, phủ cả APK cài ngoài): hướng dẫn người dùng tạo **tài khoản phân phối giới hạn** (limited distribution) miễn phí trên Android Developer Console (không cần căn cước, tối đa ~50 máy), đăng ký package name bằng APK đã ký, rồi gửi lời mời cài cho máy người bạn. Kiểm tra lại quy định lúc làm. Phương án dự phòng: cắm cáp và cài bằng `adb install` (không bị ảnh hưởng), hoặc "advanced flow" (người cài bật chế độ nhà phát triển, chờ 24 giờ).
- Hướng dẫn người dùng đưa APK lên GitHub Releases hoặc Google Drive và cách cài trên máy bạn (cho phép cài từ nguồn ngoài; Play Protect có thể cảnh báo, bấm cài tiếp).
- **Xong khi:** máy người bạn cài APK từ link, đăng ký, dùng được đủ tính năng; chạy lại toàn bộ kiểm thử ẩn danh qua.

---

## 14. Kiểm thử

- **Kiểm thử ẩn danh/RLS** (Mục 9): bắt buộc, chạy lại mỗi khi sửa migration.
- **Unit test Dart** cho logic thuần: giờ tương đối, chọn bán kính "Gần bạn", chọn ảnh cho widget (24 giờ / gần đó / trống), kiểm tra username, giới hạn ký tự.
- **Kiểm thử thủ công trên điện thoại** theo "Xong khi" của từng giai đoạn. Claude Code liệt kê các bước thử cụ thể cho người dùng sau mỗi giai đoạn.
- Không cần test giao diện tự động (widget test/integration test) trừ khi Claude Code thấy cần cho phần dễ vỡ.

---

## 15. Việc người dùng phải tự làm

Tạo tài khoản và dự án Supabase/Firebase/GitHub; tải file cấu hình và khóa; cài phần mềm trên Windows; bật gỡ lỗi USB và bấm cho phép trên điện thoại; thử app trên điện thoại và báo kết quả; nhờ một người bạn cài APK. Claude Code phải hướng dẫn từng bước, nói rõ bấm vào đâu.

---

## 16. Để Claude Code tự quyết

- Chọn gói Flutter cụ thể (MapLibre, nén ảnh, lọc ảnh nhạy cảm…) sau khi kiểm tra pub.dev lúc làm, miễn đáp ứng ràng buộc.
- Giao diện chi tiết (màu sắc, font, khoảng cách), miễn đúng bố cục và luồng ở Mục 6.
- Cách tổ chức code bên trong mỗi feature, cách viết migration, cách viết test ẩn danh.
- Đặt Flutter ở gốc repo hay trong `app/`.
- Mọi lựa chọn kỹ thuật lớn: ghi một dòng lý do vào `PROGRESS.md`.

---

## 17. Các quyết định đã đặt thay người dùng (người dùng xem lại)

Những điểm sau là đề xuất trong lúc thiết kế, người dùng có thể đổi:
1. Tên app **MD** và logo phương án C (người dùng chốt); package name **`com.dungsemi.md`** (chốt 2026-12-03), repo `md-app`, deep link `mdapp://` (để không trùng với đuôi file Markdown `.md`).
2. Đăng nhập bằng **email + mật khẩu**, tắt xác nhận email.
3. Ảnh **vuông 1:1**, 1080 px, WebP ≤ 200 KB.
4. "Gần bạn" bắt đầu bán kính 1 km, mở rộng tới 100 km, xếp mới nhất trước.
5. "Xem vị trí" gom ảnh trong bán kính 50 m.
6. Không cho đăng nếu quá **15 phút** sau khi chụp; chặn GPS sai số > 100 m và vị trí giả.
7. Tên địa điểm **sửa được trước khi đăng**.
8. Bình luận **luôn có tên**; không có nhãn "tác giả".
9. Người lạ **không xem** được trang tổng hợp "những nơi đã đi"; chỉ bạn bè xem được.
10. Tự ẩn ảnh/bình luận khi đủ **3 báo cáo**; giới hạn 30 ảnh và 100 bình luận mỗi ngày.
11. Widget làm mới khoảng 30 phút, dùng vị trí lần cuối mở app.
12. `minSdk` 26 (Android 8 trở lên).

---

## 18. Logo và màu thương hiệu

Người dùng đã chọn logo **phương án C · "Xấp ảnh"**: hai tấm ảnh trắng chồng lên nhau trên nền xanh dương, tấm trước có chữ MD (tự vẽ bằng nét, không dùng font), góc trên phải gắn ghim vị trí màu cam.

**File có sẵn trong `assets/logo/`** (người dùng chép vào repo; nếu Flutter nằm trong `app/` thì đặt ở `app/assets/logo/`):

| File | Dùng cho |
|---|---|
| `md_logo.svg`, `md_logo_1024.png` | Icon đầy đủ (nền xanh, bo góc). Icon cho Android cũ, màn hình chờ, README, trong app. |
| `md_icon_foreground.svg`, `md_icon_foreground_1024.png` | Lớp trước của **adaptive icon** (nền trong suốt, nội dung đã thu về 80% để nằm gọn trong vùng an toàn, không bị cắt khi launcher bo tròn). |
| `md_icon_monochrome.svg`, `md_icon_monochrome_1024.png` | Icon một màu cho chế độ "icon theo chủ đề" của Android 13+. |

**Cấu hình [GỢI Ý]** cho `flutter_launcher_icons`:
```yaml
flutter_launcher_icons:
  android: true
  ios: false
  image_path: "assets/logo/md_logo_1024.png"
  adaptive_icon_background: "#2F6BFF"
  adaptive_icon_foreground: "assets/logo/md_icon_foreground_1024.png"
  adaptive_icon_monochrome: "assets/logo/md_icon_monochrome_1024.png"
```
Màn hình chờ (`flutter_native_splash`): nền `#2F6BFF`, giữa là `md_icon_foreground_1024.png`.

**Phong cách trong app "biển đêm"** (người dùng chọn 2026-12-04, lấy cảm hứng từ ảnh mặt nước xanh lấp lánh có cá vàng phát sáng; thay cho bảng màu theme cũ bên dưới, logo/icon/màn hình chờ giữ nguyên):
- Nền: gradient xanh biển từ `#041640` (đáy) lên `#0B3FA8` (trên), phủ hoa văn ánh nước (caustics) và vài đốm sáng, vẽ bằng code, tĩnh (không tốn pin).
- Chữ chính `#F4F8FF`, chữ phụ `#B8CBF2` (tương phản ≥ 4.5:1 trên nền).
- Thẻ/ô nhập: kính mờ xanh (trắng 8–12% trên nền) + viền trắng mảnh; hộp thoại/bảng dưới `#0C2C72`.
- Nhấn chính **vàng phát sáng** `#FFB547` (nút chính, tab đang chọn, liên kết); nhấn phụ **cam ấm** `#FF9A3D` (nút chụp, ghim ảnh, huy hiệu); điểm sáng **xanh ngọc** `#7FD6FF`. Nút chụp và nút chính có quầng sáng (glow).
- Màn hình chụp ảnh giữ nền đen; bản đồ giữ style OpenFreeMap.

**Màu thương hiệu cũ** (vẫn dùng cho logo, icon, màn hình chờ, thông báo):
- Chính: xanh dương `#2F6BFF` (nút chính, thanh điều hướng đang chọn, liên kết).
- Nhấn: cam `#FF8A3D`. **Ghim ảnh trên bản đồ dùng màu cam này** cho đồng bộ với logo.
- Nền sáng `#F7F8FA`, chữ chính `#141414`, chữ phụ `#4B5563`. Chế độ tối tự suy ra từ các màu trên, giữ đủ độ tương phản (chữ ≥ 4.5:1).

Trong app: logo nhỏ ở góc trái thanh trên cùng của Trang chính (thay chữ "MD" trong phác thảo 6.2), logo lớn trên màn hình đăng nhập/đăng ký.

---

## Phụ lục — Mẫu PROGRESS.md

```markdown
# Tiến độ MD

## Đang ở: Giai đoạn X — <tên> (đang làm / xong)
## Việc dở dang (nếu hết lượt giữa chừng)
- ...

## Đã xong
- [x] Giai đoạn 0 — ... (ngày)

## Quyết định kỹ thuật
- <ngày>: chọn gói X thay vì Y vì ...

## Việc người dùng cần làm tiếp
- ...

## Lỗi đã biết
- ...
```
