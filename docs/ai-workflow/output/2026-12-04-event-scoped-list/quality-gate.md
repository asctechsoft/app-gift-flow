# Quality Gate — Danh sách theo sự kiện hiện hành, rate sheet, sửa camera/bàn phím

AI chấm, **con người quyết định** chuyển giao QA.

| # | Tiêu chí | Đạt? |
|---|---|---|
| 1 | `flutter analyze` không lỗi, không warning | ✅ (0 error/0 warning; 72 info có sẵn) — chạy với stub `asc_common` |
| 2 | `flutter test` pass toàn bộ | ✅ 137/137 — chạy với stub `asc_common` |
| 3 | `check_strings.py` sạch; chuỗi mới có vi + en (+ các locale đã dịch) | ✅ 16 locale |
| 4 | Backend: build + test (nếu đụng backend) | n/a — không đụng backend |
| 5 | Không có secret trong diff | ✅ (không thêm file cấu hình; `.vscode/` chưa track, **không** đưa vào commit) |
| 6 | Mọi AC của task có test hoặc ghi chú vì sao chưa | ⚠ AC camera (flash/đổi camera/cắt theo khung thực tế), bàn phím thật, luồng sheet sau tour: chỉ test phần logic — ghi trong test-results |
| 7 | AI Review Summary: không còn mục Cao chưa xử lý | ✅ (2 mục Cao đã sửa; còn 2 mục Trung cần máy thật) |
| 8 | Tài liệu đã cập nhật (spec / blueprint / BR) | ✅ 01, 02, 05 |
| 9 | Build release chạy được, đã gửi Firebase | ☐ chưa — không thuộc đợt này |

Quyết định: ☐ Approve → Ready for Quality Assurance ☐ Quay lại bước ___
Người duyệt / ngày:
