# Coding Plan — Danh sách theo sự kiện hiện hành, rate sheet, sửa camera/bàn phím

Phạm vi đã được người dùng duyệt qua yêu cầu chi tiết 9 mục (chat 2026-12-04).

| # | Task | File | Xong khi (AC) | Test | Phụ thuộc | Trạng thái |
|---|---|---|---|---|---|---|
| T1 | Spec: F-01/F-04/F-05/F-14/C-01, BR-43/44, blueprint | `input/01`, `05`, `02` | spec cập nhật | – | – | ✅ |
| T2 | `pickDefaultEvent` + pin trong `EventController` | `utils/event_pick.dart`, `event_controller.dart`, `settings_controller.dart`, `pref_*` | F-01 AC1-3 | `event_pick_test.dart` | T1 | ✅ |
| T3 | `GiftListController(followActive)` + giữ `eventId` khi reset lọc | `gift_list_controller.dart`, `main.dart` | F-05 AC5 | `ui_screens_test.dart` (Danh sách theo sự kiện) | T2 | ✅ |
| T4 | UI Danh sách mới: thẻ sự kiện + sheet đổi sự kiện, trống, FAB 3 mục, thanh chọn 3 nút, bỏ "Loại sự kiện" | `gifts_tab.dart`, `gift_sheets.dart`, `gift_filter_sheet.dart` | F-05 AC4-9 | widget test | T3 | ✅ |
| T5 | Trang chủ: bỏ "Ø" | `home_tab.dart` | Trang chủ AC2 | widget test | – | ✅ |
| T6 | Rate: bỏ chữ nhận xét, sao nhảy 1→5, bottom sheet, hiện sau tour tab 0 một lần | `rate_app_dialog.dart`, `shell_screen.dart`, `tour_controller.dart`, `feedback_service.dart`, `pref_*` | F-14 AC3-4 | widget test + logic `shouldShowRateSheet` | T1 | ✅ |
| T7 | Scan: cắt ảnh theo khung, ảnh đầy khung ở màn xác nhận, nút một dòng | `scan_crop.dart`, `scan_camera_screen.dart`, `envelope_confirm_screen.dart`, `envelope_scan_controller.dart` | F-04 AC5-6 | `scan_crop_test.dart` | T1 | ✅ |
| T8 | Scan: bỏ nút "?", sửa flash + đổi camera | `scan_camera_screen.dart` | F-04 AC7 | `scan_crop_test.dart` (`nextCameraIndex`); flash/đổi camera cần máy thật | T7 | ✅ |
| T9 | Bàn phím: `effectiveViewInsets` bọc MediaQuery | `keyboard_inset.dart`, `main.dart` | C-01 | `keyboard_inset_test.dart` | T1 | ✅ |
| T10 | Chuỗi mới ×16 locale + `check_strings` | `xml_strings/*` | script sạch | `check_strings.py` | T4,T6,T8 | ✅ |
| T11 | Test, review, quality gate, tài liệu output | `docs/.../output/2026-12-04-event-scoped-list/` | gate điền xong | – | tất cả | ✅ |

## Thứ tự thực hiện
T1 → T2 → T3 → T4 → T5 → T6 → T7 → T8 → T9 → T10 → T11

## Kế hoạch lùi (rollback)
Thay đổi chỉ ở mobile, không đụng schema/API: `git revert` commit của đợt này. Pref mới (`active_event_pinned`, `rate_sheet_shown`) vô hại nếu bị bỏ.
