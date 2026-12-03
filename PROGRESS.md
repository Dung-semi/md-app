# Tiến độ MD

## Đang ở: Giai đoạn 5 — Bạn bè (đang làm)

## Việc dở dang (nếu hết lượt giữa chừng)
- GĐ5: code app + migration `20261208000001_friends.sql` đã xong, đã commit (80f3a0f) và cài lên điện thoại. Bước tiếp: người dùng chạy migration friends + `anonymity_test.sql` (mong đợi PASSED 40 checks) → Claude tự kiểm tra kết bạn bằng tài khoản thử `mdtest_b` (gửi lời mời, chấp nhận trên điện thoại, xem bản đồ/lưới ảnh bạn bè, lọc bạn bè trên bản đồ, người lạ chỉ thấy tên) → cập nhật PROGRESS, xin đóng GĐ5.

## Đã xong
- [x] 2026-12-04 — Giai đoạn 4 — Trang chính, bình luận, báo cáo (người dùng nhờ Claude tự kiểm tra và đã đồng ý đóng): "Gần bạn" PageView dọc + bán kính mở rộng, bình luận (viết/xóa, 100/ngày), báo cáo (3 người → ẩn), khóa tài khoản, thêm theo yêu cầu: tim + chạm 2 lần + tải ảnh về máy. Migrations `20261206000001_nearby_comments_reports.sql`, `20261207000001_likes.sql` đã chạy; kiểm thử ẩn danh PASSED (35 checks). Kiểm tra đầu-cuối bằng tài khoản thử `mdtest_b` qua API + trên điện thoại; dữ liệu thử đã xóa (tài khoản còn).
- [x] 2026-12-04 — Giai đoạn 3 — Bản đồ + tìm kiếm (người dùng đã thử 9 bước trên điện thoại, đều được): bản đồ vector OpenFreeMap (flutter_map), ghim ảnh tròn + gom cụm, "Xem vị trí" 50 m, "Xem trên bản đồ", nút ◎, tìm kiếm khi bấm Tìm (Nominatim + "Trong MD" bỏ dấu), bộ lọc Bạn bè (rỗng tới GĐ5). Migration `20261205000001_map_search.sql` đã chạy; kiểm thử ẩn danh PASSED (19 checks). Thêm theo yêu cầu: Trang chính đặt nút chụp tròn kiểu Locket dưới ảnh (SPEC 6.2 đã sửa).
- [x] 2026-12-04 — Giai đoạn 2 — Chụp và đăng ảnh, "Ảnh của tôi" (người dùng đã thử 10 bước trên điện thoại, đều được): camera vuông + flash + đổi camera, chặn GPS kém/giả, thông báo vị trí lần đầu, nén WebP ≤200 KB + thumb 360, bỏ EXIF, lọc NSFW trên máy, Nominatim /reverse, trước khi đăng (chú thích, tên địa điểm sửa được, ẩn danh, chặn >15 phút), upload + create_post, Ảnh của tôi theo tháng có 🔒, chi tiết ảnh + xóa (file Storage mất). Migration `20261204000001_posts_storage.sql` đã chạy; kiểm thử ẩn danh 9.1–9.3 PASSED (14 checks); REST anon bị chặn.
- [x] 2026-12-03 — Giai đoạn 1 — Khung app + đăng nhập (người dùng đã thử 8 bước trên điện thoại, đều được): Flutter ở gốc repo, `com.dungsemi.md`, theme màu thương hiệu, go_router + 4 tab, đăng ký/đăng nhập/đăng xuất, kiểm tra username trùng, icon + màn hình chờ, README. Migration `20261203000001_profiles_app_config.sql` đã chạy trên Supabase (kiểm tra REST: RPC đúng, app_config đủ, anon không đọc được profiles).
- [x] 2026-12-03 — Rà SPEC, sửa SPEC theo 8 đề xuất (người dùng đồng ý): publishable/secret key; xóa file qua Storage API + policy SELECT/DELETE chỉ cho chủ file; xác minh nhà phát triển Android ở GĐ9; package name riêng chốt ở GĐ1; dự án ngoài OneDrive; hạn mức Supabase mới; PostGIS bật bằng migration; ghi chú gói maplibre và nsfw.
- [x] 2026-12-03 — Giai đoạn 0 — Chuẩn bị môi trường (người dùng đã xác nhận):
  - Git 2.56.1; Flutter 3.50.1 stable ở `C:\dev\flutter`; Android Studio 2026.2.2 (JBR = JDK 25; `JAVA_HOME` và `flutter config --jdk-dir` trỏ vào đó).
  - Android SDK ở `%LOCALAPPDATA%\Android\Sdk`: cmdline-tools 24, platform-tools 37.0.3, build-tools 36.0.0 + 37.0.0, platforms android-36 + android-37.2, NDK 28.2.13676358. `ANDROID_HOME` và platform-tools trong PATH người dùng.
  - `flutter doctor`: Android ✅ (Visual Studio ❌ không cần).
  - Điện thoại Samsung Galaxy A05s (SM-A057F, Android 15, id `R7AWA08T43D`) nhận qua adb; app mẫu `C:\dev\hello_md` (ngoài repo) chạy được, người dùng đã thấy trên máy.
  - Supabase: dự án `md-app`, Free, vùng Asia-Pacific; URL `https://ngqheadyrxeddlaampya.supabase.co`. Đã kiểm tra `/auth/v1/settings`: email bật, `mailer_autoconfirm: true` (Confirm email đã tắt), anonymous sign-in tắt. Người dùng đã đặt mật khẩu tối thiểu 8, tắt magic link/OTP. Khi tạo dự án: "Grant API access to new tables automatically" TẮT, "Enable RLS on new tables automatically" BẬT.
  - `env.json` (đã gitignore) có `SUPABASE_URL` + `SUPABASE_PUBLISHABLE_KEY`; `env.example.json` đã commit.
  - Git: email repo = `184264259+Dung-semi@users.noreply.github.com` (đã viết lại các commit cũ trước khi push). Remote: `https://github.com/Dung-semi/md-app.git` (công khai).

