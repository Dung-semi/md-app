# Tiến độ MD

## Đang ở: Giai đoạn 0 — Chuẩn bị môi trường (đang làm)

## Việc dở dang (nếu hết lượt giữa chừng)
- Thư mục dự án đã chép sang `C:\dev\md-app` (bản cũ trong OneDrive vẫn còn, người dùng tự xóa khi muốn). Từ giờ chỉ làm việc ở `C:\dev\md-app`.
- Bước A XONG (Claude tự cài): Git 2.56.1; Flutter 3.50.1 stable ở `C:\dev\flutter`; Android Studio 2026.2.2 (JBR = JDK 25, `JAVA_HOME` + `flutter config --jdk-dir` trỏ vào đó); Android SDK ở `%LOCALAPPDATA%\Android\Sdk` (cmdline-tools 24, platform-tools 37.0.3, build-tools 37.0.0, platforms android-36 và android-37.2). `ANDROID_HOME` và platform-tools đã vào PATH người dùng. `flutter doctor`: Android ✅ (Visual Studio ❌ không cần).
- Lưu ý: Google đã thay `sdkmanager` bằng CLI mới `android sdk ...` (trong `cmdline-tools\latest\bin\android.exe`); license không cần chấp nhận riêng nữa.
- Đã `git init -b main` + `.gitignore` (chặn env.json, google-services.json, keystore, key.properties, service account).
- Bước B XONG phía máy tính: điện thoại Samsung Galaxy A05s (SM-A057F, Android 15, id `R7AWA08T43D`) đã nhận qua adb. App mẫu `C:\dev\hello_md` (ngoài repo, xóa được) build + cài + mở được; người dùng đã xác nhận thấy app trên điện thoại (2026-12-03).
- Lỗi đã gặp: Gradle (AGP) tự cài NDK thất bại vì `sdkmanager` cũ đã bị thay. Đã cài tay `ndk/28.2.13676358` và `build-tools/36.0.0` bằng `android sdk install`. Nếu sau này báo thiếu gói SDK khác (cmake, platform…) → cài tay bằng `"%LOCALAPPDATA%\Android\Sdk\cmdline-tools\latest\bin\android.exe" sdk install <gói>`. CLI này đôi khi báo "Failed to connect to remote repository": chạy lại là được.
- Ảnh chụp `adb exec-out screencap` của app Flutter trên máy này ra màu đen → kiểm tra màn hình bằng `dumpsys activity` hoặc nhờ người dùng nhìn.
- Tiếp theo: bước C (Supabase) và D (GitHub), người dùng đang làm; sau đó tạo `env.json` (không commit) và `env.example.json`, đổi git email sang noreply, thêm remote.
- Trước khi push lên GitHub công khai: cân nhắc đổi git email sang địa chỉ noreply của GitHub để không lộ Gmail trong commit.

## Đã xong
- [x] 2026-12-03: rà SPEC, sửa SPEC theo 8 đề xuất (người dùng đồng ý): publishable/secret key; xóa file qua Storage API + policy SELECT/DELETE chỉ cho chủ file; xác minh nhà phát triển Android ở GĐ9; package name riêng chốt ở GĐ1; dự án ngoài OneDrive; hạn mức Supabase mới; PostGIS bật bằng migration; ghi chú gói maplibre và nsfw.

## Quyết định kỹ thuật
- 2026-12-03: thư mục dự án `C:\dev\md-app`, Flutter SDK `C:\dev\flutter` (tránh lỗi khóa file do OneDrive đồng bộ).
- 2026-12-03: cài Flutter bằng `git clone -b stable` (dễ cập nhật bằng `flutter upgrade`).

## Việc người dùng cần làm tiếp
- Mở phiên Claude Code mới ở `C:\dev\md-app`.
- Bước A: cài Git, Android Studio, Flutter; chấp nhận license.
- Bước B: bật Gỡ lỗi USB trên điện thoại, cắm cáp.
- Bước C: tạo dự án Supabase (Free, Singapore), tắt "Confirm email", lấy URL + publishable key.
- Bước D: tạo repo GitHub `md-app` (công khai).

## Lỗi đã biết
- (chưa có)
