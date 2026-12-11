# F-17 — Đa tiền tệ + giọng nói theo ngôn ngữ (ĐỀ XUẤT, CHỜ DUYỆT)

Trạng thái: **chưa code**. Sau khi duyệt: gộp F-17 vào `input/01`, BR-48 vào `input/05`, phần dữ liệu/API vào `input/04`.

## 1. Hiện trạng (đã kiểm tra trong code)

- Số tiền luôn là **số nguyên VND** (`amount_vnd`, `budget_vnd`, `planned_vnd`, `paid_vnd`, `given_vnd` ở app, sqlite và backend). Không có cột tiền tệ.
- Ngôn ngữ khác tiếng Việt chỉ đổi **nhãn**: `Money.format` in "2,000,000 VND" (chuỗi `currency_suffix`) nhưng con số vẫn là VND. Người dùng Hàn/Nhật vẫn phải nhập số VND.
- Giọng nói chỉ hiểu tiếng Việt: STT cố định `vi_VN` (`recording_controller.dart`, `pickVietnameseLocale`); backend parse tiếng Việt (`vn-amount.ts`, `rule-extraction.ts`: xưng hô, quan hệ, "triệu/nghìn/củ"); prompt LLM và schema `currency` chỉ có `'VND'`; luật "số trần 500 = 500 nghìn" chỉ đúng với VND.
- Tổng hợp xuyên sự kiện (tab Sự kiện cộng tiền mọi sự kiện) sẽ cộng lẫn tiền tệ nếu cho nhiều tiền tệ.

## 2. Thiết kế đề xuất

### D1. Tiền tệ theo **sự kiện** (không theo từng phong bì)
- Thêm `events.currency` (mã ISO 4217, ví dụ `VND`, `KRW`, `JPY`, `CNY`, `TWD`, `USD`, `EUR`, `IDR`...). Mọi phong bì, ngân sách, kế hoạch của sự kiện dùng tiền đó.
- Lý do: không có tỷ giá thì không thể cộng/so sánh tiền khác loại; mỗi sự kiện một tiền giữ thống kê đúng.
- Sự kiện cũ: `currency = 'VND'` (migration, mặc định).
- Đổi tiền tệ của sự kiện chỉ được **khi sự kiện chưa có phong bì/hạng mục nào** (tránh đổi nhãn mà số vẫn giữ). Có dữ liệu → khoá, hiện ghi chú.

### D2. Tiền mặc định theo ngôn ngữ + cài đặt
- Cài đặt → mới: "Tiền tệ mặc định" (ban đầu theo ngôn ngữ app; đổi được). Dùng cho: sự kiện mới, lịch đi mừng (`invitations`, không thuộc sự kiện nào).
- Bảng gợi ý khi đổi ngôn ngữ lần đầu (chưa tự chọn tay):

| Ngôn ngữ | Tiền | Ngôn ngữ | Tiền |
|---|---|---|---|
| vi | VND (₫ / "đ") | fr, de, es, it, pt | EUR |
| en | USD | ru | RUB |
| ko | KRW (₩) | tr | TRY |
| ja | JPY (¥) | ar | SAR |
| zh-CN | CNY (¥) | fa | IRR |
| zh-TW | TWD (NT$) | id | IDR (Rp) |

- Danh sách chọn tiền trong form sự kiện: các tiền ở bảng trên + vài tiền phổ biến (SGD, MYR, THB, GBP, AUD, CAD, HKD, PHP). Có thể mở rộng sau chỉ bằng cách thêm một dòng vào bảng cấu hình.

