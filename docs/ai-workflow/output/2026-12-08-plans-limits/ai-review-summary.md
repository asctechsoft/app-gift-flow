# AI Review Summary — Gói Free / Basic / Pro

Phạm vi review: diff backend `quotas/*`, `gifts.service.ts`, `auth.service.ts`; mobile `plan_service.dart`, `premium_screen.dart`, controller; chuỗi 16 locale.

| Mức | File:dòng | Vấn đề | Đề xuất | Quyết định (người) |
|---|---|---|---|---|
| Cao | `quotas.service.ts` `trialOf` | **Tài khoản Free hiện có tạo hơn 20 ngày trước sẽ hết dùng thử ngay khi deploy** (tester/dev đang dùng) | Quyết định trước khi deploy: chấp nhận, hoặc đặt mốc dùng thử = ngày deploy cho tài khoản cũ (cột `trial_started_at` hoặc `FREE_TRIAL_GRANDFATHER_UNTIL`) | ☑ bỏ qua - chủ sản phẩm chốt 2026-12-08: tính từ lúc tạo tài khoản, không ân hạn cho tài khoản cũ |
| Trung bình | `auth.service.ts` guest | Cài lại app/xoá dữ liệu = guest mới = 20 ngày dùng thử mới (BR-23 chỉ giới hạn 20 guest mới/IP/ngày) | Khuyến khích đăng nhập Google; xem xét gắn dùng thử theo thiết bị/Play account khi bán thật | ☐ sửa ☐ bỏ qua |
| Trung bình | `plan_service.dart` `trialExpired` | Chưa đồng bộ /me lần nào (offline từ đầu) thì client coi là chưa hết dùng thử; server vẫn chặn khi sync | Chấp nhận (local-first); phòng thủ chính ở server | ☐ sửa ☐ bỏ qua |
| Thấp | `usage_quotas.period` | Dòng tháng cũ `YYYY-MM` còn trong DB (không dùng nữa) | Có thể dọn bằng migration sau | ☐ sửa ☐ bỏ qua |
| Thấp | `QUOTA_LIMIT_PER_PERIOD` | Biến config còn tồn tại nhưng không còn tác dụng chặn | Xoá ở lần dọn config tiếp theo | ☐ sửa ☐ bỏ qua |

## Danh mục đã soi
- Logic/async: quota trừ nguyên tử giữ nguyên; Pro voice không giới hạn vẫn qua trần toàn hệ thống và hoàn lượt khi lỗi; `release` dùng kỳ ngày.
- Bảo mật: không log dữ liệu cá nhân; không thêm secret; 403 `trial_expired` không lộ thông tin.
- Hiệu năng: thêm 1 truy vấn `users` mỗi lần `reserve`/thêm phong bì (nhẹ, theo khoá chính).
- Quy ước: prefs qua `PrefStore`/`PrefConst`, chuỗi `.tr`, nút một dòng không đổi.
- Đa ngôn ngữ: chuỗi tham số `%1$s`, đã dịch ko/ja/zh/id; locale còn lại là bản tiếng Anh.
- Test: đủ ca chính + ca hết dùng thử + ca Google; thiếu ca qua nửa đêm UTC.
