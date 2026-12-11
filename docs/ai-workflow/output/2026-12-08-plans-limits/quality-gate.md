# Quality Gate — Gói Free / Basic / Pro (hạn mức theo ngày + dùng thử 20 ngày)

AI chấm, **con người quyết định** chuyển giao QA.

| # | Tiêu chí | Đạt? |
|---|---|---|
| 1 | `flutter analyze` không lỗi, không warning | ☐ 0 lỗi; còn 1 warning cũ ở test (`_cfgs`) |
| 2 | `flutter test` pass toàn bộ | ☑ 266/266 |
| 3 | `py tool/check_strings.py` sạch; chuỗi mới có vi + en (+ các locale đã dịch) | ☑ |
| 4 | Backend: build, unit + e2e pass | ☑ 74 + 50 |
| 5 | Không có secret trong diff | ☑ |
| 6 | Mọi AC của task có test hoặc ghi chú vì sao chưa | ☑ (chưa: Play Billing thật, AI thật) |
| 7 | AI Review Summary: không còn mục Cao chưa xử lý | ☑ mục Cao đã được chủ sản phẩm quyết định: dùng thử tính từ lúc tạo tài khoản (tài khoản Free cũ hết hạn ngay khi deploy) |
| 8 | Tài liệu đã cập nhật (spec / blueprint / BR) | ☑ 01, 04, 05 |
| 9 | Build release chạy được, đã gửi Firebase | ☐ chưa build đợt này |

Quyết định: ☐ Approve → Ready for Quality Assurance ☐ Quay lại bước ___
Người duyệt / ngày:
