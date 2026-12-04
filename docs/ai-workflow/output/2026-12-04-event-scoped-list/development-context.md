# Development Context — Danh sách theo sự kiện hiện hành, rate sheet, sửa camera/bàn phím

- Ngày: 2026-12-04 · Người duyệt: Duc Nguyen (yêu cầu chi tiết 9 mục trong chat = phạm vi được duyệt) · Phạm vi: mobile (backend không đổi)

## Mục tiêu
Tab Danh sách đang trộn tiền mừng của mọi sự kiện nên không rõ nhập cho sự kiện nào. Chuyển sang mô hình
"một sự kiện hiện hành" dùng chung cho Trang chủ, Danh sách, giọng nói, quét AI, nhập nhanh; làm lại UI Danh sách;
thêm rate bottom sheet sau tour; sửa các lỗi UI camera và bàn phím.

## Tính năng / AC liên quan
- F-01 (sự kiện hiện hành), F-04 (AC5-8), F-05 (AC4-9), Trang chủ, F-14 (AC3-4), C-01 — xem `input/01-specification-package.md`.

## Quy tắc nghiệp vụ liên quan
- BR-43 (chọn sự kiện hiện hành), BR-44 (rate sheet một lần), BR-34 (rate dialog), BR-39 (tour theo tab), BR-09/BR-11.

## Dữ liệu & API liên quan
- Không đổi bảng/endpoint. `GiftFilter.eventId` đã có; thêm pref cục bộ `active_event_pinned`, `rate_sheet_shown`.

## File / module sẽ đụng tới
| File | Lý do |
|---|---|
| `lib/utils/event_pick.dart` (mới) | hàm thuần chọn sự kiện mặc định |
| `lib/utils/keyboard_inset.dart` (mới) | trừ phần inset bị cộng đôi |
| `lib/utils/scan_crop.dart` (mới) | tính vùng cắt theo khung quét + cắt ảnh |
| `lib/controller/event_controller.dart` | active tự chọn + pin |
| `lib/controller/gift_list_controller.dart` | `followActive` |
| `lib/controller/settings_controller.dart`, `configs/pref_*.dart` | pref pin / rate sheet |
| `lib/presentation/screen_gifts/gifts_tab.dart`, `gift_sheets.dart`, `gift_filter_sheet.dart` | UI Danh sách mới |
| `lib/presentation/screen_home/home_tab.dart` | bỏ "Ø" |
| `lib/presentation/dialogs/rate_app_dialog.dart`, `screen_shell/shell_screen.dart`, `tour/tour_controller.dart` | rate dialog/sheet |
| `lib/presentation/screen_scan/scan_camera_screen.dart`, `envelope_confirm_screen.dart`, `controller/envelope_scan_controller.dart` | camera, cắt ảnh, nút một dòng |
| `lib/main.dart` | bọc MediaQuery sửa viewInsets |
| `lib/xml_strings/values*/strings.xml` | chuỗi mới (16 locale) |

## Không được đụng
Backend, schema SQLite, outbox/sync, logic AI (chỉ đọc tên), `Money`/`DateFmt`.

## Rủi ro & giả định
- Không có thiết bị Android thật/emulator trong môi trường này: camera (flash, đổi camera, cắt khung) và
  bàn phím chỉ kiểm bằng unit/widget test + đọc code; cần kiểm lại trên máy thật.
- Nguyên nhân lỗi bàn phím suy ra từ ảnh chụp (khoảng trống = chiều cao bàn phím) và phép tính bố cục: cửa sổ bị `adjustResize`
  thu nhỏ trong khi `MediaQuery.viewInsets.bottom` vẫn báo đủ chiều cao bàn phím → cộng đôi.
- "Sự kiện hiện hành" chọn thủ công được ghim (không tự nhảy sang sự kiện đang diễn ra khác) — quyết định thiết kế, ghi ở BR-43.
