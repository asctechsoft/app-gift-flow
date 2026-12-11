# Development Context — Quảng cáo AdMob + gói Basic/Pro + IAP thật

- Ngày: 2026-12-05 · Người duyệt: (chủ sản phẩm) · Phạm vi: mobile (+ `dsp_base` dùng chung), backend ở đợt sau

## Mục tiêu
1. Đưa luồng quảng cáo AdMob vào GiftFlow theo mô hình ez_ai, đặt phần dùng chung vào `dsp_base`.
2. Chia hai gói Basic (39.000đ/tháng, có ads, 60 phong bì) và Pro (69.000đ/tháng, không ads, 300 phong bì, quét AI + mic AI có hạn mức); thể hiện rõ trên màn IAP.
3. Chuẩn bị bán thật qua Google Play Billing.

## Tính năng / AC liên quan
- F-15 (màn Premium: 2 gói + mô tả quyền lợi), F-15b (hạn mức theo gói), F-16 (quảng cáo).

## Quy tắc nghiệp vụ liên quan
- BR-41 (IAP demo), BR-45 (ads), BR-46 (IAP thật - kế hoạch), BR-47 (gói Basic/Pro + hạn mức), BR-21..23 (quota AI hiện có).

## Dữ liệu & API liên quan
- Hiện: `PrefConst.iapDemoPlan` (cục bộ). Sau này: bảng quyền gói theo tài khoản + endpoint xác minh giao dịch Google Play + quota theo gói (xem BR-46/47).

## File / module sẽ đụng tới
| File | Lý do |
|---|---|
| `mobile/lib/services/application/app_ads.dart`, `configs/ads_config.dart` | Ads riêng của app, `isPremium` chỉ đúng khi Pro |
| `mobile/lib/presentation/screens_iap/premium_screen.dart` | 2 gói Basic/Pro + mô tả quyền lợi |
| `mobile/lib/presentation/dialogs/rate_app_dialog.dart` | 2 nút sheet đánh giá dài, căn giữa |
| `mobile/lib/xml_strings/*` | chuỗi mới ×16 locale |
| `dsp_base` (repo ngoài, nhánh `feat/global-ads-flows`) | lớp ads dùng chung |
| (đợt sau) `backend/src/**`, `envelope_ai_service.dart`, `recording_controller.dart` | enforce hạn mức theo gói |

## Không được đụng
Nhánh `main` của `dsp_base_app`; bất kỳ keystore/secret; hành vi quota hiện có cho tới khi chốt số liệu.

## Rủi ro & giả định
- Giá Pro "69k (đã giảm 20%)" hiểu là 69.000đ/tháng đã gồm giảm; giá gốc ≈ 86.250đ.
- Basic không có quét AI/mic AI (suy ra từ yêu cầu: các tính năng AI nằm ở Pro) — cần chủ sản phẩm xác nhận.
- Chưa có số hạn mức voice/ảnh AI: để TBD trong BR-47, chưa viết code enforce.
- IAP thật cần Play Console + product ID + AAB Internal testing + license tester trước khi viết code.
