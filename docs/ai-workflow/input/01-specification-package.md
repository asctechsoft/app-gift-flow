# 01 — AI-Ready Specification Package (GiftFlow AI)

Sản phẩm: app ghi sổ **tiền mừng / phong bì** cho đám cưới và sự kiện, local-first, nhập bằng giọng
nói + AI, quét phong bì, kế hoạch cưới, thiệp mời, thống kê, widget & thông báo. Đa ngôn ngữ.
Người dùng chính: người Việt (và cộng đồng có tục mừng phong bì: Hàn, Nhật, Trung, Indonesia...).

Mỗi tính năng có mã `F-xx`, mô tả, tiêu chí nghiệm thu (AC). AC phải kiểm chứng được bằng test hoặc
demo. Cập nhật file này TRƯỚC khi code tính năng mới.

| Mã | Tính năng | Tab / màn | Trạng thái |
|---|---|---|---|
| F-01 | Sự kiện (tạo/sửa/đóng, pha: sắp tới / đang diễn ra / đã qua) + **sự kiện hiện hành** (BR-43) | Sự kiện, Trang chủ | Có |
| F-02 | Ghi phong bì thủ công | Thêm phong bì | Có |
| F-03 | Nhập bằng giọng nói (AI parse tên + quan hệ + số tiền) | Micro, Trang chủ | Có |
| F-04 | Quét phong bì: camera / thư viện → AI chỉ đọc TÊN | Quét, Chọn ảnh, Xác nhận ảnh | Có |
| F-05 | Danh sách tiền mừng **theo sự kiện hiện hành**: tìm, lọc, sắp xếp, chọn nhiều, xuất Excel | Danh sách | Có |
| F-06 | Thống kê và biểu đồ | Thống kê | Có |
| F-07 | Kế hoạch cưới: ngân sách theo hạng mục + khách dự kiến | Kế hoạch | Có |
| F-08 | Lịch đi mừng / thiệp mời | Lịch đi mừng | Có |
| F-09 | Thông báo: nhắc sự kiện/công việc/phong bì, báo cáo tuần, giờ im lặng, nhạc chuông | Cài đặt thông báo | Có |
| F-10 | Widget Android: đếm ngược / việc hôm nay / thống kê × nhỏ-vừa | Widget | Có |
| F-11 | Đồng bộ & đăng nhập Google, khôi phục dữ liệu | Cá nhân | Có |
| F-12 | Đa ngôn ngữ (16 locale; ko/ja/zh-CN/zh-TW/id/vi/en đã dịch) | Ngôn ngữ | Có |
| F-13 | Tour lần đầu theo từng tab (+ xem lại) | Mọi tab | Có |
| F-14 | Đánh giá app: dialog 5 sao + **bottom sheet sau tour Trang chủ (một lần)**; tự hỏi sau 5 lần mở | Trang chủ, Cá nhân | Có |
| F-15 | Premium / IAP "GiftFlow Pro" (hiện là màn DEMO, chưa nối Play Billing) | Cá nhân | Demo |
| C-01 | Bàn phím không đẩy nội dung/bottom sheet lên quá cao (mọi màn nhập liệu) | Toàn app | Có |

## Acceptance criteria (rút gọn, các tính năng lõi)

**F-01 Sự kiện hiện hành** — AC1: chưa có sự kiện nào → không có sự kiện hiện hành, các màn hiển thị
trạng thái trống kèm nút "Tạo sự kiện". AC2: chưa chọn thủ công → tự chọn theo thứ tự: đang diễn ra →
sắp diễn ra gần nhất → đã kết thúc gần nhất (BR-43). AC3: người dùng chọn thủ công (sheet "Đổi sự kiện" /
tạo sự kiện mới) → giữ lựa chọn đó cho tới khi sự kiện bị xoá. AC4: Trang chủ, tab Danh sách, nhập giọng
nói, quét AI, nhập nhanh đều dùng cùng một sự kiện hiện hành.

**F-03 Giọng nói** — AC1: nói "Anh Nam năm trăm nghìn" tạo 1 bản ghi `Nam / 500.000`. AC2: lỗi AI không
mất transcript (bản ghi `failed` có thể thử lại). AC3: kết thúc phiên hiện thông báo "Có tiền mừng mới"
nếu thông báo bật và không trong giờ im lặng. AC4: bản ghi luôn thuộc sự kiện hiện hành (F-01).

**F-04 Quét phong bì** — AC1: AI chỉ trả tên (không trả số tiền). AC2: lỗi/offline → gợi ý đọc trên máy,
không tự lưu. AC3: lưu không có số tiền → bản ghi `pendingReview`, amount 0. AC4: xoay/lật rồi "Đọc lại".
AC5: ảnh chụp bằng camera **chỉ giữ vùng nằm trong khung quét** (cắt theo khung, tỉ lệ ngang) và màn
"Xác nhận ảnh" hiển thị ảnh đầy khung đó (không viền đen hai bên). AC6: nút "Chụp lại" và "Lưu vào danh
sách" luôn một dòng. AC7: header màn quét không có nút "?"; nút flash bật/tắt đèn (báo lỗi nếu camera không
có flash); nút đổi camera luôn chuyển được giữa camera sau/trước, không bị đen. AC8: bản ghi lưu thuộc sự
kiện hiện hành (F-01).

