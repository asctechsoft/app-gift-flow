# Development Context — Chốt lại gói Free / Basic / Pro (hạn mức theo ngày, dùng thử 20 ngày)

## Yêu cầu (chủ sản phẩm, 2026-12-08)
Cả ba gói có đủ quyền lợi, chỉ khác hạn mức:
- **Free** (đăng ký dùng thử 20 ngày): 15 lượt ghi tiền mừng bằng giọng AI/ngày, quét phong bì AI 5 lần/ngày, tối đa 30 phong bì, có quảng cáo.
- **Basic**: 30 lượt voice AI/ngày, quét 10 lần/ngày, tối đa 150 phong bì, có quảng cáo.
- **Pro**: voice AI không giới hạn, quét 30 lần/ngày, tối đa 500 phong bì, không quảng cáo.
- IAP trên Play Console đã được cập nhật theo.

## Quyết định đã hỏi người dùng
1. "Dùng thử 20 ngày" của Free = hết 20 ngày kể từ lúc tạo tài khoản thì không thêm phong bì mới và không dùng AI (vẫn xem/sửa/xuất), phải mua Basic/Pro.
2. Dòng "Có hiển thị quảng cáo" của Pro là gõ nhầm: Pro **không** có ads (giữ BR-47).

## Spec / BR liên quan
F-15, F-15b (01); BR-21 (quota theo ngày), BR-22 (trần toàn hệ thống, giữ), BR-23, BR-45, BR-47 (05); `GET /v1/me`, mã lỗi (04).

## File chạm tới
Backend: `modules/quotas/plan-limits.ts`, `quotas.service.ts`, `modules/gifts/gifts.service.ts`, `modules/auth/auth.service.ts` (`/me` + giữ mốc dùng thử khi đăng nhập Google), `database/entities/index.ts` (comment), test `plan-limits.spec.ts`, `test/app.e2e-spec.ts`.
Mobile: `services/application/plan_service.dart`, `controller/gift_controller.dart`, `controller/recording_controller.dart`, `controller/envelope_scan_controller.dart`, `presentation/screens_iap/premium_screen.dart`, `presentation/screen_shell/shell_screen.dart`, `configs/pref_const.dart`, `configs/pref_defaults.dart`, `xml_strings/*` (16 locale), test `plan_service_test.dart`, `ui_screens_test.dart`.
Không có migration (chỉ đổi ý nghĩa `usage_quotas.period` sang `D<yymmdd>`, vừa 7 ký tự).
