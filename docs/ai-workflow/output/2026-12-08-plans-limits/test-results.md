# Unit Test Results — Gói Free / Basic / Pro (hạn mức theo ngày + dùng thử 20 ngày)

| Lệnh | Kết quả | Ghi chú |
|---|---|---|
| `flutter analyze` (mobile) | 0 error; 1 warning cũ ở test (`_cfgs` không dùng) + info import thừa | Không phát sinh cảnh báo mới ở `lib/` |
| `flutter test` (mobile) | **266/266 pass** | gồm ma trận 33 màn x 3 cấu hình, KB-01..14 |
| `py tool/check_strings.py` (mobile) | Sạch cả 16 locale | key mới có vi + en + ko/ja/zh-CN/zh-TW/id; các locale còn lại bản tiếng Anh |
| `npx tsc` build (backend) | Không lỗi | |
| `npm test` (backend) | **74/74 pass** | |
| `npm run test:e2e` (backend) | **50/50 pass** | |

## Test mới / đã sửa
| Test | Bao phủ AC/BR |
|---|---|
| `plan-limits.spec.ts` | Số liệu 30/150/500, voice 15/30/∞, ảnh 5/10/30, 20 ngày dùng thử, hạn mức hết hạn |
| `app.e2e-spec.ts` "BR-47..." | Free tối đa 30 phong bì (403 `gift_limit_reached`), hết dùng thử -> 403 `trial_expired` (thêm phong bì + voice), Pro 500 + voice không đếm |
| `app.e2e-spec.ts` voice/read-envelope | 15 lượt voice/ngày rồi 429; quét ảnh tính vào `ai_photo` (5/ngày) |
| `app.e2e-spec.ts` Google | Đăng nhập Google không làm mới 20 ngày dùng thử |
| `plan_service_test.dart` | Hạn mức client, trial hết/còn, gói trả phí không bị coi hết dùng thử, lượt AI còn lại/ngày, voice không giới hạn |
| `ui_screens_test.dart` Premium | Quyền lợi đúng số liệu ở cả 3 gói |

## Chưa kiểm chứng được (trung thực)
- Play Billing thật với sản phẩm IAP đã cập nhật trên Play Console (cần license tester).
- AI thật (voice/ảnh) với hạn mức theo ngày; chỉ chạy bằng mock provider.
- Hết dùng thử trên máy thật qua đồng hồ thực (chỉ mô phỏng bằng lùi `created_at` trong e2e).
- Reset ngày theo UTC (07:00 giờ VN), chưa thử qua mốc nửa đêm UTC.
