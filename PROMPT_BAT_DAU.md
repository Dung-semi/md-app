# Prompt dán vào Claude Code

## Cách dùng
1. Tạo một thư mục trống trên laptop, ví dụ `D:\md-app`.
2. Giải nén `md-app.zip` vào thư mục đó (gồm `SPEC.md`, `CLAUDE.md` và thư mục `assets/logo/`).
3. Mở Claude Code **chạy trên laptop** và chọn thư mục đó. Cách nào cũng được:
   - App Claude trên máy tính → tab **Code** → chọn thư mục `D:\md-app` (chọn phiên chạy trên máy, **không** chọn phiên cloud).
   - Hoặc VS Code có extension Claude Code, mở thư mục `D:\md-app`.
   - Hoặc mở terminal trong thư mục đó và gõ `claude`.
   - **Không dùng** Claude Code trên web (claude.ai/code) hay phiên cloud: chúng chạy trên máy chủ của Anthropic, không thấy điện thoại cắm vào laptop và không chạy được Flutter/Android Studio trên máy bạn.
4. Dán **Prompt lần đầu** bên dưới.
5. Mỗi lần mở phiên mới (hoặc sau khi hết lượt), dán **Prompt các lần sau**.

---

## Prompt lần đầu

```
Chào bạn. Thư mục này là dự án app điện thoại "MD": mạng xã hội ảnh kiểu Locket, mỗi ảnh được ghim đúng vị trí chụp trên bản đồ để mọi người tham khảo địa điểm trước khi tới.

Toàn bộ yêu cầu đã được chốt trong SPEC.md; luật làm việc nằm trong CLAUDE.md. Hãy:

1. Đọc kỹ CLAUDE.md và toàn bộ SPEC.md.
2. Nếu có chỗ nào trong SPEC mâu thuẫn, không làm được với gói miễn phí, hoặc thông tin về thư viện/dịch vụ đã cũ (kiểm tra lại trên mạng nếu cần), liệt kê cho tôi trước, kèm đề xuất sửa. Chưa viết code.
3. Tạo PROGRESS.md theo mẫu cuối SPEC.md và khởi tạo git.
4. Bắt đầu Giai đoạn 0: kiểm tra máy tôi đã cài gì (git, flutter, Android SDK, adb), rồi hướng dẫn tôi từng bước phần còn thiếu. Tôi dùng Windows và điện thoại Android, mới làm app lần đầu, nên hướng dẫn cụ thể bấm vào đâu.

Nói chuyện với tôi bằng tiếng Việt. Làm từng giai đoạn một, xong giai đoạn nào thì đưa tôi danh sách bước thử trên điện thoại và chờ tôi xác nhận rồi mới sang giai đoạn tiếp.
```

---

## Prompt các lần sau

```
Đọc CLAUDE.md và PROGRESS.md, rồi làm tiếp từ chỗ đang dở. Nói ngắn gọn cho tôi biết đang ở giai đoạn nào và phiên này định làm gì trước khi bắt đầu.
```

---

## Mẹo
- Nếu Claude Code định làm điều trái với SPEC (ví dụ dùng Google Maps, lưu ảnh lên Firebase, đặt user id trong đường dẫn ảnh), nhắc nó: "Kiểm tra lại CLAUDE.md, luật cứng số …".
- Muốn đổi yêu cầu: bảo Claude Code sửa `SPEC.md` trước, rồi mới sửa code.
- Dự án Supabase miễn phí tự tạm dừng nếu 1 tuần không ai dùng: vào dashboard Supabase bấm "Restore" là chạy lại.