### D3. Lưu trữ: số nguyên theo đơn vị chính, **không số thập phân** (cần bạn duyệt, xem Q1)
- Giữ kiểu `INTEGER`, nghĩa là "số đơn vị nguyên của tiền sự kiện". USD 20 = 20. Không nhập xu/cent.
- Giữ tên cột `*_vnd` ở sqlite/API để không làm vỡ client cũ và sao lưu cũ (ghi chú trong tài liệu: giá trị tính theo `currency` của sự kiện). Đổi tên cột để sau.
- Trần số tiền theo tiền tệ (thay `maxAmountVnd = 1 tỷ`), xấp xỉ 40.000 USD: VND/IDR 1.000.000.000; KRW 50.000.000; JPY 5.000.000; CNY/TWD/HKD ~1.000.000; USD/EUR/GBP/SGD... 50.000; còn lại 1.000.000. Backend giữ trần cứng 2 tỷ ngoài cùng, kiểm trần theo tiền ở service.

### D4. Hiển thị / nhập
- `Money.format(amount, currency)`: ký hiệu và vị trí theo locale + tiền (dùng `intl` `NumberFormat.currency`, không số thập phân). Tiếng Việt giữ "2.000.000 đ".
- `Money.compact` (widget/biểu đồ): đơn vị rút gọn theo ngôn ngữ: vi "triệu/nghìn/tỷ"; ko "만/억"; ja "万/億"; zh "万/亿"; còn lại K/M/B.
- Ô nhập tiền hiện ký hiệu tiền của sự kiện cạnh ô; dấu nhóm theo locale.
- Tổng xuyên sự kiện (tab Sự kiện, thông báo báo cáo tuần): **nhóm theo tiền tệ**, mỗi tiền một dòng (hiện tối đa 2 dòng + "+N"); không bao giờ cộng khác tiền.
- Widget Android, thông báo, Excel dùng tiền của sự kiện liên quan. Excel thêm cột/ô ghi mã tiền tệ.

### D5. Giọng nói theo ngôn ngữ
- STT: dùng ngôn ngữ app (đối chiếu danh sách ngôn ngữ nhận dạng của máy, rơi về ngôn ngữ gần nhất rồi `en_US`). Người dùng có thể ghi đè trong màn ghi âm? → **Q3**.
- Backend `parse-gift` và `voice/segments` nhận thêm `locale` (vd. `ko-KR`) và `currency` (tiền của sự kiện). Thiếu → mặc định `vi-VN`/`VND` (client cũ chạy như cũ).
- Bộ đọc số tiền tách theo ngôn ngữ, cùng giao diện `AmountParser`:
  - **Đợt 1 (7 ngôn ngữ đã dịch):** vi (có sẵn), en ("twenty dollars", "5k", "two fifty"), ko ("삼만 원", "오만원", "10만"), ja ("三万円", "五千円"), zh ("三万", "五十块", "两百元"), id ("lima puluh ribu", "dua juta"), + chữ số viết liền ở mọi ngôn ngữ.
  - **Đợt 2 (fr, de, es, pt, it, ru, tr, ar, fa):** chỉ chữ số + đơn vị phổ biến; từ-số bằng chữ do LLM đọc (prompt theo ngôn ngữ), luôn `needs_review` nếu mơ hồ.
- Số trần không đơn vị: luật "500 = 500 nghìn" **chỉ áp dụng khi tiền là VND/IDR** (nơi mệnh giá lớn); các tiền khác số trần = đúng số đơn vị tiền.
- Đơn vị nói ra khác tiền sự kiện (nói "dollars" khi sự kiện KRW): **không quy đổi**, giữ số, thêm cảnh báo `currency_mismatch` + `needs_review` để người dùng xác nhận.
- Tên người/xưng hô/quan hệ: ngoài VN dựa vào LLM (danh sách quan hệ rule-based hiện là tiếng Việt); không có dữ liệu thì để trống và `needs_review`, không đoán.
- Phản hồi `currency` đổi từ hằng `'VND'` thành mã ISO của sự kiện.

### D6. Đồng bộ / tương thích ngược
- API Event thêm `currency` (mặc định `VND` khi thiếu); Invitation thêm `currency`. Gift/Plan kế thừa từ Event.
- Migration sqlite v → v+1: `events.currency TEXT DEFAULT 'VND'`, `invitations.currency TEXT DEFAULT 'VND'`; migration backend tương ứng. Bản app cũ đồng bộ lên vẫn đọc/ghi được (cột mặc định).
- Sao lưu/khôi phục: bản cũ không có `currency` → VND.

