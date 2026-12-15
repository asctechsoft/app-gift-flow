# 06 — Yêu cầu hiệu năng (NFR-PERF) — RAM, CPU trên máy yếu

Áp dụng cho mọi task ở `mobile/`. Nguồn: tài liệu "Tối ưu ứng dụng Android — Memory và CPU"
(quy trình đo → sửa → đo lại) và ngưỡng Android vitals của Google Play.

## Bối cảnh

- Google Play theo dõi tỷ lệ crash (ngưỡng chung 1,09%), ANR (0,47%) và dung lượng bộ nhớ app
  (trần 2 GB khi hiển thị trên nhóm máy 4 GB RAM, áp dụng từ 15/02/2027 theo tài liệu nguồn).
  Vượt ngưỡng có thể làm app ít được đề xuất.
- Máy yếu (ít RAM, CPU chậm) là nơi lỗi lộ ra đầu tiên: app bị hệ điều hành dừng khi thiếu RAM,
  giật khung hình, ANR khi luồng chính bận.
- Mục tiêu không phải ép mọi chỉ số xuống thấp nhất, mà là **phản hồi nhanh, ổn định, không mất chức năng**.

## Yêu cầu

| Mã | Yêu cầu | Áp dụng khi task đụng tới |
|---|---|---|
| NFR-PERF-01 | Việc nặng (giải mã/crop/resize ảnh, tạo Excel, parse JSON lớn, đồng bộ nhiều bản ghi) không chạy trên luồng UI; dùng `compute`/isolate hoặc chia lô và nhường khung hình | ảnh, export, sync, parse |
| NFR-PERF-02 | Ảnh luôn thu nhỏ trước khi giữ/hiển thị/gửi (`cacheWidth/cacheHeight` hoặc resize khi đọc); không giữ nhiều bản ảnh gốc cùng lúc; bỏ tham chiếu khi rời màn | quét phong bì, avatar, ảnh sự kiện |
| NFR-PERF-03 | Danh sách dài dùng builder lười (`ListView.builder`...), phần tử có key ổn định; chỉ rebuild dòng thay đổi (`Obx`/`GetBuilder` hẹp, không bọc cả màn) | màn danh sách, thống kê |
| NFR-PERF-04 | Mọi tài nguyên có vòng đời phải được giải phóng: controller, `StreamSubscription`, `Timer`, `AnimationController`, camera, video, Lottie, listener của `AppLifecycleService` | màn mới, controller mới |
| NFR-PERF-05 | Video/Lottie/animation lặp chỉ chạy khi hiển thị; dừng khi app xuống nền hoặc màn bị che; ưu tiên tài nguyên nhỏ, không phát nhiều cái cùng lúc | onboarding, Premium, màn chủ |
| NFR-PERF-06 | Không có tác vụ nền/polling/timer chạy mãi khi app ở nền; dùng `AppLifecycleService` để tạm dừng | sync, quảng cáo, thông báo |
| NFR-PERF-07 | Không tạo đối tượng lớn liên tục trong `build()`/vòng lặp nóng (cấp phát lặp gây GC làm giật); tính một lần, cache có giới hạn kích thước | build, formatter, list item |
| NFR-PERF-08 | Khởi động: không thêm khởi tạo đồng bộ nặng vào `main.dart`; việc chưa cần ngay thì khởi tạo lười hoặc sau khung hình đầu | `main.dart`, service mới |
| NFR-PERF-09 | `System.gc()`/ép giải phóng không phải cách sửa; sửa bằng cách bỏ tham chiếu giữ dữ liệu | mọi task bộ nhớ |

## Cách chứng minh (đo, không đoán)

1. **Mọi task chạm vùng ở bảng trên**: tick checklist hiệu năng ở `templates/quality-gate.md` và nêu
   mã NFR-PERF liên quan trong `test-results.md`.
2. **Phát hiện hoặc nghi ngờ vấn đề thật**: làm theo 3 bước *đo bất thường → sửa → đo lại*,
   cùng thiết bị, cùng dữ liệu, cùng thao tác, lặp 3 lượt lấy trung vị, ghi số trước/sau.
   - Công cụ: Flutter DevTools (Memory, CPU Profiler, Performance), `adb shell dumpsys meminfo <package>`,
     Perfetto khi cần. Bản đo ưu tiên profile/release trên **máy thật cấu hình thấp**.
   - Chỉ số: đỉnh và mức còn lại của RAM (PSS), số lần/thời gian GC, khoảng bận dài nhất của luồng UI,
     tỷ lệ khung hình giật.
3. **Báo cáo**: ghi vào `performance-report.md` trong thư mục output của đợt, mỗi phát hiện có mã,
   mức ưu tiên, file:dòng, bằng chứng, mức tin cậy, phép đo tiếp theo. Ghi rõ phần chưa đo / giả thuyết.

## Ngưỡng số

Chưa đặt con số cứng (vd. "RAM < X MB"). Cần đo baseline trên một máy yếu đại diện, rồi mới ghi vào đây.

| Màn / luồng | Thiết bị đo | Đỉnh PSS | Khoảng bận UI dài nhất | Ngày đo |
|---|---|---|---|---|
| (chưa đo) | | | | |

## Giới hạn đã biết

- Môi trường AI/CI không đo được RAM/CPU trên thiết bị thật: các mục này luôn ghi "chưa kiểm chứng
  trên thiết bị" cho tới khi người dùng đo.
- Số liệu mẫu trong tài liệu nguồn là của app khác (PDF Reader), không dùng làm mốc cho Gift Voice.