**F-05 Danh sách (theo sự kiện)** — AC1: lọc theo quan hệ, khoảng tiền, thời gian; "Áp dụng (n)" khớp số kết quả.
AC2: 6 kiểu sắp xếp. AC3: nút chính luôn 1 dòng. AC4: sự kiện hiện hành chưa có phong bì → trống → 3 cách
thêm. AC5: tab luôn hiện thẻ sự kiện hiện hành; chạm thẻ mở sheet "Đổi sự kiện" (danh sách sự kiện + nút
"Tạo sự kiện mới"); danh sách, số liệu (Phong bì / Khách / Tổng tiền mừng) và bộ lọc chỉ của sự kiện đó.
AC6: chưa có sự kiện → trạng thái trống với nút "Tạo sự kiện" (không có danh sách, không có nút "+").
AC7: nút "+" mở menu 3 mục: Giọng nói, AI Scan, Nhập nhanh; cả 3 ghi vào sự kiện hiện hành.
AC8: thanh thao tác chỉ hiện khi đã chọn ≥ 1 dòng và chỉ có 3 mục: "Đã chọn: n", "Chỉnh sửa", "Xóa"
(không có "Xác nhận"; xác nhận từng dòng nằm trong menu ⋮ của dòng). AC9: bộ lọc không còn mục "Loại sự kiện".

**F-15 Premium (GiftFlow Pro)** — AC1: đầu màn là video nền (`assets/videos/bg_iap.mp4`, lặp, tắt tiếng) phủ
kín khung 16:9 cắt theo chiều cao; đáy video có hai lớp sóng che viền; video lỗi/chưa tải thì hiện ảnh tĩnh
`img_iap_poster.webp` (không bao giờ lỗi màn). AC2: nút đóng "X" tròn ở góc phải trên; tiêu đề "GiftFlow Pro"
+ nét gạch chân + khẩu hiệu; 3 quyền lợi (theo dõi thu chi theo sự kiện / ghi tiền mừng bằng giọng nói /
thống kê và xuất Excel). AC3: 2 gói xếp ngang, **gói tháng (59.000đ) đứng trước gói năm (399.000đ)**; gói
năm chọn sẵn, có dấu tick và nhãn "Tốt nhất"; mỗi gói còn dòng ghi chú option nhỏ; cỡ chữ gói/ghi chú
tạm thời nhỏ. AC4: nút "Tiếp tục" (một dòng), liên kết "Khôi phục giao dịch", "Điều khoản" · "Quyền riêng
tư" mở màn tương ứng. AC5: không còn gói "Trọn đời"; gói demo cũ đã lưu (vd. `lifetime`) coi như chưa mua.

**Trang chủ** — AC1: thẻ sự kiện = sự kiện hiện hành (F-01 AC2). AC2: ô "Trung bình/khách" chỉ hiện số
tiền, không có ký hiệu "Ø".

**F-09 Thông báo** — AC1: tắt tổng → không có thông báo nào. AC2: trong giờ im lặng (kể cả qua nửa đêm)
thông báo được dời ra sau giờ im lặng. AC3: đổi nhạc chuông áp dụng cho kênh mới.

**F-12 Ngôn ngữ** — AC1: đổi ngôn ngữ trong Cài đặt áp dụng ngay không mất ngăn xếp màn hình.
AC2: ngôn ngữ máy được hỗ trợ → chọn đúng; ngoài danh sách → tiếng Anh. AC3: không còn chuỗi hard-code.

**F-13 Tour** — AC1: tour tab chỉ chạy khi người dùng mở tab đó lần đầu. AC2: không tự chuyển tab.
AC3: có thể bỏ qua; xem lại từ Cài đặt.

**F-14 Đánh giá** — AC1: mọi số sao đều mở cửa hàng. AC2: không bao giờ ghi "đã đánh giá", chỉ "đã mở cửa hàng".
AC3: dialog và bottom sheet dùng chung nội dung: không có dòng chữ nhận xét theo số sao (bỏ "Tuyệt vời!");
khi mở, 5 sao nhảy lần lượt từ 1 đến 5 rồi sáng vàng đủ 5; chạm sao để chọn số sao khác.
AC4: sau khi tour tab Trang chủ kết thúc (xong hoặc bỏ qua) lần đầu tiên → hiện bottom sheet đánh giá;
chỉ một lần duy nhất (BR-44); không hiện nếu đã từng mở cửa hàng.

**C-01 Bàn phím** — AC1: khi bàn phím mở, bottom sheet / màn nhập liệu chỉ chừa đúng phần bàn phím che,
không có khoảng trống thừa giữa nội dung và bàn phím (kể cả khi hệ thống đã tự thu nhỏ cửa sổ). AC2: ô
đang nhập luôn thấy được; tiêu đề và nút của sheet không bị đẩy ra khỏi màn hình.

## Ngoài phạm vi hiện tại
- Đa tiền tệ (hiện chỉ VND, `amount_vnd`) — cần thiết kế riêng cho thị trường quốc tế.
- Thanh toán thật (Play Billing) cho F-15.
- iOS.