## 3. Tiêu chí nghiệm thu (AC)

| AC | Nội dung | Cách kiểm |
|---|---|---|
| AC1 | Sự kiện mới lấy tiền mặc định theo ngôn ngữ/Cài đặt; form sự kiện có chọn tiền; chỉ đổi được khi sự kiện còn trống | Widget test form + unit test rule khoá |
| AC2 | Mọi nơi hiển thị tiền (danh sách, thẻ sự kiện, thống kê, kế hoạch, lịch đi mừng, widget, thông báo, Excel) dùng tiền của sự kiện; không còn "VND" hard-code theo ngôn ngữ | Test `Money.format` cho từng tiền + grep không còn `amount_vnd` hiển thị cứng |
| AC3 | Tổng xuyên sự kiện nhóm theo tiền, không cộng khác loại | Unit test tổng hợp |
| AC4 | Ô nhập tiền: ký hiệu đúng, nhóm số đúng locale, trần theo tiền | Unit test formatter + trần |
| AC5 | Nói bằng ngôn ngữ nào, STT nhận ngôn ngữ đó; câu mẫu mỗi ngôn ngữ đợt 1 ra đúng số tiền (bộ test cố định mỗi ngôn ngữ ≥ 10 câu) | Unit test backend `AmountParser` mỗi ngôn ngữ |
| AC6 | Số trần không đơn vị chỉ nhân nghìn với VND/IDR; tiền khác giữ nguyên | Unit test |
| AC7 | Nói tiền khác tiền sự kiện → giữ số + `currency_mismatch` + `needs_review`, không quy đổi | Unit test |
| AC8 | Client cũ (không gửi `locale`/`currency`) hoạt động như hiện tại | e2e backend |
| AC9 | Dữ liệu cũ mở lên là VND, tổng không đổi; sao lưu cũ khôi phục được | Test migration sqlite + backend |

## 4. Rủi ro / giới hạn (nói thẳng)

- Chất lượng giọng nói ngôn ngữ ngoài tiếng Việt phụ thuộc engine nhận dạng của máy; chưa có thiết bị/ngôn ngữ thật để kiểm, chỉ test được phần đọc số từ chuỗi.
- Đợt 2 (9 ngôn ngữ còn lại) dựa nhiều vào LLM nên tốn quota AI và kém ổn định hơn rule; số bằng chữ có thể bị gắn `needs_review`.
- Không có tỷ giá: không thể quy đổi hay gộp tổng khác tiền (cố ý).
- Cột `*_vnd` mang nghĩa "theo tiền của sự kiện" cho tới khi có đợt đổi tên.
- Chạm nhiều lớp (sqlite, backend, 6 widget Android, thông báo, Excel, 16 locale): chia nhiều task (xem `coding-plan.md`).

## 5. Câu hỏi cần bạn quyết

- **Q1. Số thập phân:** chỉ số nguyên (USD 20, không $20,50)? *Đề xuất: có, vì phong bì thường tròn số; hỗ trợ cent làm đợt sau.*
- **Q2. Tiền theo sự kiện** (đề xuất) hay theo từng phong bì? *Đề xuất theo sự kiện, vì không có tỷ giá.*
- **Q3. Ngôn ngữ giọng nói:** luôn theo ngôn ngữ app, hay thêm lựa chọn ngôn ngữ nói riêng trong màn ghi âm (người dùng app tiếng Anh nhưng nói tiếng Việt)? *Đề xuất: theo ngôn ngữ app, thêm chip đổi nhanh ở màn ghi âm ở đợt sau.*
- **Q4. Phạm vi giọng nói đợt 1:** vi, en, ko, ja, zh-CN/TW, id (7 ngôn ngữ đã dịch); 9 ngôn ngữ còn lại làm đợt 2? *Đề xuất: đúng như vậy.*
- **Q5. Danh sách tiền tệ chọn được** như D2 (khoảng 20 tiền) có ổn không, hay muốn đủ toàn bộ ISO 4217?
- **Q6. Giá gói IAP** (39.000đ/69.000đ) giữ nguyên VND hay hiển thị theo giá Google Play từng nước? *Đề xuất: lấy giá Play (đã có sẵn khi nối billing), không thuộc F-17.*

