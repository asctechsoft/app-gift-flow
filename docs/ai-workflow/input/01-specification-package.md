# 01 — AI-Ready Specification Package (Gift Voice)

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
| F-15 | Premium / IAP "Gift Voice Pro": 3 gói **Free** (dùng thử 20 ngày), **Basic** 39.000đ/tháng và **Pro** 69.000đ/tháng (đã giảm 20%) + mô tả quyền lợi từng gói trên màn IAP (hiện là màn DEMO, chưa nối Play Billing; xem F-15b) | Cá nhân | Demo |
| F-15b | Hạn mức theo gói (đã enforce ở server): cả 3 gói đủ tính năng, chỉ khác hạn mức. Free dùng thử 20 ngày (30 phong bì, 15 voice AI + 5 quét ảnh/ngày, có ads); Basic (150 phong bì, 30 voice + 10 quét/ngày, có ads); Pro (500 phong bì, voice không giới hạn, 30 quét/ngày, không ads). AC: vượt hạn mức -> không thêm mới/hết lượt hôm nay + gợi ý nâng cấp; Free quá 20 ngày -> không thêm phong bì, không dùng AI, vẫn xem/sửa/xuất dữ liệu cũ | Toàn app | Đã code |
| F-16 | Quảng cáo AdMob: banner chung, interstitial splash/sau thao tác, native ngôn ngữ + toàn màn hình; ẩn khi gói Pro (xem BR-45) | Toàn app | Có (test) |
| F-17 | **Đa tiền tệ + giọng nói theo ngôn ngữ**: mỗi sự kiện có một đơn vị tiền tệ (ISO 4217); hiển thị/nhập/xuất đúng tiền đó; nhập giọng nói nhận đúng ngôn ngữ và đơn vị tiền của ngôn ngữ đó. Thiết kế chi tiết + câu hỏi cần duyệt: `output/2026-12-08-multi-currency/spec.md` | Sự kiện, Micro, Danh sách, Thống kê, Cài đặt | **Đã duyệt - đang triển khai (đợt 1: vi, en, ko, ja, zh, id); đợt 2 chưa làm** |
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

**F-15 Premium (Gift Voice Pro)** — AC1: đầu màn là video nền (`assets/videos/bg_iap.mp4`, lặp, tắt tiếng) phủ
kín khung 16:9 cắt theo chiều cao; đáy video có hai lớp sóng che viền; video lỗi/chưa tải thì hiện ảnh tĩnh
`img_iap_poster.webp` (không bao giờ lỗi màn). AC2: nút đóng "X" tròn ở góc phải trên; tiêu đề "Gift Voice Pro"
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

**F-17 Đa tiền tệ** (đã duyệt, xem BR-48; AC đầy đủ ở `output/2026-12-08-multi-currency/spec.md`) — AC1: tạo sự
kiện mới mặc định dùng tiền của ngôn ngữ app (vi→VND, ko→KRW, ja→JPY, zh-CN→CNY, en→USD...), đổi được trong form
sự kiện. AC2: mọi số tiền của sự kiện (danh sách, thống kê, widget, thông báo, Excel) hiển thị đúng ký hiệu/định dạng
tiền đó, không bao giờ quy đổi. AC3: nói bằng ngôn ngữ nào thì nhận diện bằng ngôn ngữ đó và ra số tiền theo đơn vị
của ngôn ngữ đó (vd. "삼만 원" → 30.000 KRW, "twenty dollars" → 20 USD). AC4: dữ liệu cũ giữ nguyên, coi là VND.

## Ngoài phạm vi hiện tại
- Quy đổi tỷ giá giữa các tiền tệ; một sự kiện trộn nhiều tiền tệ (F-17 chỉ cho mỗi sự kiện một tiền).
- Thanh toán thật (Play Billing) cho F-15.
- iOS.