## Quyết định kỹ thuật
- 2026-12-04 (GĐ4): "Gần bạn" = 2 RPC: `count_nearby_posts` (đếm tối đa 10 ảnh cho từng bán kính trong `app_config.nearby_radii_m`) → app chọn bán kính nhỏ nhất có ≥10 ảnh (`Nearby.pickRadius`, có unit test) → `get_nearby_posts` (mới nhất trước, 20/lần, loại ảnh của mình, kèm khoảng cách + số bình luận). Trang chính không tự xin quyền vị trí, chỉ khi bấm "Cho phép vị trí". `comments`/`reports` không cấp quyền bảng, mọi thao tác qua RPC (`get_comments`, `add_comment`, `delete_comment`, `report`); `can_delete` chỉ nói về người gọi, không có cờ "tác giả". Trigger trên `reports` ẩn khi đủ 3 người. Lý do báo cáo chọn từ danh sách cố định.
- 2026-12-04 (GĐ3): bản đồ dùng `flutter_map` 7 + `vector_map_tiles` 8 (vẽ style OpenFreeMap liberty bằng Flutter, không platform view) + `flutter_map_marker_cluster` 1.4. Bỏ `maplibre_gl` (platform view đứng hình, khó gỡ lỗi trên A05s). `vector_map_tiles` 8 bắt buộc flutter_map ^7 (bản 10 còn beta). Ghim = ảnh thumb tròn, cụm = tròn xanh có số; bấm cụm zoom vào vùng, bấm ghim mở "Xem vị trí" 50 m. Tìm kiếm: `search_place_labels` bỏ dấu bằng `unaccent` (hàm `_fold`) + Nominatim `/search` (countrycodes=vn, limit 10) chỉ khi bấm Tìm. Bộ lọc "Bạn bè" trả rỗng tới GĐ5.
- 2026-12-03 (GĐ2): camera 0.12 (khung vuông = cắt giữa), geolocator 14 (`isMocked`, chỉ quyền khi dùng app), xử lý ảnh: flutter_image_compress giải mã + xoay theo EXIF → gói `image` cắt vuông 1080/360 (isolate) → WebP q75→35 tới khi ≤200 KB, thumb q70; EXIF bị bỏ. NSFW: nsfw_detector_flutter `NsfwDetector.load(threshold)` + `detectNSFWFromBytes` trên ảnh 360; lỗi mô hình thì cho qua (còn báo cáo). Nominatim: 1 lần `/reverse` mỗi ảnh lúc đăng, hàng đợi ≥1,1 s, cache, User-Agent `MDApp/1.0.0 (https://github.com/Dung-semi/md-app)`. Tên file Storage: `full/<uuid>.webp` + `thumb/<uuid>.webp` cùng uuid. Xóa ảnh: RPC `delete_post` trả đường dẫn → app xóa qua Storage API.
- 2026-12-03: Flutter đặt ở gốc repo; package `com.dungsemi.md`; minSdk 26. Flutter 3.50 tách Material sang gói `material_ui` → import `package:material_ui/material_ui.dart`.
- 2026-12-03: Riverpod 3 + go_router 18 (redirect theo phiên đăng nhập, StatefulShellRoute cho 4 tab). Profile tạo bằng trigger `handle_new_user` đọc `username` từ metadata lúc đăng ký; app kiểm tra trùng trước bằng RPC `is_username_available`.
- 2026-12-03: thư mục dự án `C:\dev\md-app`, Flutter SDK `C:\dev\flutter` (tránh lỗi khóa file do OneDrive đồng bộ).
- 2026-12-03: cài Flutter bằng `git clone -b stable` (dễ cập nhật bằng `flutter upgrade`).
- 2026-12-03: Supabase không tự cấp quyền API cho bảng mới → mọi migration phải tự `grant` rõ ràng cho `authenticated`/`anon` (riêng `posts` thì KHÔNG grant select, theo Mục 8.2).

