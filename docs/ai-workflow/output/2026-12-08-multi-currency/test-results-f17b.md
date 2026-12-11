# Test results - F-17b (2026-12-09)
- Backend `npm test`: 241 pass (thêm `fx.spec.ts`: 12 ca quy đổi/FxService); `npm run test:e2e`: 50 pass; `npm run build` OK.
- Mobile `flutter test`: 281 pass (thêm 4 ca FxNote); `flutter analyze`: không lỗi (26 info/warning cũ); `check_strings`: OK 16 locale.
- Phát hiện khi test: sự kiện VND + "100 đô la" từng bị đọc thành 100.000 (nhân nghìn) trước khi quy đổi -> đã sửa đọc số theo tiền người nói.
- Chưa kiểm: tỷ giá live trên VPS, thiết bị thật.

## Bổ sung (2026-12-09): vuốt trái Sửa/Xóa ở màn Kết quả ghi âm
- Widget mới `SwipeActionRow` (`common_components/swipe_actions.dart`): vuốt trái lộ nút Sửa/Xóa, chỉ NỬA bề rộng hàng, không vuốt-hết-để-xóa; chạm hàng khi đang mở chỉ để đóng; một lúc chỉ mở một hàng; hỗ trợ RTL; không áp dụng cho bản ghi đang xử lý.
- Sửa = mở màn sửa/duyệt như chạm hàng; Xóa = hộp thoại xác nhận rồi xóa. Dùng chuỗi có sẵn (`edit`, `delete`, `delete_gift_*`).
- Test: `swipe_actions_test.dart` 5 ca (lộ đúng nửa, Sửa, Xóa, chạm để đóng, vuốt nhẹ tự đóng, enabled=false). Toàn bộ `flutter test` 286 pass.
- Chưa kiểm: cảm giác vuốt trên máy thật, RTL trên máy thật. Chưa áp cho tab Danh sách quà (chỉ màn Kết quả ghi âm theo yêu cầu).

## Bổ sung (2026-12-09): quyền micro + quyền thông báo
- Micro: kiểm tra `status` trước, chỉ `request()` khi chưa cấp và chưa bị từ chối vĩnh viễn (`recording_controller.dart`).
- Thông báo: bỏ xin quyền lúc mở app (shell); xin MỘT lần khi vào màn nhập thông tin sự kiện lần đầu (`notif_permission.dart`, gọi ở `event_edit_screen.dart`). Cài đặt thông báo vẫn xin khi bật công tắc chính.
- `flutter test` 286 pass, analyze không lỗi mới. Chưa kiểm trên máy Android 13+ thật.

## Đổi tên app GiftFlow / GiftFlow AI -> Gift Voice (2026-12-10)
- Đổi TÊN HIỂN THỊ: nhãn launcher (AndroidManifest, Info.plist), `AppConfig.appName`, tiêu đề GetMaterialApp, splash, chuỗi 16 locale, tên sheet + file Excel (`GiftVoice_*.xlsx`; dọn file tạm vẫn xóa cả tiền tố cũ `GiftFlow_`), thông báo, widget, Swagger/log backend, tài liệu.
- KHÔNG đổi (định danh kỹ thuật, đổi sẽ gãy): applicationId/package `com.asc.gift_flow`, tên package Dart `gift_flow`, class `GiftFlowApp`, MethodChannel `giftflow/*`, scheme `giftflow://`, kênh thông báo `giftflow_*`, domain API `giftflow-api...`, đường dẫn VPS `/opt/giftflow`, tên DB/container, Play product id `giftflow_*`, tên npm `giftflow-api`.
- Test: flutter 295 pass, backend 251 + 50 e2e pass, check_strings OK.
