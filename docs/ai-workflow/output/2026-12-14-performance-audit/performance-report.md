# Performance Report — Audit tĩnh theo NFR-PERF (chưa đo trên thiết bị)

Phạm vi: `mobile/lib/**`, soi theo `input/06-performance-requirements.md`.
Môi trường: chỉ đọc source, **chưa đo RAM/CPU trên máy thật**. Mọi mục đều ở mức giả thuyết cần đo.
Không sửa code trong đợt này.

| Mã | Mức | Vấn đề | File:dòng | NFR | Bằng chứng | Mức tin cậy | Phép đo tiếp theo |
|---|---|---|---|---|---|---|---|
| PERF-A01 | Cao | Danh sách quà: `ListView(children: ..._groups(items))` dựng eager toàn bộ dòng, và bọc trong `Obx` nên mỗi thay đổi (chọn, lọc, tải) dựng lại cả danh sách | `screen_gifts/gifts_tab.dart:346-383` | 03 | Đọc source | Cao (cấu trúc code) | DevTools Performance: đếm rebuild khi chọn một dòng; RAM khi danh sách 500+ quà |
| PERF-A02 | Trung bình | Chọn ảnh quét: `_Thumb` tạo `FutureBuilder` với `future` mới trong `build()`, nên mỗi lần `setState` của màn (đổi lựa chọn) lại gọi `thumbnailDataWithSize` cho mọi ô đang hiển thị | `screen_scan/envelope_picker_screen.dart:358-364` | 03, 07 | Đọc source | Cao (cấu trúc) | Đếm số lần gọi thumbnail khi chọn 1 ô; CPU/luồng UI khi album nhiều ảnh |
| PERF-A03 | Thấp | Ảnh phong bì/feedback: `Image.file` không có `cacheWidth`, giải mã kích thước gốc để hiển thị 80×80 | `screens_settings/feedback_screen.dart:195` | 02 | Đọc source | Trung bình | `dumpsys meminfo` khi thêm 5–10 ảnh chụp gốc |
| PERF-A04 | Thấp (đã đúng) | Video nền `VideoBg` và `IapVideoHeader` có `dispose` và chỉ phát khi active; `iap_video_header` đã dispose controller nếu widget bị hủy giữa chừng | `common_components/video_bg.dart`, `screens_iap/iap_video_header.dart` | 04, 05 | Đọc source | Cao | Kiểm tra RAM khi vào/ra màn Premium nhiều lần |
| PERF-A05 | Cần xác minh | `IapVideoHeader` luôn phát video khi vào màn (`play()` không kiểm tra `active`), và không dừng khi app xuống nền | `screens_iap/iap_video_header.dart:41` | 05, 06 | Đọc source | Trung bình | CPU khi màn Premium mở nền; log `AppLifecycleService` |
| PERF-A06 | Cần xác minh | Ảnh quét: `envelope_ai_service` giải mã và resize ảnh trong `compute` (tốt), nhưng `scan_camera_screen` vẫn `readAsBytes()` toàn bộ ảnh gốc trên luồng UI trước khi đưa vào `compute` | `screen_scan/scan_camera_screen.dart:300` | 01, 02 | Đọc source | Trung bình | Perfetto: khoảng bận của luồng UI khi chụp ảnh 12MP |

## Đã đúng theo NFR (không cần sửa)
- Crop và resize ảnh quét đã chạy trong `compute` (`utils/scan_crop.dart:65`, `services/application/envelope_ai_service.dart:111`).
- Lottie và video có `dispose` (`home_tab.dart`, `video_bg.dart`).

## Giới hạn
- Chưa có số đo thật. Các mức "Cao" là theo cấu trúc code, chưa phải lỗi đã xác nhận.
- Chưa kiểm tra toàn bộ `mobile/lib` (nhiều màn dùng `ListView(children)` với số phần tử nhỏ như đăng ký, cài đặt, nên bỏ qua).
- Chưa kiểm tra controller có `onClose` giải phóng stream hay không (cần đợt riêng).

## Đã sửa (chưa đo trên thiết bị)
- PERF-A01: `screen_gifts/gifts_tab.dart`: danh sách quà chuyển sang `CustomScrollView` + `SliverList.builder`
  với danh sách phẳng `_entries()` (đề ngày là `_DayEntry`). Chỉ dựng dòng đang hiện. Obx vẫn bọc cả khối
  danh sách nên mỗi thay đổi vẫn tính lại danh sách phẳng (O(n)), nhưng không còn dựng mọi dòng cùng lúc.
- PERF-A02: `screen_scan/envelope_picker_screen.dart`: `_Thumb` thành StatefulWidget, giữ `Future` thumbnail
  trong state (tải lại chỉ khi đổi asset).
- PERF-A03: `screens_settings/feedback_screen.dart`: thêm `cacheWidth: 240` cho ảnh thumbnail.
- Kiểm chứng: `flutter analyze` 3 file không có lỗi mới (chỉ info có sẵn); `flutter test` 299/299 pass.
  Chưa kiểm chứng trên thiết bị: cuộn mượt, RAM, và các cảnh gift list có tour (TourAnchor giftsSearch).

## Đề xuất (đã xử lý các mục 1–3 ở trên)
1. PERF-A01: đổi danh sách quà sang `SliverList`/`ListView.builder` với item tách riêng, `Obx` hẹp cho từng dòng.
2. PERF-A02: đưa `Future` thumbnail vào state (cache theo `asset.id`) thay vì tạo trong `build`.
3. PERF-A03: thêm `cacheWidth: 240` cho `Image.file` ảnh thumbnail.
4. PERF-A05, A06: xác minh bằng đo trước khi sửa.

## Đo trên thiết bị (người dùng cần làm)
Thiết bị cấu hình thấp, bản profile/release, cùng dữ liệu, lặp 3 lượt:
- Danh sách 500 quà: đỉnh RAM và số rebuild khi chọn một dòng (DevTools).
- Chọn ảnh quét với album 300+ ảnh: số lần tải thumbnail (log).
- Mở/đóng Premium 5 lần: `adb shell dumpsys meminfo <package>`.
