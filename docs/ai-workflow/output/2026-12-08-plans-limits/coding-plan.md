# Coding Plan — Gói Free / Basic / Pro: hạn mức theo ngày + dùng thử 20 ngày

| # | Task | File | Xong khi (AC) | Test | Trạng thái |
|---|---|---|---|---|---|
| P1 | Cập nhật spec/BR (F-15b, BR-21, BR-47, API /me) | `docs/ai-workflow/input/01,04,05` | Số liệu mới + hành vi hết dùng thử | review tài liệu | ✅ |
| P2 | Backend: hạn mức mới (30/150/500; voice 15/30/∞; ảnh 5/10/30), quota theo ngày | `plan-limits.ts`, `quotas.service.ts` | 429 `quota_exceeded` hết lượt ngày; Pro voice không đếm | `plan-limits.spec.ts`, e2e | ✅ |
| P3 | Backend: dùng thử Free 20 ngày -> 403 `trial_expired` (thêm phong bì, AI), `/me` trả `trial_*` | `quotas.service.ts`, `gifts.service.ts`, `auth.service.ts` | Hết hạn không thêm/AI, vẫn xem | e2e BR-47 | ✅ |
| P4 | Không cho đăng nhập Google làm mới 20 ngày | `auth.service.ts` | Mốc dùng thử = tài khoản sớm nhất | e2e Google merge | ✅ |
| P5 | Mobile: hạn mức mới, trial (cache `trialEndsAtMs`), chặn sớm, xử lý `trial_expired` | `plan_service.dart`, `gift_controller.dart`, `recording_controller.dart`, `envelope_scan_controller.dart`, `shell_screen.dart` | Free hết dùng thử bị chặn + gợi ý nâng cấp; còn lượt hôm nay hiển thị | `plan_service_test.dart` | ✅ |
| P6 | Mobile: màn Premium 3 gói đủ tính năng + số liệu mới + dùng thử + lượt còn lại hôm nay | `premium_screen.dart`, `xml_strings/*` | Đúng số liệu từng gói | `ui_screens_test.dart`, `check_strings.py` | ✅ |
| P7 | Cấu hình Play Console / deploy backend | – | Người dùng làm (đã cập nhật IAP) | – | ☐ chờ duyệt |

## Rollback
`git revert`; backend không có migration nên quay lại bản cũ an toàn (dòng `usage_quotas` dạng `D<yymmdd>` tự bị bỏ qua).
