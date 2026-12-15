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

## Hiệu năng (NFR-PERF, xem `input/06-performance-requirements.md`)
Chỉ chấm các dòng liên quan tới task; dòng không liên quan ghi "n/a". Task chỉ sửa chuỗi/màu: n/a hết.

| # | Tiêu chí | Đạt? |
|---|---|---|
| P1 | Việc nặng (ảnh, Excel, JSON lớn, sync) không chạy trên luồng UI (PERF-01) | ☐ |
| P2 | Ảnh được thu nhỏ trước khi giữ/hiển thị/gửi, không giữ nhiều bản gốc (PERF-02) | ☐ |
| P3 | Danh sách dùng builder lười, rebuild hẹp (PERF-03) | ☐ |
| P4 | Controller/stream/timer/animation/camera/video/Lottie được dispose (PERF-04) | ☐ |
| P5 | Animation/video chỉ chạy khi hiển thị, dừng khi xuống nền (PERF-05, 06) | ☐ |
| P6 | Không cấp phát lặp trong `build()`/vòng lặp nóng; không thêm khởi tạo nặng ở `main.dart` (PERF-07, 08) | ☐ |
| P7 | Đã đo trên máy yếu thật (nếu task nghi ngờ RAM/CPU) hoặc ghi rõ "chưa kiểm chứng trên thiết bị" | ☐ |

Quyết định: ☐ Approve → Ready for Quality Assurance ☐ Quay lại bước ___
Người duyệt / ngày:
