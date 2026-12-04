# AI review summary — Premium redesign

| Hạng mục | Mức | Ghi chú |
|---|---|---|
| Video lỗi / không có plugin | Thấp | `initialize` bọc try/catch, dispose controller, giữ poster |
| Rò rỉ controller | Thấp | `dispose` ở `State`; nếu unmount giữa lúc init thì dispose ngay |
| Pin / dữ liệu | Thấp | Video lặp vô hạn khi màn mở; màn đóng thì dispose. Chưa pause khi app xuống nền (ExoPlayer/AVPlayer tự dừng render) — cần xem trên máy thật |
| Kích thước app | Trung bình | +2 MB (mp4) +17 KB (poster); cân nhắc nén nếu cần |
| Gói demo cũ `lifetime` | Đã xử lý | `_knownPlan` coi là chưa mua, không crash |
| Chuỗi | Đã xử lý | Xoá 10 key không còn dùng, thêm 7 key; ko/ja/zh/id/vi đã dịch, locale khác bản tiếng Anh |
| Font tiêu đề | Thấp | `fontFamily: 'serif'` — Android dùng Noto Serif; iOS rơi về font hệ thống nếu không có |
| Nút chính một dòng | Đạt | `PrimaryButton` có `FittedBox`, thêm `radius` (mặc định 16, không đổi chỗ khác) |
