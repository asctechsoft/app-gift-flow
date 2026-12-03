# 01 — AI-Ready Specification Package (GiftFlow AI)

Sản phẩm: app ghi sổ **tiền mừng / phong bì** cho đám cưới và sự kiện, local-first, nhập bằng giọng
nói + AI, quét phong bì, kế hoạch cưới, thiệp mời, thống kê, widget & thông báo. Đa ngôn ngữ.
Người dùng chính: người Việt (và cộng đồng có tục mừng phong bì: Hàn, Nhật, Trung, Indonesia...).

Mỗi tính năng có mã `F-xx`, mô tả, tiêu chí nghiệm thu (AC). AC phải kiểm chứng được bằng test hoặc
demo. Cập nhật file này TRƯỚC khi code tính năng mới.

| Mã | Tính năng | Tab / màn | Trạng thái |
|---|---|---|---|
| F-01 | Sự kiện (tạo/sửa/đóng, pha: sắp tới / đang diễn ra / đã qua) | Sự kiện, Trang chủ | Có |
| F-02 | Ghi phong bì thủ công | Thêm phong bì | Có |
| F-03 | Nhập bằng giọng nói (AI parse tên + quan hệ + số tiền) | Micro, Trang chủ | Có |
| F-04 | Quét phong bì: camera / thư viện → AI chỉ đọc TÊN | Quét, Chọn ảnh, Xác nhận ảnh | Có |
| F-05 | Danh sách tiền mừng: tìm, lọc, sắp xếp, chọn nhiều, xuất Excel | Danh sách | Có |
| F-06 | Thống kê và biểu đồ | Thống kê | Có |
| F-07 | Kế hoạch cưới: ngân sách theo hạng mục + khách dự kiến | Kế hoạch | Có |
| F-08 | Lịch đi mừng / thiệp mời | Lịch đi mừng | Có |
| F-09 | Thông báo: nhắc sự kiện/công việc/phong bì, báo cáo tuần, giờ im lặng, nhạc chuông | Cài đặt thông báo | Có |
| F-10 | Widget Android: đếm ngược / việc hôm nay / thống kê × nhỏ-vừa | Widget | Có |
| F-11 | Đồng bộ & đăng nhập Google, khôi phục dữ liệu | Cá nhân | Có |
| F-12 | Đa ngôn ngữ (16 locale; ko/ja/zh-CN/zh-TW/id/vi/en đã dịch) | Ngôn ngữ | Có |
| F-13 | Tour lần đầu theo từng tab (+ xem lại) | Mọi tab | Có |
| F-14 | Đánh giá app (5 sao → mở cửa hàng; tự hỏi sau 5 lần mở) | Cá nhân | Có |
| F-15 | Premium / IAP (hiện là màn DEMO, chưa nối Play Billing) | Cá nhân | Demo |

## Acceptance criteria (rút gọn, các tính năng lõi)

**F-03 Giọng nói** — AC1: nói "Anh Nam năm trăm nghìn" tạo 1 bản ghi `Nam / 500.000`. AC2: lỗi AI không
mất transcript (bản ghi `failed` có thể thử lại). AC3: kết thúc phiên hiện thông báo "Có tiền mừng mới"
nếu thông báo bật và không trong giờ im lặng.

**F-04 Quét phong bì** — AC1: AI chỉ trả tên (không trả số tiền). AC2: lỗi/offline → gợi ý đọc trên máy,
không tự lưu. AC3: lưu không có số tiền → bản ghi `pendingReview`, amount 0. AC4: xoay/lật rồi "Đọc lại".

**F-05 Danh sách** — AC1: lọc theo quan hệ, khoảng tiền, thời gian; "Áp dụng (n)" khớp số kết quả.
AC2: 6 kiểu sắp xếp. AC3: nút chính luôn 1 dòng. AC4: trống → 3 cách thêm.

**F-09 Thông báo** — AC1: tắt tổng → không có thông báo nào. AC2: trong giờ im lặng (kể cả qua nửa đêm)
thông báo được dời ra sau giờ im lặng. AC3: đổi nhạc chuông áp dụng cho kênh mới.

**F-12 Ngôn ngữ** — AC1: đổi ngôn ngữ trong Cài đặt áp dụng ngay không mất ngăn xếp màn hình.
AC2: ngôn ngữ máy được hỗ trợ → chọn đúng; ngoài danh sách → tiếng Anh. AC3: không còn chuỗi hard-code.

**F-13 Tour** — AC1: tour tab chỉ chạy khi người dùng mở tab đó lần đầu. AC2: không tự chuyển tab.
AC3: có thể bỏ qua; xem lại từ Cài đặt.

**F-14 Đánh giá** — AC1: mọi số sao đều mở cửa hàng. AC2: không bao giờ ghi "đã đánh giá", chỉ "đã mở cửa hàng".

## Ngoài phạm vi hiện tại
- Đa tiền tệ (hiện chỉ VND, `amount_vnd`) — cần thiết kế riêng cho thị trường quốc tế.
- Thanh toán thật (Play Billing) cho F-15.
- iOS.