## Việc người dùng cần làm tiếp
- Có thể gỡ app mẫu `hello_md` khỏi điện thoại và xóa thư mục `md-app` cũ trong OneDrive.

## Lỗi đã biết / mẹo môi trường
- Gradle (AGP) tự cài gói SDK hay thất bại vì `sdkmanager` cũ đã bị Google thay bằng CLI `android`. Thiếu gói nào → cài tay: `"%LOCALAPPDATA%\Android\Sdk\cmdline-tools\latest\bin\android.exe" sdk install <gói>` (vd `ndk/28.2.13676358`, `build-tools/36.0.0`). CLI đôi khi báo "Failed to connect to remote repository": chạy lại.
- `adb exec-out screencap` chạy được khi Impeller bật (mặc định); chỉ ra đen nếu tắt Impeller (Skia).
- Plugin `tflite_flutter` (dùng bởi nsfw_detector_flutter) build lỗi "Inconsistent JVM Target" (Java 11 vs Kotlin 25) → `android/build.gradle.kts` ép Kotlin jvmTarget theo Java của từng plugin.
- Lỗi "bản đồ đứng hình, mất ô tìm kiếm" (GĐ3) KHÔNG phải do Impeller/MapLibre: theme đặt `FilledButton` `minimumSize: Size.fromHeight(52)` (rộng vô hạn) → nút đó nằm trong `Row` làm hỏng layout cả lớp phủ (Stack `size: MISSING`). Sửa: nút trong Row phải tự đặt `minimumSize` hữu hạn. Impeller đã bật lại.
- Gỡ lỗi layout khi log không báo gì: `adb forward tcp:PORT tcp:PORT` (cổng VM service lấy trong `adb logcat -s flutter`), rồi gọi `ext.flutter.debugDumpRenderTree` qua websocket để xem cây render.
- `vector_map_tiles` in nhiều "Unhandled Exception: Cancelled" khi kéo bản đồ (hủy tải tile) — vô hại.
