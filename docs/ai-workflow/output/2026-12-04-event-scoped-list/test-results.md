# Unit Test Results — Danh sách theo sự kiện hiện hành, rate sheet, sửa camera/bàn phím

Ngày chạy: 2026-12-04. Môi trường: máy dev Windows, không có thiết bị Android.
Lưu ý môi trường: package riêng `asc_common` (`../../asc_common`) **không có trên máy**, nên analyze/test được chạy trên
**bản sao dự án ở thư mục tạm** với một stub tối thiểu của `asc_common` (AscLocale đọc XML + `%N$s`→`@argsN`, AppTouchable,
AscConnectivity...). Stub không nằm trong repo. Cần chạy lại bằng `asc_common` thật trước khi phát hành.

| Lệnh | Kết quả | Ghi chú |
|---|---|---|
| `flutter analyze` (mobile) | 0 error, 0 warning | còn 72 `info` có sẵn từ trước (`flutter/material.dart` deprecated, `cacheExtent`...), không phải của đợt này |
| `flutter test` (mobile) | **137 pass / 0 fail** | gồm 40 test mới (37 ở 4 file mới + 3 trong `ui_screens_test.dart`) (xem dưới) |
| `python tool/check_strings.py` (mobile) | sạch cả 16 locale | missing [] / placeholder-mismatch [] |
| `npm run build` / `npm test` (backend) | không chạy | đợt này không đụng backend |

## Test mới / đã sửa
| Test | Bao phủ AC/BR |
|---|---|
| `event_pick_test.dart` (8) | BR-43, F-01 AC1-4: rỗng→null, ưu tiên đang diễn ra > sắp tới > đã qua, nhiều sự kiện đang diễn ra, sự kiện đã đóng, biên 7 ngày |
| `keyboard_inset_test.dart` (11) | C-01: hàm `effectiveKeyboardInset`, `KeyboardInsetFix.apply` (đóng/mở/xoay), hồi quy widget: không sửa thì trừ bàn phím 2 lần (nội dung 152px), có sửa thì 452px trong cửa sổ 500px |
| `scan_crop_test.dart` (12) | F-04 AC5: `cropRectForFrame` (cùng tỉ lệ, cover 9:16, kẹp ngoài ảnh), `cropJpegSync` (kích thước, kẹp, ảnh hỏng), `cropJpeg` isolate; F-04 AC8: `nextCameraIndex` |
| `rate_sheet_test.dart` (6) | BR-44 `rateSheetDue`; F-14 AC4 `RateStars` tự chạy 1→5 rồi 5 sao vàng, chạm đổi sao, tắt autoplay |
| `ui_screens_test.dart` (sửa harness + 3 test mới + bổ sung assert vào test Trang chủ/Danh sách/Dialog) | F-01 AC2 (Danh sách tự hiện sự kiện đang diễn ra, chỉ phong bì của nó); F-05 AC7-8 (chưa chọn không có thanh; chọn → "Đã chọn: 1 / Chỉnh sửa / Xóa", không "Xác nhận"); F-01 AC1 (không có sự kiện → trạng thái trống, không nút "+"); Trang chủ không còn "Ø"; dialog + bottom sheet rate: không "Tuyệt vời!", 5 sao vàng, sheet đánh dấu đã hiện |

Ảnh chụp màn hình test (`test/_shots/`, git-ignored) đã xem: Danh sách, thanh chọn, trạng thái trống, rate sheet đúng thiết kế.

Lỗi tìm thấy nhờ test: `cropJpegSync` ném lỗi với dữ liệu không phải ảnh → đã bọc try/catch, trả ảnh gốc.

## Chưa kiểm chứng được (trung thực)
- **Camera trên thiết bị thật**: flash bật/tắt, đổi camera (hết màn đen), cắt ảnh theo khung. Logic thuần (chọn camera, toạ độ cắt, cắt JPEG) đã có test;
  phần plugin `camera` (dispose/khởi tạo controller, `setFlashMode`) chưa chạy được. Giả định cắt ảnh: tỉ lệ xem trước và ảnh chụp trùng nhau.
- **Bàn phím**: bản sửa dựa trên phân tích số đo từ ảnh lỗi (adjustResize + viewInsets). Test mô phỏng MediaQuery/kích thước cửa sổ, chưa thử với bàn phím Android thật
  (đặc biệt Android 15 edge-to-edge, bàn phím nổi, đa cửa sổ).
- **Rate sheet sau tour**: logic điều kiện có test; luồng "tour Trang chủ kết thúc → sheet" qua `ShellController` chưa test tự động (tour overlay cần máy thật/integration test).
- **AI đọc phong bì thật** và đồng bộ backend: không đổi trong đợt này, không chạy lại.
- Chạy với `asc_common` thật (xem ghi chú đầu file).