## Ghi chú sau triển khai (2026-12-08)
- **Không quy đổi tỷ giá** (quyết định đã duyệt). Người dùng đang dùng tiền VND mà nói "100 đô la": giữ số 100, cảnh báo `currency_mismatch`, buộc duyệt tay; KHÔNG tự nhân tỷ giá. "đô"/"đồ" đứng một mình sau số được coi là đồng VND (STT tiếng Việt hay nghe "đồng" thành "đô"), nên "mừng 100 đô" = 100.000 đ như luật cũ.
- **Yêu cầu mới từ chủ sản phẩm (chờ duyệt, ngoài phạm vi F-17):** tự quy đổi tiền nói ra sang tiền của sự kiện theo tỷ giá. Cần quyết định: nguồn tỷ giá (API nào, cache, offline), làm tròn, lưu tỷ giá/tiền gốc để đối soát, "đô" ngắn gọn là đô la hay đồng. Làm thành F-17b nếu duyệt.
- Lỗi UI đã sửa: màn ghi âm hiện khối xám ~2 giây ở trạng thái "đang bật micro" do `Obx` của nút mic không đọc biến Rx nào (GetX ném lỗi "improper use"); thêm widget test `ui_screens_test.dart`.

## F-17b - Quy đổi tỷ giá (ĐÃ DUYỆT phương án A, 2026-12-09; thay cho quyết định "không quy đổi")
- Người dùng nói "100 đô la" trong sự kiện VND -> backend đọc 100 USD, quy đổi theo tỷ giá, trả `data.fx`; app hiện "100 USD ≈ 2.600.000 đ" ở màn duyệt, luôn **Chờ xác nhận**, có nút "Giữ nguyên 100".
- Tỷ giá: API (`FX_API_URL`), cache 12 giờ, lỗi -> cache cũ -> bảng tĩnh; không có tỷ giá -> hành vi cũ (giữ số + `currency_mismatch`).
- Làm tròn: VND/IDR/KRW/IRR tròn nghìn; tiền khác số nguyên. Vượt trần sau quy đổi -> `amount_out_of_range`.
- Lưu đối soát: không đổi schema; số gốc + tỷ giá + ngày nằm trong `warnings` của quà (`fx:USD:100:26000:2026-12-09`). (Cột riêng `original_amount/original_currency/fx_rate` chỉ làm nếu cần báo cáo/lọc theo số gốc.)
- (Sửa 2026-12-09 sau khi thử thật) "đô"/"đồ" đứng một mình sau số nhỏ (<= 50.000) = USD, quy đổi; sau số lớn = đồng. Lý do: STT trên máy thường trả "100 đô" thiếu "la".
| AC | Nội dung | Cách kiểm |
|---|---|---|
| AC10 | Nói tiền khác tiền sự kiện -> số quy đổi đúng tỷ giá, làm tròn đúng, `needs_review`, có `fx` | `fx.spec.ts` |
| AC11 | Không có tỷ giá/tiền lạ -> giữ số + `currency_mismatch`; API lỗi -> cache/bảng tĩnh | `fx.spec.ts` (FxService) |
| AC12 | Màn duyệt hiện số gốc + tỷ giá, giữ lại được số gốc; `fx:` mã hoá/giải mã không mất dữ liệu | `parsed_gift_test.dart` |
- Chưa kiểm: tỷ giá thật từ open.er-api.com trên VPS (kiểm sau deploy), hiển thị trên máy thật.
