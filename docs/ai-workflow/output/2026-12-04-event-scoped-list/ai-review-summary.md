# AI Review Summary — Danh sách theo sự kiện hiện hành, rate sheet, sửa camera/bàn phím

Phạm vi review: diff làm việc chưa commit (mobile + docs/ai-workflow/input 01/02/05), `main` @ 9c47dc6.

| Mức | File:dòng | Vấn đề | Đề xuất | Quyết định (người) |
|---|---|---|---|---|
| Cao (đã sửa) | `utils/scan_crop.dart` `cropJpegSync` | Ném exception khi byte không phải ảnh → lưu ảnh chụp có thể lỗi | try/catch, trả ảnh gốc (đã sửa + test) | ✅ đã sửa |
| Cao (đã sửa) | `screen_gifts/gift_sheets.dart:403` | `const BoxDecoration` dùng `AppColors.chip` (không const) → không compile | bỏ `const` (đã sửa, analyze sạch) | ✅ đã sửa |
| Trung | `screen_scan/scan_camera_screen.dart` | Cắt theo khung giả định xem trước và ảnh chụp cùng tỉ lệ; máy có preview/capture khác tỉ lệ sẽ lệch vài % | Thử trên 2-3 máy thật; nếu lệch thì đọc `previewSize` thực của ảnh chụp | ☐ sửa ☐ bỏ qua (cần máy thật) |
| Trung | `utils/keyboard_inset.dart` | Bản sửa toàn cục `MediaQuery`; nếu Android không thu nhỏ cửa sổ (edge-to-edge) thì tự không làm gì (đã có test) — cần xác nhận trên máy | Thử Android 13/14/15, bàn phím nổi | ☐ sửa ☐ bỏ qua (cần máy thật) |
| Thấp | `screen_gifts/gifts_tab.dart` | Nút "+" (cố định bottom 178) có thể che amount/badge của dòng cuối cùng khi cuộn | Chấp nhận như FAB thông thường; kiểm tra bằng mắt trên máy thật | ☐ sửa ☐ bỏ qua |
| Thấp | `gifts_tab.dart:325,382` | `use_build_context_synchronously` (info) | Bọc `if (!mounted)`/dùng `Get` | ☐ sửa ☐ bỏ qua |
| Thấp | `screen_gifts/gift_sheets.dart` | `showAddMenu()` cũ còn dùng ở `event_detail_screen` song song `showGiftAddMenu()` mới | Gộp ở đợt sau | ☐ sửa ☐ bỏ qua |
| Thấp | chuỗi | Locale chưa dịch (ar/de/es/fa/fr/it/pt/ru/tr) dùng bản tiếng Anh cho 9 khoá mới — đúng quy ước repo | Dịch ở đợt i18n | ☐ sửa ☐ bỏ qua |

## Danh mục đã soi
- Logic/async/vòng đời: `_openCamera` huỷ controller cũ sau khi gỡ khỏi cây (nguyên nhân màn đen); `RateStars` huỷ timer ở `dispose`; `_maybeShowRateSheet` kiểm tra `mounted`/tour/tab.
- Bảo mật & riêng tư: không thêm secret, không log dữ liệu cá nhân; ảnh phong bì chỉ xử lý cục bộ trước khi gửi AI như cũ.
- Hiệu năng: cắt ảnh chạy trong isolate (`compute`); thanh chọn/Obx chỉ rebuild phần cần.
- Quy ước: prefs qua `PrefStore`/`PrefConst`/`PrefDefaults`; chuỗi `.tr`; nút một dòng (`FittedBox`+`maxLines:1`); không đụng DB schema/API.
- Đa ngôn ngữ: 9 khoá mới + `gifts_subtitle` đủ 16 locale, `check_strings` sạch; nút dùng `FittedBox` chống tràn.
- Test: có ca chính + biên + lỗi (ảnh hỏng, ngoài khung, không có sự kiện).
