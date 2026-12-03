<p align="center"><img src="assets/logo/md_logo_1024.png" width="120" alt="MD logo"></p>

# MD

Mạng xã hội ảnh kiểu Locket: chụp ảnh trong app, ảnh được ghim đúng vị trí chụp trên bản đồ để người khác tham khảo địa điểm trước khi tới.

> Dự án cá nhân, đang phát triển. Chỉ có bản Android. Đặc tả đầy đủ: [SPEC.md](SPEC.md) · Tiến độ: [PROGRESS.md](PROGRESS.md)

## Công nghệ

- Flutter (Dart), Riverpod, go_router
- Supabase (Postgres + PostGIS, Auth, Storage, Realtime) — gói miễn phí
- Bản đồ: MapLibre + OpenFreeMap; tìm địa điểm: Nominatim (OpenStreetMap)

## Chạy thử

Cần: Flutter (stable), Android SDK, một điện thoại Android bật Gỡ lỗi USB.

1. Tạo dự án Supabase (gói Free). Trong **Authentication → Sign In / Providers**: tắt **Confirm email**.
2. Mở **SQL Editor**, chạy lần lượt các file trong [`supabase/migrations/`](supabase/migrations/) theo thứ tự tên.
3. Chép `env.example.json` thành `env.json` rồi điền **Project URL** và **Publishable key** (`sb_publishable_...`) của dự án. `env.json` đã nằm trong `.gitignore`, không commit file này.
4. Chạy:
   ```
   flutter pub get
   flutter run --dart-define-from-file=env.json
   ```

## Bảo mật

- Không bao giờ đưa vào app hay git: secret key (`sb_secret_...`), mật khẩu database, `google-services.json`, keystore.
- Ảnh ẩn danh được bảo vệ ở máy chủ (RLS + hàm RPC), xem SPEC mục 8–9.

## Bản quyền dữ liệu bản đồ

© OpenStreetMap contributors · OpenFreeMap
