# Báo cáo QA toàn app (GiftFlow AI)

Phạm vi: Flutter `mobile/` + NestJS `backend/`. Chạy tự động trên host (widget test + sqflite ffi), bổ sung quét tĩnh.
Kết quả cuối: `flutter test` **262/262 pass**, `flutter analyze` 0 error (chỉ info/warning import thừa ở test), `check_strings` sạch 16 locale, backend jest **73/73 pass**.

## 1. Ma trận màn hình (`test/qa_screens_matrix_test.dart`)
Mỗi màn chạy 3 cấu hình: sáng 390x844 / tối 360x640 chữ 1.3x (máy nhỏ) / sáng 430x932 chữ 0.9x. Tiêu chí: render không exception, không overflow.

| Màn | Kết quả |
|---|---|
| Home (rỗng + có dữ liệu) | Pass |
| Tab Sự kiện / Tab Quà / Tab Cài đặt | Pass |
| Chi tiết sự kiện (4 tab) | Pass (đã sửa overflow, mục 4) |
| Tạo / Sửa sự kiện | Pass |
| Thêm / Sửa quà | Pass |
| Kế hoạch (Ngân sách, Khách mời) | Pass (đã sửa EmptyState) |
| Lịch đi mừng (Invitations) | Pass |
| Thống kê, Xuất file, Widgets | Pass |
| Premium, Ngôn ngữ, Shell | Pass |
| Cài đặt thông báo, Âm thanh, Giờ yên lặng | Pass |
| Quyền riêng tư, Điều khoản, Hồ sơ, Tuỳ chọn ghi âm, Sao lưu, Giới thiệu | Pass |
| Onboarding, Đăng nhập, Kết quả ghi âm | Pass |

## 2. Kịch bản luồng (`test/qa_flows_test.dart`, mỗi luồng x 3 cấu hình)
| Mã | Kịch bản | Kết quả |
|---|---|---|
| KB-01 | Thêm quà thủ công: validate rỗng, lưu thành công | Pass |
| KB-02 | Số tiền 0 / vượt trần bị chặn | Pass |
| KB-03 | Sửa quà | Pass |
| KB-04 | Tìm kiếm trong tab Quà | Pass |
| KB-05 | Xoá + hoàn tác quà | Pass |
| KB-06 | Tạo sự kiện | Pass |
| KB-07 | Chuyển 4 tab chi tiết sự kiện | Pass |
| KB-08 | Kế hoạch: thêm/xoá/hoàn tác hạng mục, ngân sách, mẫu | Pass |
| KB-09 | Khách mời: thêm hàng loạt, trạng thái, xoá/hoàn tác | Pass |
| KB-10 | Sheet hạng mục kế hoạch | Pass |
| KB-11 | Vòng đời lời mời (thêm, trạng thái, xoá) | Pass |
| KB-12 | Công tắc cài đặt + đổi giao diện | Pass |
| KB-13 | Home rỗng + lời chào theo buổi | Pass (sau sửa lỗi mục 4) |
| KB-14 | Premium: tiếp tục | Pass |

## 3. Test khác
Unit/widget có sẵn (dialog, time picker, lời nhắc BR-47, plan, quota...) pass; `analytics_test.dart` mới (4 test) pass; backend jest 73/73.

## 4. Lỗi tìm thấy và đã sửa
1. Chi tiết sự kiện: hàng "quick_title / ev_voice_btn" tràn ngang ở chữ 1.3x → bọc `Flexible`, 1 dòng + ellipsis.
2. `EmptyState` tràn khi nằm trong khung cao cố định → thêm `compact`, cuộn khi bị giới hạn chiều cao.
3. `ListTile` trong `SoftCard` mất hiệu ứng chạm → `SoftCard` bọc `Material` trong suốt.
4. **Crash**: `ConcurrentModificationError` trong `EventController.refreshTotals` (sửa danh sách khi đang lặp) → lặp trên `events.toList()`.
5. Lịch nhắc "trước 3 giờ" sửa đúng 3 giờ (trước đó khác); test cập nhật.

## 5. Quét tĩnh nguy cơ crash
`firstWhere`/`.first` trên danh sách có thể rỗng: các chỗ chính (`pickDefaultEvent`, recording, initials) đã có guard. `EventController.save` với id không tồn tại vẫn ném lỗi (id luôn lấy từ danh sách hiện có, chấp nhận).

## 6. Chưa tự động kiểm được — cần test trên máy thật
- Quét phong bì bằng camera, ghi âm/nhận giọng nói (plugin native).
- Thanh toán thật Google Play Billing, khôi phục mua, quảng cáo AdMob.
- Thông báo nhắc lịch đi mừng đúng giờ (20:00 hôm trước và trước 3 giờ), widget màn hình chính.
- Đăng nhập Google, sao lưu/khôi phục qua server.
- Event analytics thật tới Firebase DebugView.
- Chạm biên: hết hạn mức gói free (50 phong bì), AI 429.
