# Unit Test Results

| Lệnh | Kết quả |
|---|---|
| `flutter analyze` (mobile) | 0 lỗi, 0 warning |
| `flutter test` (mobile) | 97 test pass |
| `py tool/check_strings.py` | 16 locale đủ key, khớp placeholder |
| Backend | `npm run build` + jest 68/68 (lần chạy trước, không đổi backend đợt này) |

Test mới: QuietHours, EnvelopeAiResult, GiftSort, Money/DateFmt theo locale, màn Ngôn ngữ / Premium / Đánh giá, AppLocalize.resolve.

## Chưa kiểm chứng
- Thiết bị thật: tour theo tab, camera sau inactive, thông báo ẩn ở màn khóa, widget, camera/thư viện.
- AI đọc ảnh thật (API `read-envelope` chưa deploy lên VPS).
- IMP-02/03/04/05/09/11/12 đã sửa nhưng CHƯA có unit test riêng (theo spec còn nợ test).
