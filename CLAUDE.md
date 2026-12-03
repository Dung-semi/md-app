# CLAUDE.md — Luật làm việc cho dự án MD

## Đầu mỗi phiên
1. Đọc `PROGRESS.md` (nếu chưa có thì tạo theo mẫu ở cuối `SPEC.md`).
2. Đọc phần liên quan trong `SPEC.md` cho giai đoạn đang làm. `SPEC.md` là nguồn sự thật duy nhất.
3. Nói ngắn gọn cho người dùng biết: đang ở giai đoạn nào, phiên này định làm gì.

## Cách làm
- Làm **đúng một giai đoạn** tại một thời điểm, theo Mục 13 của `SPEC.md`. Không làm trước việc của giai đoạn sau.
- Commit nhỏ, thường xuyên (mỗi việc nhỏ xong là commit). Cập nhật mục "Việc dở dang" trong `PROGRESS.md` trước khi dừng, vì có thể hết lượt giữa chừng.
- Trước khi báo xong một giai đoạn: `flutter analyze` sạch, chạy unit test, chạy kiểm thử ẩn danh (từ Giai đoạn 2), cập nhật `PROGRESS.md`, commit, rồi đưa người dùng **danh sách bước thử cụ thể trên điện thoại**. Chỉ coi là xong khi người dùng xác nhận đã thử.
- SPEC thiếu hoặc mâu thuẫn → hỏi người dùng, sửa `SPEC.md`, rồi mới code.
- Việc chỉ người dùng làm được (tạo tài khoản, bấm trên điện thoại, cắm cáp, dán SQL vào dashboard…) → dừng lại, hướng dẫn từng bước, chờ xác nhận.

## Giao tiếp
- Nói chuyện với người dùng bằng **tiếng Việt**, ngắn, dễ hiểu (người dùng là sinh viên thiết kế vi mạch, mới làm app lần đầu).
- Code, tên biến, commit message: tiếng Anh. Chữ trên giao diện app: tiếng Việt.

## Luật cứng (không được vi phạm)
1. **Không tốn tiền.** Không dùng dịch vụ nào cần gắn thẻ ngân hàng. Không dùng Firebase Storage, Google Maps, Google Places. Không nâng cấp gói.
2. **Không lộ ẩn danh.** Tuân thủ Mục 8.2, 8.3, 8.4 và 9 của `SPEC.md`: không SELECT trực tiếp bảng `posts`; đọc qua RPC; đường dẫn ảnh không chứa user id; không bật Realtime cho `posts`/`comments`.
3. **Không commit bí mật.** `env.json`, `google-services.json`, keystore, secret key `sb_secret_...` (và service role key cũ), service account: luôn nằm trong `.gitignore`. Kiểm tra `git status`/`git diff` trước mỗi commit.
4. **Không lấy vị trí nền.** Chỉ xin quyền vị trí "Khi đang dùng ứng dụng".
5. **Nominatim:** chỉ gọi khi người dùng bấm Tìm hoặc lúc đăng ảnh; ≤ 1 request/giây; có User-Agent riêng; không tự gợi ý theo từng chữ gõ. Không dùng `tile.openstreetmap.org`.
6. Chỉ chụp ảnh trong app, không thêm đường chọn ảnh từ thư viện.

## Môi trường
- Laptop Windows, điện thoại Android cắm cáp USB (gỡ lỗi USB đã bật).
- Claude Code phải chạy trên chính laptop này (app Claude tab Code, VS Code, hoặc terminal), không chạy trên cloud/web: cloud không thấy điện thoại và không có Flutter/Android SDK của máy.
- Lệnh shell chạy trên Windows (Git Bash hoặc PowerShell), không dùng WSL (WSL không thấy điện thoại cắm USB).
- Chạy app: `flutter run --dart-define-from-file=env.json`.
