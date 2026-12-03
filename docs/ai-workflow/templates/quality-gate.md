# Quality Gate — <tên đợt thay đổi>

AI chấm, **con người quyết định** chuyển giao QA.

| # | Tiêu chí | Đạt? |
|---|---|---|
| 1 | `flutter analyze` không lỗi, không warning | ☐ |
| 2 | `flutter test` pass toàn bộ | ☐ |
| 3 | `py tool/check_strings.py` sạch; chuỗi mới có vi + en (+ các locale đã dịch) | ☐ |
| 4 | Backend: `npm run build`, unit + e2e pass (nếu đụng backend) | ☐ |
| 5 | Không có secret trong diff (keystore, token, google-services.json, build_run.log) | ☐ |
| 6 | Mọi AC của task có test hoặc ghi chú vì sao chưa | ☐ |
| 7 | AI Review Summary: không còn mục Cao chưa xử lý | ☐ |
| 8 | Tài liệu đã cập nhật (spec / blueprint / BR) | ☐ |
| 9 | Build release chạy được, đã gửi Firebase (nếu đợt phát hành) | ☐ |

Quyết định: ☐ Approve → Ready for Quality Assurance ☐ Quay lại bước ___
Người duyệt / ngày:
