# Tiến độ MD

## Đang ở: Giai đoạn 0 — Chuẩn bị môi trường (đang làm)

## Việc dở dang (nếu hết lượt giữa chừng)
- Thư mục dự án đã chép sang `C:\dev\md-app` (bản cũ trong OneDrive vẫn còn, người dùng tự xóa khi muốn). Từ giờ chỉ làm việc ở `C:\dev\md-app`.
- Đã cài (Claude chạy winget): Git 2.56.1, Flutter 3.50.1 stable ở `C:\dev\flutter` (đã thêm vào PATH người dùng). Android Studio đang cài qua winget.
- Đã `git init -b main` + `.gitignore` (chặn env.json, google-services.json, keystore, key.properties, service account).
- Còn lại bước A: người dùng chạy trình cài đặt Android Studio lần đầu (Standard), tích Command-line Tools, `flutter doctor --android-licenses`. Sau đó bước B (Gỡ lỗi USB), C (Supabase), D (GitHub).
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
