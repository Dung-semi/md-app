# Tiến độ MD

## Đang ở: Giai đoạn 2 — Chụp và đăng ảnh, "Ảnh của tôi" (đang làm)

## Việc dở dang (nếu hết lượt giữa chừng)
- Bắt đầu GĐ2: chọn gói camera/geolocator/nén ảnh/nsfw, viết migration `posts` + RPC + bucket `photos`, kiểm thử ẩn danh mục 9.1–9.3.

## Đã xong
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
- 2026-12-03: Flutter đặt ở gốc repo; package `com.dungsemi.md`; minSdk 26. Flutter 3.50 tách Material sang gói `material_ui` → import `package:material_ui/material_ui.dart`.
- 2026-12-03: Riverpod 3 + go_router 18 (redirect theo phiên đăng nhập, StatefulShellRoute cho 4 tab). Profile tạo bằng trigger `handle_new_user` đọc `username` từ metadata lúc đăng ký; app kiểm tra trùng trước bằng RPC `is_username_available`.
- 2026-12-03: thư mục dự án `C:\dev\md-app`, Flutter SDK `C:\dev\flutter` (tránh lỗi khóa file do OneDrive đồng bộ).
- 2026-12-03: cài Flutter bằng `git clone -b stable` (dễ cập nhật bằng `flutter upgrade`).
- 2026-12-03: Supabase không tự cấp quyền API cho bảng mới → mọi migration phải tự `grant` rõ ràng cho `authenticated`/`anon` (riêng `posts` thì KHÔNG grant select, theo Mục 8.2).

## Việc người dùng cần làm tiếp
- Có thể gỡ app mẫu `hello_md` khỏi điện thoại và xóa thư mục `md-app` cũ trong OneDrive.

## Lỗi đã biết / mẹo môi trường
- Gradle (AGP) tự cài gói SDK hay thất bại vì `sdkmanager` cũ đã bị Google thay bằng CLI `android`. Thiếu gói nào → cài tay: `"%LOCALAPPDATA%\Android\Sdk\cmdline-tools\latest\bin\android.exe" sdk install <gói>` (vd `ndk/28.2.13676358`, `build-tools/36.0.0`). CLI đôi khi báo "Failed to connect to remote repository": chạy lại.
- Ảnh `adb exec-out screencap` của app Flutter trên máy này ra màu đen → kiểm tra bằng `adb shell dumpsys activity activities | grep topResumedActivity` hoặc nhờ người dùng nhìn.
